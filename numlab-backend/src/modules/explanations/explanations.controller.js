'use strict';

const { once } = require('node:events');
const { finished } = require('node:stream/promises');
const { sendSuccess } = require('../../common/utils');
const { abortOnDisconnect } = require('../../common/utils/cancellation');
const { explainSolverResult } = require('./explanation.service');
const { validateExplainRequest } = require('./explanations.validator');
const logger = require('../../config/logger');
const DELIVERY_TIMEOUT_MS = 5000;

function explainParams(req) {
  return {
    ...validateExplainRequest(req.body),
    clientIp: req.ip || 'anonymous',
    userId: req.user?.id || null,
  };
}

async function explain(req, res) {
  const params = explainParams(req);
  const { signal, dispose } = abortOnDisconnect(res);
  res.set('Cache-Control', 'private, no-store');
  try {
    const result = await explainSolverResult(params, { signal, trackWork: req.app.locals.trackWork });
    if (!signal.aborted) sendSuccess(res, result, req.id);
  } catch (error) {
    if (!signal.aborted) throw error;
  } finally {
    dispose();
  }
}

async function stream(req, res) {
  const params = explainParams(req);
  const { signal, abort, dispose } = abortOnDisconnect(res);
  const write = async (event, data, upstream = signal) => {
    const delivery = AbortSignal.any([signal, upstream, AbortSignal.timeout(DELIVERY_TIMEOUT_MS)]);
    delivery.throwIfAborted();
    if (!res.write(`event: ${event}\ndata: ${JSON.stringify(data)}\n\n`)) {
      try {
        await once(res, 'drain', { signal: delivery });
      } catch (error) {
        if (!upstream.aborted) {
          abort();
          res.destroy();
        }
        throw error;
      }
    }
  };

  let heartbeat;
  const startStream = async (upstream) => {
    if (res.headersSent) return;
    res.status(200).set({
      'Content-Type': 'text/event-stream; charset=utf-8',
      'Cache-Control': 'private, no-store, no-transform',
      'X-Accel-Buffering': 'no',
    });
    await write('ready', {}, upstream);
    heartbeat = setInterval(() => {
      if (!res.writableNeedDrain && !res.destroyed) res.write(': keep-alive\n\n');
    }, 15_000);
    heartbeat.unref();
  };
  const end = async () => {
    clearInterval(heartbeat);
    res.end();
    await finished(res, {
      cleanup: true,
      signal: AbortSignal.any([signal, AbortSignal.timeout(DELIVERY_TIMEOUT_MS)]),
    });
  };

  try {
    const result = await explainSolverResult(params, {
      signal,
      trackWork: req.app.locals.trackWork,
      onAccepted: startStream,
      onDelta: async (text, upstream) => {
        await startStream(upstream);
        await write('delta', { text }, upstream);
      },
    });
    await write('complete', { explanation: result.explanation, focus: result.focus, source: result.source });
    await end();
  } catch (error) {
    if (signal.aborted) return;
    if (!res.headersSent) throw error;
    if (res.writableEnded || res.writableNeedDrain) {
      res.destroy();
      return;
    }
    const rateLimited = error.statusCode === 429;
    if (!rateLimited) logger.warn({ code: error.code, requestId: req.id }, 'Streaming explanation failed');
    try {
      await write('error', {
        code: rateLimited ? 'RATE_LIMIT_EXCEEDED' : 'AI_SERVICE_ERROR',
        message: rateLimited ? 'AI explanation limit reached. Please wait before retrying.' : 'The explanation could not be completed. Please retry.',
        ...(rateLimited ? { retryAfterSeconds: error.details?.retryAfterSeconds } : {}),
      });
      await end();
    } catch {
      res.destroy();
    }
  } finally {
    clearInterval(heartbeat);
    dispose();
  }
}

module.exports = { explain, stream };
