'use strict';

const { setTimeout: delay } = require('node:timers/promises');
const logger = require('../../config/logger');
const { AppError } = require('../../common/errors');
const { aiCircuitBreaker } = require('./circuitBreaker');
const {
  MAX_JSON_BYTES, openProviderResponse, providerError, publicModel,
  readCompletion, readProviderText, withProviderDeadline,
} = require('./providerTransport');

const MAX_RETRIES = 2;
const INITIAL_BACKOFF_MS = process.env.NODE_ENV === 'test' ? 5 : 300;
const RETRYABLE_STATUS = new Set([500, 502, 503, 504]);
const ESTIMATED_COST_PER_1K_TOKENS = 0.0015;

async function sendSingleAttempt(messages, signal) {
  const response = await openProviderResponse(messages, signal);
  let text = '';
  for await (const part of readProviderText(response, signal, MAX_JSON_BYTES)) text += part;

  let payload;
  try {
    payload = JSON.parse(text);
  } catch {
    throw providerError('AI provider returned invalid JSON');
  }
  const choice = payload?.choices?.[0];
  if (payload?.error || choice?.finish_reason !== 'stop') {
    throw providerError();
  }
  const explanation = readCompletion(choice?.message?.content);
  const usage = {};
  for (const key of ['prompt_tokens', 'completion_tokens', 'total_tokens']) {
    const value = payload.usage?.[key];
    if (Number.isSafeInteger(value) && value >= 0) usage[key] = value;
  }
  const estimatedCostUsd = ((usage.total_tokens ?? 0) / 1000) * ESTIMATED_COST_PER_1K_TOKENS;
  logger.info({
    promptTokens: usage.prompt_tokens,
    completionTokens: usage.completion_tokens,
    totalTokens: usage.total_tokens,
    estimatedCostUsd: Number(estimatedCostUsd.toFixed(6)),
  }, 'AI completion usage and cost estimate');
  return { explanation, model: publicModel(payload.model), usage };
}

async function requestAiExplanation(messages, { signal, maxRetries = MAX_RETRIES, initialBackoffMs = INITIAL_BACKOFF_MS } = {}) {
  const retryLimit = Number.isSafeInteger(maxRetries) ? Math.max(0, Math.min(MAX_RETRIES, maxRetries)) : MAX_RETRIES;
  const baseDelay = Number.isFinite(initialBackoffMs) ? Math.max(0, Math.min(300, initialBackoffMs)) : INITIAL_BACKOFF_MS;
  return aiCircuitBreaker.execute(({ probe }) => withProviderDeadline(signal, async (upstream) => {
    for (let attempt = 0; ; attempt++) {
      try {
        return await sendSingleAttempt(messages, upstream);
      } catch (error) {
        if (!(error instanceof AppError) || probe || attempt >= retryLimit || error.details?.retryAfter
          || !RETRYABLE_STATUS.has(error.details?.status) || aiCircuitBreaker.getState() !== 'CLOSED') throw error;
        const backoff = Math.floor(baseDelay * 2 ** attempt * (0.5 + Math.random() / 2));
        logger.warn({ attempt: attempt + 1, backoffMs: backoff }, 'Retrying transient AI provider response');
        await delay(backoff, undefined, { signal: upstream });
        if (aiCircuitBreaker.getState() !== 'CLOSED') throw error;
      }
    }
  }));
}

module.exports = { requestAiExplanation };
