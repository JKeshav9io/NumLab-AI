'use strict';

const env = require('../../config/env');
const logger = require('../../config/logger');
const { hashCanonical } = require('../../common/utils/cacheKey');
const { requestCancelled, untilAborted } = require('../../common/utils/cancellation');
const { checkAiCallQuota } = require('../../common/middleware/rateLimiter');
const { AppError, errorCodes } = require('../../common/errors');
const aiExplanationRepository = require('../../db/repositories/aiExplanationRepository');
const { buildExplainMessages } = require('./promptBuilder');
const { requestAiExplanation } = require('./openAiCompatibleClient');
const { streamAiExplanation } = require('./streamAiExplanation');
const { readCompletion } = require('./providerTransport');

const CACHE_TTL_DAYS = 30;
const CACHE_TTL_MS = CACHE_TTL_DAYS * 24 * 60 * 60 * 1000;
const inFlight = new Map();

async function explainSolverResult(params, options = {}) {
  const { solverResult, focus = 'steps', includeGraphSummary = false } = params;
  const { signal } = options;
  if (signal?.aborted) throw requestCancelled();
  const messages = buildExplainMessages({ solverResult, focus, includeGraphSummary });
  const promptHash = hashCanonical({
    version: 2,
    model: env.AI_MODEL,
    provider: env.AI_BASE_URL,
    actor: params.userId ? ['user', params.userId] : ['guest', params.clientIp ?? 'unknown'],
    solverRunId: params.solverRunId ?? null,
    messages,
  });

  let task = inFlight.get(promptHash);
  let receivesDeltas = false;
  if (!task) {
    if (inFlight.size >= env.abuse.concurrency.explainWork) throw busy();
    const entry = { controller: new AbortController(), waiters: 0 };
    const forward = (callback) => async (...args) => {
      if (signal?.aborted) return;
      try {
        await callback?.(...args);
      } catch (error) {
        if (!signal?.aborted) throw error;
      }
    };
    receivesDeltas = options.onDelta !== undefined;
    const stream = receivesDeltas ? {
      onAccepted: forward(options.onAccepted),
      onDelta: forward((...args) => options.onDelta(...args)),
    } : null;
    entry.promise = Promise.resolve()
      .then(() => generate({ ...params, focus }, messages, promptHash, entry.controller.signal, stream))
      .finally(() => inFlight.delete(promptHash));
    inFlight.set(promptHash, entry);
    options.trackWork?.(entry.promise);
    task = entry;
  }
  if (task.controller.signal.aborted) throw busy();
  task.waiters++;
  try {
    const result = await (signal ? untilAborted(task.promise, signal) : task.promise);
    if (!receivesDeltas || result.cached) await options.onDelta?.(result.explanation);
    return { ...result, focus, source: { method: solverResult.method, status: solverResult.status } };
  } catch (error) {
    if (signal?.aborted) throw requestCancelled();
    throw error;
  } finally {
    if (--task.waiters === 0 && inFlight.get(promptHash) === task) task.controller.abort(requestCancelled());
  }
}

async function generate(params, messages, promptHash, signal, stream) {
  const { clientIp = 'anonymous', solverRunId = null, userId = null, focus } = params;
  try {
    const cached = await aiExplanationRepository.findByPromptHash(promptHash);
    signal.throwIfAborted();
    if (cached?.responseText) {
      const explanation = readCompletion(cached.responseText);
      return { explanation, model: 'cached', usage: { total_tokens: 0, cached: true }, cached: true };
    }
  } catch (error) {
    signal.throwIfAborted();
    logger.warn({ code: error.code }, 'AI explanation cache entry unavailable');
  }

  signal.throwIfAborted();
  checkAiCallQuota(clientIp, userId);
  const providerResult = stream
    ? await streamAiExplanation(messages, { ...stream, signal })
    : await requestAiExplanation(messages, { signal });
  signal.throwIfAborted();
  try {
    // Keep the shared task published through the write so a late joiner does
    // not start another provider call in the interval before persistence.
    await aiExplanationRepository.create({
      solverRunId, userId, focusMode: focus, promptHash,
      responseText: providerResult.explanation,
      expiresAt: new Date(Date.now() + CACHE_TTL_MS),
    });
  } catch (error) {
    logger.warn({ code: error.code }, 'AI explanation cache write failed');
  }
  return { ...providerResult, cached: false };
}

function busy() {
  return new AppError('Too many explanations in progress. Please retry later.', 429,
    errorCodes.RATE_LIMIT_EXCEEDED, { retryAfterSeconds: 1 });
}

module.exports = { explainSolverResult, CACHE_TTL_DAYS, CACHE_TTL_MS };
