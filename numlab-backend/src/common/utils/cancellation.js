'use strict';

const { addAbortListener } = require('node:events');
const { AppError } = require('../errors');

function requestCancelled() {
  return new AppError('Request cancelled', 499, 'REQUEST_CANCELLED');
}

function abortOnDisconnect(res) {
  const controller = new AbortController();
  const abort = () => controller.abort(requestCancelled());
  const disconnect = () => {
    if (!res.writableFinished) abort();
  };
  res.once('close', disconnect);
  if (res.destroyed) disconnect();
  return { signal: controller.signal, abort, dispose: () => res.off('close', disconnect) };
}

// Used for shared work and stream reads. The source must also receive its
// abort signal when it supports cancellation.
async function untilAborted(promise, signal) {
  let subscription;
  try {
    const aborted = new Promise((_, reject) => {
      if (signal.aborted) reject(signal.reason);
      else subscription = addAbortListener(signal, () => reject(signal.reason));
    });
    return await Promise.race([promise, aborted]);
  } finally {
    subscription?.[Symbol.dispose]();
  }
}

module.exports = { abortOnDisconnect, requestCancelled, untilAborted };
