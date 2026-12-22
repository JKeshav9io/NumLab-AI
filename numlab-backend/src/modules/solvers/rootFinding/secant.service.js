'use strict';

const { describeTrace, shouldRecord, validateRootWork } = require('../solverWork');

const { compileExpression, evaluateAt } = require('../../../common/utils/mathParser');
const {
  buildExplanation,
  buildFunctionGraphData,
  buildResult,
  round,
} = require('./rootFinding.utils');

function solveSecant(params) {
  const start = Date.now();
  const {
    equation,
    firstGuess,
    secondGuess,
    tolerance,
    maxIterations,
    includeExplanation,
    includeGraphData,
  } = params;

  validateRootWork(maxIterations);
  const input = {
    equation,
    firstGuess,
    secondGuess,
    tolerance,
    maxIterations,
  };
  const f = compileExpression(equation);
  const iterations = [];
  const warnings = [];
  let x0 = firstGuess;
  let x1 = secondGuess;
  let fX0 = evaluateAt(f, { x: x0 });
  let fX1 = evaluateAt(f, { x: x1 });
  const residualScale = Math.max(Math.abs(fX0), Math.abs(fX1));

  let iterationsUsed = 0;
  let lastRow;
  let stopReason;
  for (let iteration = 1; iteration <= maxIterations; iteration++) {
    const scale = Math.max(Math.abs(fX0), Math.abs(fX1));
    const scaledF1 = scale === 0 ? 0 : fX1 / scale;
    const denominator = scale === 0 ? 0 : scaledF1 - fX0 / scale;

    if (fX0 === 0 || fX1 === 0) {
      return buildMethodResult({ status: 'converged', input, iterations,
        finalAnswer: { root: round(fX1 === 0 ? x1 : x0), functionValue: 0, iterationsUsed, converged: true, reason: 'Exact root found' },
        includeExplanation, includeGraphData, f, graphMin: Math.min(firstGuess, secondGuess) - 2, graphMax: Math.max(firstGuess, secondGuess) + 2, warnings, start });
    }

    if (Math.abs(denominator) <= Number.EPSILON) {
      if (lastRow && iterations.at(-1) !== lastRow) iterations.push(lastRow);
      warnings.push('Secant denominator is near zero; method cannot continue safely');
      return buildMethodResult({
        status: 'failed',
        input,
        iterations,
        finalAnswer: {
          root: round(x1),
          functionValue: round(fX1),
          iterationsUsed: iteration - 1,
          converged: false,
          reason: 'Secant denominator near zero',
        },
        includeExplanation,
        includeGraphData,
        f,
        graphMin: Math.min(firstGuess, secondGuess) - 2,
        graphMax: Math.max(firstGuess, secondGuess) + 2,
        warnings,
        start,
      });
    }

    const xNext = x1 - (scaledF1 / denominator) * (x1 - x0);
    if (!Number.isFinite(xNext)) {
      if (lastRow && iterations.at(-1) !== lastRow) iterations.push(lastRow);
      warnings.push('Secant produced a non-finite iterate');
      return buildMethodResult({ status: 'diverged', input, iterations,
        finalAnswer: { root: round(x1), functionValue: round(fX1), iterationsUsed, converged: false, reason: 'Non-finite iterate' },
        includeExplanation, includeGraphData: false, f, warnings, start });
    }
    const stalled = xNext === x1;
    const error = Math.abs(xNext - x1);
    const nextFunctionValue = evaluateAt(f, { x: xNext });
    iterationsUsed = iteration;
    const toleranceReached = error <= tolerance && Math.abs(nextFunctionValue) / residualScale <= tolerance;
    const exactRoot = nextFunctionValue === 0;
    const decision = exactRoot
      ? 'Exact root found, stop'
      : toleranceReached
        ? `Error ${round(error)} <= tolerance ${tolerance}, stop`
        : stalled
          ? 'The next iterate rounds to the current value, stop'
          : 'Step or residual tolerance not reached, continue';

    lastRow = {
      iteration,
      x0: round(x0),
      x1: round(x1),
      fX0: round(fX0),
      fX1: round(fX1),
      xNext: round(xNext),
      residual: Math.abs(nextFunctionValue),
      formulaTemplate: 'x_next = x1 - f(x1) * (x1 - x0) / (f(x1) - f(x0))',
      substitution: `x_next = ${round(x1)} - ${round(fX1)} * (${round(x1)} - ${round(x0)}) / (${round(fX1)} - ${round(fX0)}) = ${round(xNext)}`,
      error: round(error),
      tolerance,
      decision,
    };
    if (exactRoot || toleranceReached || stalled || shouldRecord(iteration, maxIterations)) iterations.push(lastRow);

    if (exactRoot || toleranceReached) {
      const finalFunctionValue = nextFunctionValue;
      const reason = exactRoot ? 'Exact root found' : 'Tolerance reached';
      return buildMethodResult({
        status: 'converged',
        input,
        iterations,
        finalAnswer: {
          root: round(xNext),
          functionValue: round(finalFunctionValue),
          iterationsUsed: iteration,
          converged: true,
          reason,
        },
        includeExplanation,
        includeGraphData,
        f,
        graphMin: Math.min(firstGuess, secondGuess, xNext) - 2,
        graphMax: Math.max(firstGuess, secondGuess, xNext) + 2,
        warnings,
        start,
      });
    }

    if (stalled) {
      stopReason = 'The next iterate rounds to the current value';
      break;
    }

    x0 = x1;
    x1 = xNext;
    fX0 = fX1;
    fX1 = nextFunctionValue;
  }

  warnings.push(stopReason ?? `Reached max iterations (${maxIterations}) before meeting tolerance`);
  return buildMethodResult({
    status: stopReason ? 'failed' : 'max_iterations_reached',
    input,
    iterations,
    finalAnswer: {
      root: round(x1),
      functionValue: round(fX1),
      iterationsUsed,
      converged: false,
      reason: stopReason ?? 'Maximum iterations reached',
    },
    includeExplanation,
    includeGraphData,
    f,
    graphMin: Math.min(firstGuess, secondGuess, x1) - 2,
    graphMax: Math.max(firstGuess, secondGuess, x1) + 2,
    warnings,
    start,
  });
}

function buildMethodResult({
  status,
  input,
  iterations,
  finalAnswer,
  includeExplanation,
  includeGraphData,
  f,
  graphMin,
  graphMax,
  warnings,
  start,
}) {
  describeTrace(warnings, iterations.length, finalAnswer.iterationsUsed);
  return buildResult({
    method: 'Secant Method',
    status,
    input,
    iterations,
    finalAnswer,
    explanation: includeExplanation
      ? buildExplanation('Secant Method', status, finalAnswer.iterationsUsed, finalAnswer.reason, [
        'Start with two initial approximations.',
        'Approximate the tangent slope using the secant line through the two latest points.',
        'Use the change between successive approximations as the error.',
      ])
      : null,
    graphData: includeGraphData ? buildFunctionGraphData(f, graphMin, graphMax) : [],
    warnings,
    start,
  });
}

module.exports = {
  solveSecant,
  secant: solveSecant,
};
