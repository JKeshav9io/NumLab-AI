'use strict';

const { evaluateAt } = require('../../../common/utils/mathParser');
const round = require('../../../common/utils/round');

const DEFAULT_GRAPH_POINT_COUNT = 80;

function buildFunctionGraphData(compiled, minX, maxX, pointCount = DEFAULT_GRAPH_POINT_COUNT) {
  const points = [];
  const start = minX === maxX ? minX - 1 : minX;
  const end = minX === maxX ? maxX + 1 : maxX;

  for (let i = 0; i <= pointCount; i++) {
    const fraction = i / pointCount;
    const x = i === pointCount ? end : start * (1 - fraction) + end * fraction;
    try {
      points.push({ x: round(x), y: round(evaluateAt(compiled, { x })) });
    } catch (error) {
      // Plotting outside the domain must not invalidate a valid calculation.
      if (error.code !== 'EVAL_FAILED') throw error;
      points.push({ x: round(x), y: null });
    }
  }

  return points;
}

function buildExplanation(methodName, status, iterationsUsed, reason, steps, options = {}) {
  const summary = options.summary || (status === 'converged'
    ? `${methodName} converged because ${reason.toLowerCase()}.`
    : `${methodName} stopped with status "${status}" because ${reason.toLowerCase()}.`);

  const stopMessage = options.stopMessage ||
    `Stop when the tolerance is reached, an exact root is found, the method fails, or the iteration limit is reached. Iterations used: ${iterationsUsed}.`;

  return {
    summary,
    steps: [
      ...steps,
      stopMessage,
    ],
  };
}

function buildResult({ method, status, input, iterations, finalAnswer, explanation, graphData, warnings, start }) {
  return {
    method,
    status,
    input,
    iterations,
    finalAnswer: { ...finalAnswer, residual: Math.abs(finalAnswer.functionValue) },
    explanation,
    graphData,
    warnings,
    executionTimeMs: Date.now() - start,
  };
}

module.exports = {
  buildExplanation,
  buildFunctionGraphData,
  buildResult,
  round,
};
