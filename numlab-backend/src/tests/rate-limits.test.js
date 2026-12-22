'use strict';

jest.mock('../config/env', () => {
  const config = jest.requireActual('../config/env');
  const { readAbuseConfig } = require('../config/abuse');
  return {
    ...config,
    abuse: readAbuseConfig({ RATE_LIMIT_OVERRIDES: JSON.stringify({
      loginIp: 4, loginAccountIp: 1, registerIp: 1, refreshUser: 1,
      solveGuest: 1, heavySolveUser: 1, solveUser: 4, historyList: 1, reportUser: 2,
      aiGuest: 1, providerMinute: 2, explainPerClient: 1,
    }) }),
  };
});

const { once } = require('node:events');
const { randomUUID } = require('node:crypto');
const { PassThrough, Readable } = require('node:stream');
const env = require('../config/env');
const { readAbuseConfig, parseTrustedProxies } = require('../config/abuse');
const { createWindowStore, resetRateLimits } = require('../common/middleware/rateLimiter');
const { generateAccessToken, generateRefreshToken } = require('../modules/auth/token');
const { requestAiExplanation } = require('../modules/explanations/openAiCompatibleClient');
const { aiCircuitBreaker } = require('../modules/explanations/circuitBreaker');
const auth = require('../modules/auth/auth.service');
const tokens = require('../db/repositories/refreshTokenRepository');
const explanations = require('../db/repositories/aiExplanationRepository');
const runs = require('../db/repositories/solverRunRepository');
const reports = require('../modules/reports/report.service');
const createApp = require('../app');
const realFetch = global.fetch;
const testUsers = { one: randomUUID(), two: randomUUID() };
const testSessionId = randomUUID();

beforeEach(() => {
  resetRateLimits();
  aiCircuitBreaker.reset();
  env.TRUSTED_PROXY_CIDRS = [];
  jest.spyOn(tokens, 'hasActiveSession').mockResolvedValue(true);
});
afterEach(() => {
  jest.restoreAllMocks();
  global.fetch = realFetch;
});

async function withApp(exercise) {
  const server = createApp().listen(0, '127.0.0.1');
  await once(server, 'listening');
  try {
    await exercise((path, { body, user, headers } = {}) => realFetch(
      `http://127.0.0.1:${server.address().port}/api/v1${path}`, {
        method: body === undefined ? 'GET' : 'POST',
        headers: {
          ...(body === undefined ? {} : { 'Content-Type': 'application/json' }),
          ...(user ? { Authorization: `Bearer ${generateAccessToken(testUsers[user], testSessionId)}` } : {}),
          ...headers,
        },
        body: body === undefined ? undefined : JSON.stringify(body),
      }
    ));
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
}

async function expectLimited(response) {
  expect(response.status).toBe(429);
  const { error } = await response.json();
  expect(error.code).toBe('RATE_LIMIT_EXCEEDED');
  expect(error.details.retryAfterSeconds).toBeGreaterThan(0);
  expect(response.headers.get('Retry-After')).toBe(String(error.details.retryAfterSeconds));
  expect(response.headers.get('Cache-Control')).toContain('no-store');
}

test('expired counters release capacity and saturated buckets do not evict live identities', () => {
  let time = 0;
  const store = createWindowStore({
    global: { max: 2, windowMs: 10_000 }, user: { max: 1, windowMs: 5_000 },
  }, 1, () => time);
  const admit = (account) => store.consume([['global', 'all'], ['user', account]]);
  admit('one');
  expect(() => admit('one')).toThrow();
  expect(() => admit('two')).toThrow();
  time = 5000;
  store.sweep();
  admit('two'); // The rejected admissions did not spend the global quota.
  expect(() => admit('two')).toThrow();
  time = 10_000;
  admit('one');
});

test('configuration rejects unsafe trust rules and invalid overrides', () => {
  for (const value of ['true', 'loopback', '0.0.0.0/0', '::/0', '127.0.0.1/33', 'no-such-proxy']) {
    expect(() => parseTrustedProxies(value)).toThrow('TRUSTED_PROXY_CIDRS');
  }
  expect(parseTrustedProxies('192.0.2.4, 2001:db8::/64')).toHaveLength(2);
  for (const value of ['[]', '{"loginIp":0}', '{"loginIp":1.5}', '{"loginIP":3}']) {
    expect(() => readAbuseConfig({ RATE_LIMIT_OVERRIDES: value })).toThrow('RATE_LIMIT_OVERRIDES');
  }
});

test('untrusted forwarding headers cannot rotate an IP quota', async () => {
  await withApp(async (request) => {
    const solve = (ip) => request('/solve/root/bisection', {
      headers: { 'X-Forwarded-For': ip, Forwarded: `for=${ip}` }, body: {},
    });
    expect((await solve('198.51.100.1')).status).toBe(400);
    await expectLimited(await solve('198.51.100.2'));
  });
});

test('trusted proxies stop at the first untrusted hop and group IPv6 rotations', async () => {
  env.TRUSTED_PROXY_CIDRS = parseTrustedProxies('127.0.0.1');
  await withApp(async (request) => {
    const solve = (ip) => request('/solve/root/bisection', { headers: { 'X-Forwarded-For': ip }, body: {} });
    expect((await solve('198.51.100.1, 203.0.113.1')).status).toBe(400);
    await expectLimited(await solve('198.51.100.2, 203.0.113.1'));
    expect((await solve('203.0.113.2')).status).toBe(400);
    expect((await solve('2001:db8:10::1')).status).toBe(400);
    await expectLimited(await solve('2001:db8:10::2'));
  });
});

test('login and registration have independent quotas and refresh keys on verified users', async () => {
  jest.spyOn(auth, 'login').mockResolvedValue({});
  jest.spyOn(auth, 'register').mockResolvedValue({});
  jest.spyOn(tokens, 'lockActiveUser').mockResolvedValue(true);
  const lookup = jest.spyOn(tokens, 'findByTokenHash').mockResolvedValue(null);
  await withApp(async (request) => {
    const credentials = { email: 'one@example.com', password: 'example123' };
    expect((await request('/auth/login', { body: credentials })).status).toBe(200);
    await expectLimited(await request('/auth/login', { body: { ...credentials, email: ' ONE@example.com ' } }));
    expect((await request('/auth/login', { body: { ...credentials, email: 'two@example.com' } })).status).toBe(200);
    expect((await request('/auth/register', { body: credentials })).status).toBe(201);
    await expectLimited(await request('/auth/register', { body: credentials }));
    const refresh = (user) => request('/auth/refresh', { body: { refreshToken: generateRefreshToken(testUsers[user]) } });
    expect((await refresh('one')).status).toBe(401);
    await expectLimited(await refresh('one'));
    expect((await refresh('two')).status).toBe(401);
    expect(lookup).toHaveBeenCalledTimes(2);
  });
});

test('authenticated history limits are independent on the same network', async () => {
  const list = jest.spyOn(runs, 'findByUserId').mockResolvedValue({ runs: [], total: 0 });
  await withApp(async (request) => {
    const history = (user) => request('/users/me/history', { user });
    expect((await history('one')).status).toBe(200);
    await expectLimited(await history('one'));
    expect((await history('two')).status).toBe(200);
    expect(list).toHaveBeenCalledTimes(2);
  });
});

test('heavy solver limits apply to validated explicit and inferred step counts', async () => {
  jest.spyOn(runs, 'create').mockResolvedValue({ id: 'stored-run' });
  await withApp(async (request) => {
    const solve = (body) => request('/solve/ode/euler', { user: 'one', body: {
      equation: '1', x0: 0, y0: 0, h: 1, ...body,
    } });
    expect((await solve({ steps: 1001 })).status).toBe(200);
    await expectLimited(await solve({ xn: 1001 }));
    expect((await solve({ steps: 2 })).status).toBe(200);
    expect((await solve({ steps: 2 })).status).toBe(200);
    await expectLimited(await solve({ steps: 2 }));
  });
});

test('rejects oversized numerical work before persistence', async () => {
  const persist = jest.spyOn(runs, 'create');
  await withApp(async (request) => {
    const ode = await request('/solve/ode/euler', {
      user: 'one', body: { equation: '1', x0: 0, y0: 0, h: 1, xn: 10001 },
    });
    expect(ode.status).toBe(400);
    expect((await ode.json()).error.details.fields).toEqual(expect.arrayContaining([
      expect.objectContaining({ field: 'xn' }),
    ]));
    const matrix = await request('/solve/linear/gauss-elimination', {
      user: 'one', body: { matrix: Array.from({ length: 33 }, () => Array(33).fill(1)), constants: Array(33).fill(1) },
    });
    expect(matrix.status).toBe(400);
    const linear = await request('/solve/linear/jacobi', {
      user: 'one',
      body: {
        matrix: Array.from({ length: 32 }, () => Array(32).fill(1)),
        constants: Array(32).fill(1),
        maxIterations: 1001,
      },
    });
    expect(linear.status).toBe(400);
    expect((await linear.json()).error).toMatchObject({
      code: 'SOLVER_PRECONDITION_FAILED', details: { maxIterations: 1000 },
    });
    expect(persist).not.toHaveBeenCalled();
  });
});

test('PDF concurrency covers streamed delivery and is released after a stream error', async () => {
  const id = 'e0f76e88-c50f-4636-80a2-85cae5dba532';
  const lookup = jest.spyOn(runs, 'findOwnedReportRun').mockResolvedValue({ id, method: 'root/newton' });
  const source = new PassThrough();
  source.write('%PDF-1.3\n');
  const generate = jest.spyOn(reports, 'createSolverReportStream').mockReturnValueOnce(source);
  await withApp(async (request) => {
    const pdf = () => request('/reports/' + id, { body: {}, user: 'one' });
    const first = await pdf();
    try {
      expect(first.status).toBe(200);
      expect(first.headers.get('content-type')).toBe('application/pdf');
      expect(lookup).toHaveBeenCalledWith(id, testUsers.one);
      await expectLimited(await pdf());
      expect(generate).toHaveBeenCalledTimes(1);
    } finally {
      source.destroy(new Error('renderer interrupted'));
    }
    await expect(first.arrayBuffer()).rejects.toThrow();
    resetRateLimits();
    generate.mockReturnValueOnce(Readable.from([Buffer.from('test report')]));
    expect(await (await pdf()).text()).toBe('test report');
  });
});

test('provider retries count and the third attempt is blocked before network I/O', async () => {
  global.fetch = jest.fn().mockResolvedValue(new Response('unavailable', { status: 503 }));
  await expect(requestAiExplanation([], { initialBackoffMs: 0 })).rejects.toMatchObject({ statusCode: 429 });
  expect(global.fetch).toHaveBeenCalledTimes(2);
});

test('provider timeout remains active after response headers arrive', async () => {
  const original = env.AI_TIMEOUT_MS;
  env.AI_TIMEOUT_MS = 20;
  const cancel = jest.fn();
  global.fetch = jest.fn(async () => new Response(new ReadableStream({ cancel })));
  try {
    await expect(requestAiExplanation([], { maxRetries: 0 })).rejects.toMatchObject({
      statusCode: 502, details: { timeoutMs: 20 },
    });
    expect(cancel).toHaveBeenCalled();
    expect(global.fetch).toHaveBeenCalledTimes(1);
  } finally {
    env.AI_TIMEOUT_MS = original;
  }
});

test('exhausted AI quota returns HTTP 429 before SSE while a cache hit still streams', async () => {
  const lookup = jest.spyOn(explanations, 'findByPromptHash').mockResolvedValue(null);
  global.fetch = jest.fn().mockResolvedValue(new Response(
    'data: {"choices":[{"delta":{"content":"answer"},"finish_reason":"stop"}]}\n\ndata: [DONE]\n\n'
  ));
  jest.spyOn(explanations, 'create').mockResolvedValue({});
  await withApp(async (request) => {
    const stream = () => request('/explain/stream', { body: {
      solverResult: { method: 'Bisection Method', status: 'converged', finalAnswer: { root: 1 } },
    } });
    expect(await (await stream()).text()).toContain('event: complete');
    await expectLimited(await stream());
    lookup.mockResolvedValue({ responseText: 'cached answer' });
    expect(await (await stream()).text()).toContain('cached answer');
    expect(global.fetch).toHaveBeenCalledTimes(1);
  });
});
