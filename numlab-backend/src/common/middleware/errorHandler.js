'use strict';

const { STATUS_CODES } = require('node:http');
const logger = require('../../config/logger');
const { AppError, errorCodes } = require('../errors');

const serverMessages = new Map([
  [errorCodes.DATABASE_ERROR, 'A database operation failed. Please retry.'],
  [errorCodes.AI_SERVICE_ERROR, 'The explanation could not be completed. Please retry.'],
  [errorCodes.REPORT_GENERATION_ERROR, 'Failed to generate PDF report'],
]);
const internalMessage = 'An unexpected error occurred';

function sendError(res, status, code, message, details) {
  return res.status(status).json({
    success: false,
    error: { code, message, ...(details ? { details } : {}) },
  });
}

module.exports = function errorHandler(err, req, res, _next) {
  if (res.destroyed) return;
  if (res.headersSent) {
    logger.error({ err, requestId: req.id }, 'Request failed after response started');
    return res.destroy();
  }

  if (err instanceof SyntaxError && err.status === 400 && 'body' in err) {
    return sendError(res, 400, errorCodes.INVALID_JSON, 'Request body contains invalid JSON');
  }

  if (err.status === 413 || err.statusCode === 413 || err.type === 'entity.too.large') {
    return sendError(res, 413, errorCodes.PAYLOAD_TOO_LARGE,
      'Request payload exceeds the maximum allowed limit of 1MB');
  }

  if (err instanceof URIError && err.status === 400) {
    return sendError(res, 400, 'BAD_REQUEST', 'Request URL is malformed');
  }

  // Operational 4xx messages describe client-correctable input and domain errors.
  if (err instanceof AppError && err.statusCode >= 400 && err.statusCode < 500) {
    const retryAfter = err.details?.retryAfterSeconds;
    if (err.statusCode === 429 && Number.isSafeInteger(retryAfter) && retryAfter > 0) {
      res.set('Retry-After', String(retryAfter)).set('Cache-Control', 'private, no-store');
    }
    return sendError(res, err.statusCode, err.code, err.message, err.details);
  }
  if (err.status === 415 && ['encoding.unsupported', 'charset.unsupported'].includes(err.type)) {
    return sendError(res, 415, 'UNSUPPORTED_MEDIA_TYPE', 'Request encoding is unsupported');
  }
  // Express and its parsers can attach a client status to errors that also
  // contain the raw request or library diagnostics.
  const clientStatus = err.statusCode ?? err.status;
  if (Number.isInteger(clientStatus) && clientStatus >= 400 && clientStatus < 500) {
    return sendError(res, clientStatus, 'REQUEST_ERROR', STATUS_CODES[clientStatus] || 'Request failed');
  }

  const status = err instanceof AppError && err.statusCode >= 500 && err.statusCode <= 599
    ? err.statusCode : 500;
  const code = err instanceof AppError && serverMessages.has(err.code)
    ? err.code : errorCodes.INTERNAL_ERROR;
  logger.error({ err, requestId: req.id, statusCode: status }, 'Request failed');
  const timeoutMs = code === errorCodes.AI_SERVICE_ERROR ? err.details?.timeoutMs : undefined;
  return sendError(res, status, code, serverMessages.get(code) || internalMessage,
    Number.isSafeInteger(timeoutMs) && timeoutMs > 0 ? { timeoutMs } : undefined);
};
