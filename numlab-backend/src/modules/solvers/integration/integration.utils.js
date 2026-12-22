'use strict';

const { compileExpression, evaluateAt, GRAPH_SEGMENTS, sampleFunctionGraph } = require('../../../common/utils/mathParser');
const { AppError, errorCodes } = require('../../../common/errors');
const round = require('../../../common/utils/round');
const { MAX_SUBINTERVALS, requireProgress, shouldRecord } = require('../solverWork');

function compileIntegrand({ equation, subintervals, points, includeGraphData }) {
  const evaluations = (subintervals === undefined ? points : subintervals + 1)
    + (includeGraphData ? GRAPH_SEGMENTS + 1 : 0);
  const compiled = compileExpression(equation, { evaluations });
  const scope = new Map();

  return {
    compiled,
    evaluate(x) {
      scope.set('x', x);
      return evaluateAt(compiled, scope);
    },
  };
}

function buildInput(params) {
  return {
    equation: params.equation,
    lowerBound: round(params.lowerBound),
    upperBound: round(params.upperBound),
    subintervals: params.subintervals === undefined ? null : params.subintervals,
    points: params.points === undefined ? null : params.points,
    exactValue: params.exactValue === undefined ? null : round(params.exactValue),
  };
}

function buildFinalAnswer(integral, exactValue, reason) {
  const hasExactValue = exactValue !== undefined;
  const absoluteError = hasExactValue ? Math.abs(exactValue - integral) : null;
  const relativeErrorPercent = hasExactValue && exactValue !== 0
    ? (absoluteError / Math.abs(exactValue)) * 100
    : null;

  return {
    integral: round(integral),
    exactValue: hasExactValue ? round(exactValue) : null,
    absoluteError: hasExactValue ? round(absoluteError) : null,
    relativeErrorPercent: relativeErrorPercent === null ? null : round(relativeErrorPercent),
    errorAvailable: hasExactValue,
    converged: true,
    reason,
  };
}

function resolveGrid(lowerBound, upperBound, subintervals, multiple = 1) {
  if (!Number.isSafeInteger(subintervals) || subintervals < multiple
    || subintervals > MAX_SUBINTERVALS || subintervals % multiple !== 0) {
    throw new AppError(
      'Subinterval count must satisfy the rule and stay within the calculation limit',
      400,
      errorCodes.SOLVER_PRECONDITION_FAILED
    );
  }
  const h = round((upperBound - lowerBound) / subintervals);
  const message = 'Integration spacing is too small to advance at the requested scale';
  requireProgress(lowerBound, lowerBound + h, message);
  requireProgress(upperBound - h, upperBound, message);
  return h;
}

function buildExplanation(method, steps) {
  return {
    summary: `${method} approximated the definite integral over the requested interval.`,
    steps,
  };
}

function buildResult({ method, input, iterations, finalAnswer, explanation, graphData, warnings, start }) {
  return {
    method,
    status: 'converged',
    input,
    iterations,
    finalAnswer,
    explanation,
    graphData,
    warnings,
    executionTimeMs: Date.now() - start,
  };
}

function buildNewtonCotesRows(evaluate, lowerBound, upperBound, h, subintervals, getCoefficient) {
  const iterations = [];
  let weightedSum = 0;
  let previousX = lowerBound;

  for (let index = 0; index <= subintervals; index++) {
    const x = index === subintervals ? upperBound : lowerBound + h * index;
    if (index > 0) requireProgress(previousX, x, 'Integration grid points coincide at this scale');
    previousX = x;
    const fX = evaluate(x);
    const coefficient = getCoefficient(index, subintervals);
    const weightedValue = coefficient * fX;

    weightedSum = round(weightedSum + weightedValue);
    if (!shouldRecord(index + 1, subintervals + 1)) continue;
    iterations.push({
      index,
      x: round(x),
      fX: round(fX),
      coefficient,
      weightedValue: round(weightedValue),
      formulaTemplate: 'weightedValue = coefficient * f(x)',
      substitution: `${coefficient} * f(${round(x)}) = ${coefficient} * ${round(fX)} = ${round(weightedValue)}`,
    });
  }

  return { iterations, weightedSum };
}

module.exports = {
  buildExplanation,
  buildFinalAnswer,
  buildGraphData: sampleFunctionGraph,
  buildInput,
  buildNewtonCotesRows,
  buildResult,
  compileIntegrand,
  resolveGrid,
  round,
};
