'use strict';

const { sampleFunctionGraph } = require('../../../common/utils/mathParser');
const round = require('../../../common/utils/round');

function buildFunctionGraphData(compiled, minX, maxX) {
  const start = minX === maxX ? minX - 1 : minX;
  const end = minX === maxX ? maxX + 1 : maxX;
  return sampleFunctionGraph(compiled, start, end);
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
