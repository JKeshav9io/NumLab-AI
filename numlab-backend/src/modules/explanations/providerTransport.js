'use strict';

const env = require('../../config/env');
const { AppError, errorCodes } = require('../../common/errors');
const { requestCancelled, untilAborted } = require('../../common/utils/cancellation');
const { checkProviderAttemptQuota } = require('../../common/middleware/rateLimiter');

const MAX_COMPLETION_BYTES = 16 * 1024;
const MAX_JSON_BYTES = 64 * 1024;
const MAX_STREAM_BYTES = 256 * 1024;

function providerError(message = 'AI provider returned an invalid explanation response', details) {
  return new AppError(message, 502, errorCodes.AI_SERVICE_ERROR, details);
}

function readCompletion(text) {
  if (typeof text !== 'string' || Buffer.byteLength(text) > MAX_COMPLETION_BYTES || !text.trim()) {
    throw providerError();
  }
  const sanitized = visibleText(text).trim();
  if (!sanitized) throw providerError();
  return sanitized;
}

function visibleText(text) {
  return text.replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f\u202a-\u202e\u2066-\u2069]/g, '');
}

function publicModel(model) {
  return typeof model === 'string' && /^[\w./:-]{1,100}$/.test(model) ? model : env.AI_MODEL;
}

async function withProviderDeadline(signal, action) {
  if (signal?.aborted) throw requestCancelled();
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), env.AI_TIMEOUT_MS);
  const upstream = signal ? AbortSignal.any([signal, controller.signal]) : controller.signal;
  try {
    return await action(upstream);
  } catch (error) {
    if (signal?.aborted) throw requestCancelled();
    if (controller.signal.aborted || error?.name === 'AbortError') {
      throw providerError('AI provider request timed out', { timeoutMs: env.AI_TIMEOUT_MS });
    }
    throw error;
  } finally {
    clearTimeout(timeout);
    controller.abort();
  }
}

async function openProviderResponse(messages, signal, stream = false) {
  signal.throwIfAborted();
  checkProviderAttemptQuota();
  const endpoint = `${env.AI_BASE_URL.replace(/\/$/, '')}/chat/completions`;
  let response;
  try {
    response = await fetch(endpoint, {
      method: 'POST',
      redirect: 'error',
      headers: {
        Authorization: `Bearer ${env.AI_API_KEY}`,
        'Content-Type': 'application/json',
        Accept: stream ? 'text/event-stream' : 'application/json',
      },
      body: JSON.stringify({
        model: env.AI_MODEL,
        messages,
        temperature: 0.2,
        max_tokens: env.AI_MAX_TOKENS,
        ...(stream ? { stream: true } : {}),
      }),
      signal,
    });
  } catch (error) {
    if (signal.aborted || error?.name === 'AbortError') throw error;
    // Delivery is ambiguous when the connection fails. Retrying can duplicate billable work.
    throw providerError('AI provider request failed');
  }
  if (!response.ok) {
    response.body?.cancel().catch(() => {});
    throw providerError('AI provider request failed', {
      status: response.status,
      retryAfter: response.headers?.has('retry-after') === true,
    });
  }
  return response;
}

async function* readProviderText(response, signal, byteLimit) {
  if (!response.body || Number(response.headers?.get('content-length')) > byteLimit) {
    response.body?.cancel().catch(() => {});
    throw providerError();
  }
  const reader = response.body.getReader();
  const decoder = new TextDecoder('utf-8', { fatal: true });
  let bytes = 0;
  try {
    while (true) {
      signal.throwIfAborted();
      const { value, done } = await untilAborted(reader.read(), signal);
      if (done) break;
      bytes += value.byteLength;
      if (bytes > byteLimit) throw providerError('AI provider response exceeded its size limit');
      yield decoder.decode(value, { stream: true });
    }
    const remaining = decoder.decode();
    if (remaining) yield remaining;
  } catch (error) {
    if (signal.aborted || error instanceof AppError) throw error;
    throw providerError();
  } finally {
    reader.cancel().catch(() => {});
    reader.releaseLock();
  }
}

module.exports = {
  MAX_COMPLETION_BYTES, MAX_JSON_BYTES, MAX_STREAM_BYTES, openProviderResponse,
  providerError, publicModel, readCompletion, readProviderText, withProviderDeadline, visibleText,
};
