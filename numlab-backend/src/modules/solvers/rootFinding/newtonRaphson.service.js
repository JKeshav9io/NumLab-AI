'use strict';

const { describeTrace, shouldRecord, validateRootWork } = require('../solverWork');

const { compileExpression, evaluateAt, numericalDerivative } = require('../../../common/utils/mathParser');
const {
  buildExplanation,
  buildFunctionGraphData,
  buildResult,
  round,
} = require('./rootFinding.utils');

function solveNewtonRaphson(params) {
  const start = Date.now();
  const {
    equation,
    derivativeEquation,
    initialGuess,
    tolerance,
    maxIterations,
    includeExplanation,
    includeGraphData,
  } = params;

  validateRootWork(maxIterations);
  const input = {
    equation,
    derivativeEquation: derivativeEquation || null,
    initialGuess,
    tolerance,
    maxIterations,
  };
  const f = compileExpression(equation);
  const derivative = derivativeEquation ? compileExpression(derivativeEquation) : null;
  const iterations = [];
  const warnings = [];

  let x = initialGuess;
  let fX = evaluateAt(f, { x });
  const residualScale = Math.abs(fX);

  let iterationsUsed = 0;
  let lastRow;
  let stopReason;
  for (let iteration = 1; iteration <= maxIterations; iteration++) {
    if (fX === 0) {
      return buildMethodResult({ status: 'converged', input, iterations,
        finalAnswer: { root: round(x), functionValue: 0, iterationsUsed, converged: true, reason: 'Exact root found' },
        includeExplanation, includeGraphData, f, graphMin: Math.min(initialGuess, x) - 2, graphMax: Math.max(initialGuess, x) + 2, warnings, start });
    }
    if (!derivative && iteration === 1) {
      warnings.push('No derivativeEquation provided; numerical derivative was used');
    }
    const derivativeValue = derivative
      ? evaluateAt(derivative, { x })
      : numericalDerivative(f, x);

    if (!Number.isFinite(derivativeValue) || derivativeValue === 0) {
      if (lastRow && iterations.at(-1) !== lastRow) iterations.push(lastRow);
      warnings.push('Derivative is near zero; Newton-Raphson cannot continue safely');
      return buildMethodResult({
        status: 'failed',
        input,
        iterations,
        finalAnswer: {
          root: round(x),
          functionValue: round(fX),
          iterationsUsed: iteration - 1,
          converged: false,
          reason: 'Derivative near zero',
        },
        includeExplanation,
        includeGraphData,
        f,
        graphMin: x - 2,
        graphMax: x + 2,
        warnings,
        start,
      });
    }

    const xNext = x - fX / derivativeValue;
    if (!Number.isFinite(xNext)) {
      if (lastRow && iterations.at(-1) !== lastRow) iterations.push(lastRow);
      warnings.push('Newton-Raphson produced a non-finite iterate');
      return buildMethodResult({ status: 'diverged', input, iterations,
        finalAnswer: { root: round(x), functionValue: round(fX), iterationsUsed, converged: false, reason: 'Non-finite iterate' },
        includeExplanation, includeGraphData: false, f, warnings, start });
    }
    const stalled = xNext === x;
    const error = Math.abs(xNext - x);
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
      x: round(x),
      fX: round(fX),
      derivative: round(derivativeValue),
      xNext: round(xNext),
      tangentPoints: [{ x: round(x), y: round(fX) }, { x: round(xNext), y: 0 }],
      residual: Math.abs(nextFunctionValue),
      formulaTemplate: "x_next = x - f(x) / f'(x)",
      substitution: `x_next = ${round(x)} - (${round(fX)} / ${round(derivativeValue)}) = ${round(xNext)}`,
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
        graphMin: Math.min(initialGuess, xNext) - 2,
        graphMax: Math.max(initialGuess, xNext) + 2,
        warnings,
        start,
      });
    }

    if (stalled) {
      stopReason = 'The next iterate rounds to the current value';
      break;
    }

    x = xNext;
    fX = nextFunctionValue;
  }

  warnings.push(stopReason ?? `Reached max iterations (${maxIterations}) before meeting tolerance`);
  return buildMethodResult({
    status: stopReason ? 'failed' : 'max_iterations_reached',
    input,
    iterations,
    finalAnswer: {
      root: round(x),
      functionValue: round(fX),
      iterationsUsed,
      converged: false,
      reason: stopReason ?? 'Maximum iterations reached',
    },
    includeExplanation,
    includeGraphData,
    f,
    graphMin: Math.min(initialGuess, x) - 2,
    graphMax: Math.max(initialGuess, x) + 2,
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
    method: 'Newton-Raphson Method',
    status,
    input,
    iterations,
    finalAnswer,
    explanation: includeExplanation
      ? buildExplanation('Newton-Raphson Method', status, finalAnswer.iterationsUsed, finalAnswer.reason, [
        "Evaluate f(x) and f'(x) at the current guess.",
        "Apply x_next = x - f(x) / f'(x).",
        'Use the change between successive approximations as the error.',
      ])
      : null,
    graphData: includeGraphData ? buildFunctionGraphData(f, graphMin, graphMax) : [],
    warnings,
    start,
  });
}

module.exports = {
  solveNewtonRaphson,
  newtonRaphson: solveNewtonRaphson,
};
