'use strict';

const env = require('../config/env');
const { prisma } = require('../db');
const { startServer } = require('../server');
const runs = require('../db/repositories/solverRunRepository');
const explanations = require('../db/repositories/aiExplanationRepository');

const realFetch = global.fetch;
const original = { ...env };
let runtime;

beforeEach(() => Object.assign(env, {
  BIND_HOST: '127.0.0.1', PORT: 0, SHUTDOWN_GRACE_MS: 1000,
}));

afterEach(async () => {
  try {
    await runtime?.shutdown();
  } finally {
    runtime = undefined;
    jest.restoreAllMocks();
    global.fetch = realFetch;
    Object.assign(env, original);
  }
});

async function start() {
  runtime = await startServer();
  return `http://127.0.0.1:${runtime.server.address().port}`;
}

test('liveness stays healthy when PostgreSQL readiness fails', async () => {
  const base = await start();
  const probe = jest.spyOn(prisma, '$queryRaw').mockRejectedValue(new Error('private database diagnostic'));
  const live = await realFetch(base + '/live');
  expect(live.status).toBe(200);
  expect(await live.json()).toEqual({ status: 'alive' });
  expect(probe).not.toHaveBeenCalled();
  for (const path of ['/ready', '/health']) {
    const result = await realFetch(base + path);
    expect(result.status).toBe(503);
    expect(await result.json()).toEqual({ status: 'unhealthy', database: 'unavailable' });
  }
});

test('shutdown drains an admitted write before disconnecting the database', async () => {
  const base = await start();
  const started = Promise.withResolvers();
  const write = Promise.withResolvers();
  jest.spyOn(runs, 'create').mockImplementation(() => {
    started.resolve();
    return write.promise;
  });
  const disconnect = jest.spyOn(prisma, '$disconnect');

  const result = realFetch(base + '/api/v1/solve/root/bisection', {
    method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ equation: 'x^2 - 4', lowerBound: 0, upperBound: 3 }),
  });
  try {
    await started.promise;
    const stopping = runtime.shutdown();
    expect(disconnect).not.toHaveBeenCalled();
    write.resolve({ id: 'fixture', createdAt: new Date() });
    const response = await result;
    expect(response.status).toBe(200);
    await response.json();
    expect(await stopping).toBe(false);
    expect(disconnect).toHaveBeenCalledTimes(1);
  } finally {
    write.resolve();
  }
});

test('shutdown deadline closes a live SSE response and cancels its provider', async () => {
  const base = await start();
  const cancelled = Promise.withResolvers();
  jest.spyOn(explanations, 'findByPromptHash').mockResolvedValue(null);
  global.fetch = jest.fn((_url, { signal }) => {
    signal.addEventListener('abort', cancelled.resolve, { once: true });
    return new Response(new ReadableStream(), {
      headers: { 'Content-Type': 'text/event-stream' },
    });
  });
  const response = await realFetch(base + '/api/v1/explain/stream', {
    method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      solverResult: { method: 'bisection', status: 'converged', finalAnswer: { root: 2 } },
    }),
  });
  expect(response.status).toBe(200);
  const reader = response.body.getReader();
  const ready = await reader.read();
  expect(new TextDecoder().decode(ready.value)).toContain('event: ready');
  const closed = expect(reader.read()).rejects.toThrow();
  expect(await runtime.shutdown()).toBe(true);
  await closed;
  await cancelled.promise;
});
