'use strict';

jest.mock('../db/repositories/aiExplanationRepository', () => ({
  findByPromptHash: jest.fn().mockResolvedValue(null),
  create: jest.fn().mockResolvedValue({}),
}));
jest.mock('../db/repositories/refreshTokenRepository', () => ({
  hasActiveSession: jest.fn().mockResolvedValue(true),
}));

const { randomUUID } = require('node:crypto');
const { once } = require('node:events');
const { streamAiExplanation } = require('../modules/explanations/streamAiExplanation');
const { requestAiExplanation } = require('../modules/explanations/openAiCompatibleClient');
const { explainSolverResult } = require('../modules/explanations/explanation.service');
const { aiCircuitBreaker } = require('../modules/explanations/circuitBreaker');
const repository = require('../db/repositories/aiExplanationRepository');
const { resetRateLimits } = require('../common/middleware/rateLimiter');
const createApp = require('../app');
const nativeFetch = global.fetch;
const encoder = new TextEncoder();
const delta = (text) => `data: ${JSON.stringify({ choices: [{ delta: { content: text } }] })}\r\n\r\n`;
const stop = 'data: {"choices":[{"delta":{},"finish_reason":"stop"}]}\r\n\r\ndata: [DONE]\r\n\r\n';

function provider(chunks) {
  return { ok: true, body: new ReadableStream({ start(controller) { chunks.forEach((chunk) => controller.enqueue(typeof chunk === 'string' ? encoder.encode(chunk) : chunk)); controller.close(); } }) };
}

beforeEach(() => {
  jest.clearAllMocks();
  aiCircuitBreaker.reset();
  resetRateLimits();
  repository.findByPromptHash.mockResolvedValue(null);
  global.fetch = jest.fn();
});
afterEach(() => { global.fetch = nativeFetch; });

test('provider deltas are forwarded progressively, including UTF-8 and CRLF split across chunks', async () => {
  const bytes = encoder.encode(delta('α') + delta(' + β') + stop);
  global.fetch.mockResolvedValue(provider(Array.from(bytes, (byte) => new Uint8Array([byte]))));
  const received = [];
  const result = await streamAiExplanation([], { onDelta: (text) => received.push(text) });
  expect(received).toEqual(['α', ' + β']);
  expect(result.explanation).toBe('α + β');
  expect(JSON.parse(global.fetch.mock.calls[0][1].body).stream).toBe(true);
});

test.each([
  [delta('Partial')],
  [delta('Partial'), 'data: {bad json}\n\n'],
  [delta('Partial'), 'data: {"choices":[{"finish_reason":"length"}]}\n\n'],
  [delta('Partial'), 'data: [DONE]\n\n'],
])('interrupted or truncated responses fail and are never silently completed', async (...chunks) => {
  global.fetch.mockResolvedValue(provider(chunks));
  await expect(streamAiExplanation([], { onDelta: () => {} })).rejects.toMatchObject({ code: 'AI_SERVICE_ERROR' });
  expect(global.fetch).toHaveBeenCalledTimes(1);
});

test('provider bytes and finish reasons limit responses independently of provider token claims', async () => {
  global.fetch.mockResolvedValueOnce(new Response(' '.repeat(64 * 1024 + 1)))
    .mockResolvedValueOnce(Response.json({ choices: [{ finish_reason: 'length', message: { content: 'Partial' } }] }))
    .mockResolvedValueOnce(provider([delta('a'.repeat(17 * 1024)), stop]));
  await expect(requestAiExplanation([])).rejects.toMatchObject({ code: 'AI_SERVICE_ERROR' });
  await expect(requestAiExplanation([])).rejects.toMatchObject({ code: 'AI_SERVICE_ERROR' });
  await expect(streamAiExplanation([])).rejects.toMatchObject({ code: 'AI_SERVICE_ERROR' });
  expect(global.fetch).toHaveBeenCalledTimes(3);
});

test('provider Retry-After responses never cause immediate retries', async () => {
  global.fetch.mockResolvedValueOnce(new Response('', { status: 503, headers: { 'Retry-After': '5' } }));
  await expect(requestAiExplanation([])).rejects.toMatchObject({ code: 'AI_SERVICE_ERROR' });
  expect(global.fetch).toHaveBeenCalledTimes(1);
});

test('a stalled event stream times out, cancels the reader and discards partial text', async () => {
  const env = require('../config/env');
  const timeout = env.AI_TIMEOUT_MS;
  env.AI_TIMEOUT_MS = 20;
  const cancel = jest.fn();
  global.fetch.mockResolvedValueOnce({
    ok: true,
    body: new ReadableStream({
      start(controller) { controller.enqueue(encoder.encode(delta('partial'))); },
      cancel,
    }),
  });
  try {
    await expect(streamAiExplanation([])).rejects.toMatchObject({ details: { timeoutMs: 20 } });
    expect(cancel).toHaveBeenCalled();
    expect(global.fetch).toHaveBeenCalledTimes(1);
  } finally {
    env.AI_TIMEOUT_MS = timeout;
  }
});

const sharedParams = {
  solverResult: { method: 'Bisection Method', status: 'converged', finalAnswer: { root: 1 } },
  clientIp: '192.0.2.10',
};

test('identical same-scope callers share one request and the leader can disconnect without sacrificing a waiter', async () => {
  let providerController;
  let upstream;
  const received = Promise.withResolvers();
  global.fetch.mockImplementation(async (_url, options) => {
    upstream = options.signal;
    return { ok: true, body: new ReadableStream({
      start(controller) {
        providerController = controller;
        controller.enqueue(encoder.encode(delta('First')));
      },
    }) };
  });
  const leader = new AbortController();
  const first = explainSolverResult(sharedParams, { signal: leader.signal, onDelta: received.resolve });
  await received.promise;
  const follower = explainSolverResult(sharedParams);
  try {
    leader.abort();
    await expect(first).rejects.toMatchObject({ code: 'REQUEST_CANCELLED' });
    expect(upstream.aborted).toBe(false);
  } finally {
    providerController.enqueue(encoder.encode(delta(' and final') + stop));
    providerController.close();
  }
  await expect(follower).resolves.toMatchObject({ explanation: 'First and final' });
  expect(repository.findByPromptHash).toHaveBeenCalledTimes(1);
  expect(repository.create).toHaveBeenCalledTimes(1);
  expect(global.fetch).toHaveBeenCalledTimes(1);
});

test('cancelling the only JSON caller aborts the provider and leaves no cached answer', async () => {
  const caller = new AbortController();
  const started = Promise.withResolvers();
  const cancelled = Promise.withResolvers();
  const cancel = jest.fn(cancelled.resolve);
  global.fetch.mockImplementation(async (_url, options) => {
    started.resolve(options.signal);
    return new Response(new ReadableStream({ cancel }));
  });
  const pending = explainSolverResult(sharedParams, { signal: caller.signal });
  const upstream = await started.promise;
  caller.abort();
  await expect(pending).rejects.toMatchObject({ code: 'REQUEST_CANCELLED' });
  await cancelled.promise;
  expect(upstream.aborted).toBe(true);
  expect(cancel).toHaveBeenCalled();
  expect(repository.create).not.toHaveBeenCalled();
  expect(aiCircuitBreaker.consecutiveFailures).toBe(0);
});

test('identical solver data from different actors gets distinct cache keys', async () => {
  repository.findByPromptHash.mockResolvedValue({ responseText: 'cached' });
  await Promise.all(['user-one', 'user-two'].map((userId) => explainSolverResult({ ...sharedParams, userId })));
  const hashes = repository.findByPromptHash.mock.calls.map(([hash]) => hash);
  expect(new Set(hashes).size).toBe(2);
  expect(global.fetch).not.toHaveBeenCalled();
});

test('HTTP stream sends a delta before the provider finishes and then a completion event', async () => {
  let providerController;
  global.fetch.mockResolvedValue({ ok: true, body: new ReadableStream({ start(controller) {
    providerController = controller;
    controller.enqueue(encoder.encode(delta('First part')));
  } }) });
  const server = createApp().listen(0, '127.0.0.1');
  await once(server, 'listening');
  try {
    const response = await nativeFetch(`http://127.0.0.1:${server.address().port}/api/v1/explain/stream`, {
      method: 'POST', headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${require('../modules/auth/token').generateAccessToken(randomUUID(), randomUUID())}`,
      },
      body: JSON.stringify({ solverResult: { method: 'Bisection Method', status: 'converged', finalAnswer: { root: 1 } } }),
    });
    expect(response.headers.get('content-type')).toContain('text/event-stream');
    expect(response.headers.get('cache-control')).toBe('private, no-store, no-transform');
    const reader = response.body.getReader();
    const decoder = new TextDecoder();
    let text = '';
    while (!text.includes('event: delta')) text += decoder.decode((await reader.read()).value);
    expect(text).toContain('First part');
    expect(text).not.toContain('event: complete');
    providerController.enqueue(encoder.encode(delta(' and second') + stop));
    providerController.close();
    while (true) {
      const { value, done } = await reader.read();
      if (done) break;
      text += decoder.decode(value);
    }
    expect(text).toContain('event: complete');
    expect(text).toContain('First part and second');
    expect(text).not.toMatch(/requestId|timestamp|model|tokens/);
    expect(repository.create).toHaveBeenCalledWith(expect.objectContaining({ responseText: 'First part and second' }));
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
});

test('cache hits are delivered without a provider request', async () => {
  repository.findByPromptHash.mockResolvedValue({ responseText: 'Saved explanation', focusMode: 'steps' });
  const { explainSolverResult } = require('../modules/explanations/explanation.service');
  const deltas = [];
  const result = await explainSolverResult({ solverResult: { method: 'Jacobi', status: 'converged', finalAnswer: { solution: [1] } } }, { onDelta: (text) => deltas.push(text) });
  expect(deltas).toEqual(['Saved explanation']);
  expect(result.explanation).toBe('Saved explanation');
  expect(global.fetch).not.toHaveBeenCalled();
});

test('client cancellation aborts the provider and does not cache a partial response', async () => {
  const cancellation = new AbortController();
  global.fetch.mockImplementation(async (_url, options) => ({ ok: true, body: new ReadableStream({ start(controller) {
    controller.enqueue(encoder.encode(delta('Partial')));
    options.signal.addEventListener('abort', () => controller.error(new Error('aborted')));
  } }) }));
  await expect(streamAiExplanation([], { signal: cancellation.signal, onDelta: () => cancellation.abort() })).rejects.toMatchObject({ code: 'REQUEST_CANCELLED' });
  expect(repository.create).not.toHaveBeenCalled();
  expect(aiCircuitBreaker.consecutiveFailures).toBe(0);
});
