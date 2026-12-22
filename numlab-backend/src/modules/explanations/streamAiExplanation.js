'use strict';

const { aiCircuitBreaker } = require('./circuitBreaker');
const { requestCancelled } = require('../../common/utils/cancellation');
const {
  MAX_COMPLETION_BYTES, MAX_STREAM_BYTES, openProviderResponse, providerError,
  publicModel, readCompletion, readProviderText, withProviderDeadline, visibleText,
} = require('./providerTransport');

const MAX_FRAME_LENGTH = 32 * 1024;
const MAX_STREAM_FRAMES = 2048;

async function* readEvents(chunks) {
  let pending = '';
  let offset = 0;
  let data = [];
  let frameLength = 0;
  let frames = 0;
  for await (const chunk of chunks) {
    pending += chunk;
    let end;
    while ((end = pending.indexOf('\n', offset)) !== -1) {
      const line = pending.slice(0, end).replace(/\r$/, '');
      pending = pending.slice(end + 1);
      offset = 0;
      frameLength += end + 1;
      if (frameLength > MAX_FRAME_LENGTH) throw providerError();
      if (line === '') {
        if (data.length) {
          if (++frames > MAX_STREAM_FRAMES) throw providerError();
          yield data.join('\n');
          data = [];
        }
        frameLength = 0;
      } else if (line.startsWith('data:')) {
        data.push(line.slice(5).replace(/^ /, ''));
      }
    }
    if (frameLength + pending.length > MAX_FRAME_LENGTH) throw providerError();
    offset = pending.length;
  }
  if (data.length || pending.trim()) throw providerError();
}

async function notify(callback, ...args) {
  try {
    await callback?.(...args);
  } catch {
    throw requestCancelled();
  }
}

async function streamAiExplanation(messages, { onAccepted, onDelta, signal } = {}) {
  return aiCircuitBreaker.execute(() => withProviderDeadline(signal, async (upstream) => {
    const response = await openProviderResponse(messages, upstream, true);
    let explanation = '';
    let bytes = 0;
    let stopped = false;
    let model = publicModel();

    try {
      await notify(onAccepted, upstream);
      const chunks = readProviderText(response, upstream, MAX_STREAM_BYTES);
      for await (const data of readEvents(chunks)) {
        if (data === '[DONE]') {
          if (!stopped) throw providerError();
          break;
        }
        let payload;
        try {
          payload = JSON.parse(data);
        } catch {
          throw providerError();
        }
        if (!payload || payload.error) throw providerError();
        if (payload.model !== undefined) model = publicModel(payload.model);
        const choice = payload.choices?.[0];
        const delta = choice?.delta?.content;
        if (choice?.finish_reason != null && choice.finish_reason !== 'stop') throw providerError();
        if (delta != null) {
          if (stopped || typeof delta !== 'string') throw providerError();
          const text = visibleText(delta);
          bytes += Buffer.byteLength(text);
          if (bytes > MAX_COMPLETION_BYTES) throw providerError('AI provider response exceeded its size limit');
          explanation += text;
          if (text) await notify(onDelta, text, upstream);
        }
        stopped ||= choice?.finish_reason === 'stop';
      }
      if (!stopped) throw providerError();
      return { explanation: readCompletion(explanation), model, usage: {} };
    } finally {
      if (!response.body?.locked) response.body?.cancel().catch(() => {});
    }
  }));
}

module.exports = { streamAiExplanation };
