'use strict';

const env = require('../../config/env');
const { AppError, errorCodes } = require('../../common/errors');
const { aiCircuitBreaker } = require('./circuitBreaker');

const streamError = () => new AppError('The explanation could not be completed. Please retry.', 502, errorCodes.AI_SERVICE_ERROR);

/** Forward actual provider deltas; never replay a partially delivered request. */
async function streamAiExplanation(messages, { onDelta, signal } = {}) {
  return aiCircuitBreaker.execute(async () => {
    const controller = new AbortController();
    const abort = () => controller.abort();
    if (signal?.aborted) abort();
    signal?.addEventListener('abort', abort, { once: true });
    const timeout = setTimeout(abort, env.AI_TIMEOUT_MS);
    let reader;
    try {
      const response = await fetch(`${env.AI_BASE_URL.replace(/\/$/, '')}/chat/completions`, {
        method: 'POST',
        headers: { Authorization: `Bearer ${env.AI_API_KEY}`, 'Content-Type': 'application/json' },
        body: JSON.stringify({ model: env.AI_MODEL, messages, temperature: 0.2, max_tokens: env.AI_MAX_TOKENS, stream: true }),
        signal: controller.signal,
      });
      if (!response.ok || !response.body) throw streamError();
      reader = response.body.getReader();
      const decoder = new TextDecoder();
      let pending = '';
      let explanation = '';
      let finished = false;
      let stopped = false;
      let model = env.AI_MODEL;
      while (!finished) {
        const { value, done } = await reader.read();
        pending += done ? decoder.decode() : decoder.decode(value, { stream: true });
        if (pending.length > 1024 * 1024) throw streamError();
        // CRLF can itself be split across network chunks.
        let boundary;
        while ((boundary = /\r?\n\r?\n/.exec(pending))) {
          const frame = pending.slice(0, boundary.index);
          pending = pending.slice(boundary.index + boundary[0].length);
          const data = frame.split(/\r?\n/).filter((line) => line.startsWith('data:')).map((line) => line.slice(5).trimStart()).join('\n');
          if (!data) continue;
          if (data === '[DONE]') { finished = true; break; }
          const payload = JSON.parse(data);
          if (payload.error) throw streamError();
          model = payload.model || model;
          const choice = payload.choices?.[0];
          if (choice?.finish_reason && choice.finish_reason !== 'stop') throw streamError();
          stopped ||= choice?.finish_reason === 'stop';
          const delta = choice?.delta?.content;
          if (typeof delta === 'string' && delta) {
            explanation += delta;
            if (explanation.length > 1024 * 1024) throw streamError();
            await onDelta?.(delta);
          }
        }
        if (done) {
          if (!finished && !stopped) throw streamError();
          break;
        }
      }
      if (!explanation.trim()) throw streamError();
      return { explanation: explanation.trim(), model, usage: {} };
    } catch (_) {
      if (signal?.aborted) throw new AppError('Explanation cancelled', 499, 'REQUEST_CANCELLED');
      throw streamError();
    } finally {
      clearTimeout(timeout);
      signal?.removeEventListener('abort', abort);
      await reader?.cancel().catch(() => {});
      controller.abort();
    }
  });
}

module.exports = { streamAiExplanation };
