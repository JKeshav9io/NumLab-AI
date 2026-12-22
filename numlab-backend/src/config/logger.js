'use strict';

const pino = require('pino');
const errorCodes = require('../common/errors/errorCodes');

const isTest = process.env.NODE_ENV === 'test';
const isProduction = process.env.NODE_ENV === 'production';

// All call sites provide a static event message and explicitly selected metadata.
// Requests, provider payloads, exception text, stack traces and nested data stay out.
const textFields = [
  'requestId', 'userId', 'runId', 'solverRunId', 'id', 'method', 'route',
  'operation', 'status', 'circuit', 'fromState', 'toState', 'promptHash',
];
const numberFields = [
  'statusCode', 'durationMs', 'elapsedMs', 'executionTimeMs', 'iterationCount',
  'warningCount', 'sizeBytes', 'consecutiveFailures', 'attempt', 'maxRetries',
  'backoffMs', 'promptTokens', 'completionTokens', 'totalTokens', 'estimatedCostUsd',
  'refreshTokensDeleted', 'aiExplanationsDeleted',
];
const publicCodes = new Set(Object.values(errorCodes));
const diagnosticNames = new Set([
  'AppError', 'Error', 'TypeError', 'SyntaxError', 'RangeError', 'AbortError',
  'PrismaClientInitializationError', 'PrismaClientKnownRequestError',
  'PrismaClientUnknownRequestError', 'PrismaClientValidationError',
  'PrismaClientRustPanicError', 'DatabaseError', 'DriverAdapterError',
]);

function errorDiagnostic(error) {
  const name = diagnosticNames.has(error?.name) ? error.name : 'Error';
  const code = error?.code;
  // Accept application codes, Prisma codes, SQLSTATE and known network codes.
  const safeCode = typeof code === 'string' && (publicCodes.has(code) ||
    /^(?:P\d{4}|[0-9A-Z]{5}|ECONNREFUSED|ECONNRESET|ETIMEDOUT|ENOTFOUND|EADDRINUSE|EPIPE)$/.test(code));
  return safeCode ? { name, code } : { name };
}

function logMethod(args, method) {
  const [data, message] = args;
  if (typeof data === 'string') return method.call(this, data);
  const fields = {};
  for (const key of textFields) {
    if (typeof data?.[key] === 'string') fields[key] = data[key];
  }
  for (const key of numberFields) {
    if (Number.isFinite(data?.[key])) fields[key] = data[key];
  }
  if (data instanceof Error) fields.err = errorDiagnostic(data);
  else if (data?.err) fields.err = errorDiagnostic(data.err);
  return method.call(this, fields, message);
}

module.exports = pino({
  level: isTest ? 'silent' : isProduction ? 'info' : 'debug',
  hooks: { logMethod },
  transport: !isTest && !isProduction
    ? {
      target: 'pino-pretty',
      options: {
        colorize: true,
        translateTime: 'SYS:standard',
      },
    }
    : undefined,
});
