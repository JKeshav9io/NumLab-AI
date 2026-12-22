'use strict';

const { AppError, errorCodes } = require('../../common/errors');

const MAX_ODE_STEPS = 10_000;
const MAX_SUBINTERVALS = 10_000;
const MAX_MATRIX_ORDER = 32;
const MAX_ROOT_ITERATIONS = 1000;
const MAX_TRACE_ROWS = 200;
const MAX_LINEAR_TRACE_TERMS = 16_384;
// One sweep and its verification each visit at most order squared entries.
const MAX_ITERATIVE_LINEAR_WORK = 2_048_000;
const MAX_LINEAR_ITERATIONS = 10_000;

function linearIterationLimit(order) {
  return Math.min(MAX_LINEAR_ITERATIONS, Math.floor(MAX_ITERATIVE_LINEAR_WORK / (2 * order * order)));
}

function validateLinearWork(order, iterations) {
  const limit = linearIterationLimit(order);
  if (!Number.isSafeInteger(iterations) || iterations < 1 || iterations > limit) {
    throw new AppError(
      `This matrix size allows at most ${limit} iterations within the calculation budget`,
      400,
      errorCodes.SOLVER_PRECONDITION_FAILED,
      { maxIterations: limit }
    );
  }
}

function validateRootWork(iterations) {
  if (!Number.isSafeInteger(iterations) || iterations < 1 || iterations > MAX_ROOT_ITERATIONS) {
    throw new AppError(
      `maxIterations must be an integer from 1 to ${MAX_ROOT_ITERATIONS}`,
      400,
      errorCodes.SOLVER_PRECONDITION_FAILED
    );
  }
}

function requireProgress(value, next, message) {
  if (!Number.isFinite(next) || next <= value) {
    throw new AppError(message, 400, errorCodes.SOLVER_PRECONDITION_FAILED);
  }
  return next;
}

// Keep the opening steps, periodic checkpoints and the terminal step.
function shouldRecord(step, total, limit = MAX_TRACE_ROWS) {
  if (total <= limit || step <= 4 || step === total) return true;
  const stride = Math.ceil((total - 5) / (limit - 5));
  return (step - 4) % stride === 0;
}

function describeTrace(warnings, recorded, total) {
  if (recorded < total) {
    warnings.push(`Showing ${recorded} of ${total} calculation steps, including the final step.`);
  }
}

module.exports = {
  MAX_ODE_STEPS,
  MAX_SUBINTERVALS,
  MAX_MATRIX_ORDER,
  MAX_ROOT_ITERATIONS,
  MAX_TRACE_ROWS,
  MAX_LINEAR_TRACE_TERMS,
  MAX_LINEAR_ITERATIONS,
  validateLinearWork,
  validateRootWork,
  requireProgress,
  shouldRecord,
  describeTrace,
};
