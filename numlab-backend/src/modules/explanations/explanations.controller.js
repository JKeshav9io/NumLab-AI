'use strict';

const { sendSuccess } = require('../../common/utils');
const { explainSolverResult } = require('./explanation.service');
const { validateExplainRequest } = require('./explanations.validator');
const { once } = require('node:events');

async function explain(req, res) {
  const params = validateExplainRequest(req.body);
  const result = await explainSolverResult({
    ...params,
    clientIp: req.ip || req.connection?.remoteAddress || 'anonymous',
    userId: req.user?.id || null,
  });

  return sendSuccess(res, result, req.id);
}

module.exports = {
  explain,
  stream,
};

async function stream(req, res) {
  // Validation errors retain the standard HTTP error envelope.
  const params = validateExplainRequest(req.body);
  const controller = new AbortController();
  const disconnect = () => controller.abort();
  res.on('close', disconnect);
  res.status(200).set({
    'Content-Type': 'text/event-stream; charset=utf-8',
    'Cache-Control': `${res.getHeader('Cache-Control') || 'no-cache'}, no-transform`,
    'X-Accel-Buffering': 'no',
  });
  res.flushHeaders();
  const write = async (event, data) => {
    if (controller.signal.aborted) throw new Error('Client disconnected');
    if (!res.write(`event: ${event}\ndata: ${JSON.stringify(data)}\n\n`)) {
      await once(res, 'drain', { signal: controller.signal });
    }
  };
  const heartbeat = setInterval(() => {
    if (!res.writableNeedDrain && !res.destroyed) res.write(': keep-alive\n\n');
  }, 15000);
  try {
    await write('ready', {});
    const result = await explainSolverResult({
      ...params,
      clientIp: req.ip || 'anonymous',
      userId: req.user?.id || null,
    }, { signal: controller.signal, onDelta: (text) => write('delta', { text }) });
    await write('complete', { explanation: result.explanation, focus: result.focus, source: result.source });
  } catch (error) {
    if (!controller.signal.aborted) {
      const rateLimited = error.statusCode === 429;
      await write('error', {
        code: rateLimited ? 'RATE_LIMIT_EXCEEDED' : 'AI_SERVICE_ERROR',
        message: rateLimited ? 'AI explanation limit reached. Please wait before retrying.' : 'The explanation could not be completed. Please retry.',
      }).catch(() => {});
    }
  } finally {
    clearInterval(heartbeat);
    res.off('close', disconnect);
    res.end();
  }
}
