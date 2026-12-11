'use strict';

jest.mock('../db/repositories/aiExplanationRepository', () => ({
  findByPromptHash: jest.fn().mockResolvedValue(null),
  create: jest.fn().mockResolvedValue({}),
}));

const { once } = require('node:events');
const { streamAiExplanation } = require('../modules/explanations/streamAiExplanation');
const { aiCircuitBreaker } = require('../modules/explanations/circuitBreaker');
const repository = require('../db/repositories/aiExplanationRepository');
const { resetAiCallQuota } = require('../common/middleware/rateLimiter');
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
  resetAiCallQuota();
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
])('interrupted or truncated responses fail and are never silently completed', async (...chunks) => {
  global.fetch.mockResolvedValue(provider(chunks));
  await expect(streamAiExplanation([], { onDelta: () => {} })).rejects.toMatchObject({ code: 'AI_SERVICE_ERROR' });
  expect(global.fetch).toHaveBeenCalledTimes(1);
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
        Authorization: `Bearer ${require('../modules/auth/token').generateAccessToken('stream-user')}`,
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
