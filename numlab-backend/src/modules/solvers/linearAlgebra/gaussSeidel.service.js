'use strict';

const { AppError, errorCodes } = require('../../../common/errors');
const { describeTrace, MAX_LINEAR_TRACE_TERMS, MAX_TRACE_ROWS, shouldRecord, validateLinearWork } = require('../solverWork');
const {
  buildExplanation,
  buildResult,
  hasZeroDiagonal,
  isDiagonallyDominant,
  maxAbsDifference,
  residualNorm,
  iterationFormulas,
  verifySolution,
  round,
  roundMatrix,
  roundVector,
} = require('./linearAlgebra.utils');

function solveGaussSeidel(params) {
  const start = Date.now();
  const {
    matrix,
    constants,
    initialGuess,
    tolerance,
    maxIterations,
    includeExplanation,
  } = params;
  const n = matrix.length;
  validateLinearWork(n, maxIterations);
  const input = {
    matrix: roundMatrix(matrix),
    constants: roundVector(constants),
    initialGuess: roundVector(initialGuess || Array(n).fill(0)),
    tolerance,
    maxIterations,
  };
  const warnings = [];
  const iterations = [];
  const traceLimit = Math.min(MAX_TRACE_ROWS, Math.floor(MAX_LINEAR_TRACE_TERMS / (n * n)));

  if (hasZeroDiagonal(matrix)) {
    throw new AppError(
      'Gauss-Seidel requires non-zero diagonal entries',
      400,
      errorCodes.SOLVER_PRECONDITION_FAILED
    );
  }

  if (!isDiagonallyDominant(matrix)) {
    warnings.push('Matrix is not diagonally dominant; convergence is not guaranteed');
  }

  const DIVERGENCE_THRESHOLD = 1e15 * Math.max(1, ...constants.map((value, row) => Math.abs(value / matrix[row][row])), ...(initialGuess || []).map(Math.abs));

  let current = initialGuess ? initialGuess.slice() : Array(n).fill(0);

  const residualScale = Math.max(1, ...constants.map(Math.abs));
  for (let iteration = 1; iteration <= maxIterations; iteration++) {
    const previous = current.slice();

    for (let row = 0; row < n; row++) {
      const coefficients = matrix[row];
      let sum = constants[row];

      for (let col = 0; col < n; col++) {
        if (col !== row) {
          sum -= coefficients[col] * current[col];
        }
      }

      current[row] = sum / coefficients[row];
    }

    const error = maxAbsDifference(current, previous);
    const record = shouldRecord(iteration, maxIterations, traceLimit);
    const norm = record || error <= tolerance ? residualNorm(matrix, constants, current) : null;
    const isDiverged = (norm !== null && !Number.isFinite(norm)) || current.some((val) => !Number.isFinite(val) || Math.abs(val) > DIVERGENCE_THRESHOLD)
      || !Number.isFinite(error)
      || error > DIVERGENCE_THRESHOLD;

    if (isDiverged) {
      warnings.push('Method diverged: iterates exceeded numerical bounds or became non-finite');
      iterations.push({
        iteration,
        previous: roundVector(previous),
        current: current.map((val) => (Number.isFinite(val) ? round(val) : null)),
        formulas: iterationFormulas(matrix, constants, previous, current),
        error: Number.isFinite(error) ? round(error) : null,
        tolerance,
        decision: 'Divergence detected: values exceeded threshold or became non-finite, stop',
      });

      return buildIterativeResult({
        method: 'Gauss-Seidel Method',
        status: 'diverged',
        input,
        iterations,
        solution: previous,
        matrix,
        constants,
        includeExplanation,
        warnings,
        reason: 'Computation diverged',
        start,
      });
    }

    const scaledResidualNorm = norm === null ? null : norm / residualScale;
    const toleranceReached = error <= tolerance && scaledResidualNorm <= tolerance;

    const stalled = error === 0 && !toleranceReached;
    if (toleranceReached || stalled || record) {
      iterations.push({
        iteration,
        previous: roundVector(previous),
        current: roundVector(current),
        formulas: iterationFormulas(matrix, constants, previous, current),
        error: round(error),
        residualNorm: norm,
        scaledResidualNorm,
        tolerance,
        decision: toleranceReached
          ? `Error ${round(error)} <= tolerance ${tolerance}, stop`
          : stalled
            ? 'Iterates stopped changing before the residual met tolerance, stop'
            : 'Step or residual tolerance not reached, continue',
      });
    }

    if (toleranceReached || stalled) {
      if (stalled) warnings.push('Iterates stopped changing before the residual met tolerance');
      return buildIterativeResult({
        method: 'Gauss-Seidel Method',
        status: stalled ? 'failed' : 'converged',
        input,
        iterations,
        solution: current,
        matrix,
        constants,
        includeExplanation,
        warnings,
        reason: stalled ? 'Iterates stagnated at machine precision' : 'Tolerance reached',
        start,
      });
    }
  }

  warnings.push(`Reached max iterations (${maxIterations}) before meeting tolerance`);

  return buildIterativeResult({
    method: 'Gauss-Seidel Method',
    status: 'max_iterations_reached',
    input,
    iterations,
    solution: current,
    matrix,
    constants,
    includeExplanation,
    warnings,
    reason: 'Maximum iterations reached',
    start,
  });
}

function buildIterativeResult({
  method,
  status,
  input,
  iterations,
  solution,
  matrix,
  constants,
  includeExplanation,
  warnings,
  reason,
  start,
}) {
  const iterationsUsed = iterations.at(-1).iteration;
  describeTrace(warnings, iterations.length, iterationsUsed);
  const verification = verifySolution(matrix, constants, solution);
  return buildResult({
    method,
    status,
    input,
    iterations,
    finalAnswer: {
      solution: roundVector(solution),
      residuals: verification.residuals,
      verification,
      variables: buildVariableMap(solution),
      iterationsUsed,
      converged: status === 'converged',
      reason,
    },
    explanation: includeExplanation
      ? buildExplanation(method, status, iterationsUsed, reason, [
        'Rearrange each equation to solve for its diagonal variable.',
        'Update each variable immediately and use that newest value in later equations.',
        'Use the largest absolute change between successive vectors as the error.',
      ])
      : null,
    warnings,
    start,
  });
}

function buildVariableMap(solution) {
  return solution.reduce((variables, value, index) => {
    variables[`x${index + 1}`] = round(value);
    return variables;
  }, {});
}

module.exports = {
  solveGaussSeidel,
  gaussSeidel: solveGaussSeidel,
};
