'use strict';

const round = require('../../../common/utils/round');

function latexNumber(value) {
  return String(value).replace(/e([+-]?\d+)/i, (_match, exponent) => `\\times 10^{${Number(exponent)}}`);
}

function cloneMatrix(matrix) {
  return matrix.map((row) => row.slice());
}

function cloneVector(vector) {
  return vector.slice();
}

function roundVector(vector) {
  return vector.map((value) => round(value));
}

function roundMatrix(matrix) {
  return matrix.map((row) => roundVector(row));
}

function maxAbsDifference(a, b) {
  return Math.max(...a.map((value, index) => Math.abs(value - b[index])));
}

function residualVector(matrix, constants, solution) {
  return matrix.map((row, rowIndex) => {
    const computed = row.reduce((sum, coefficient, colIndex) => (
      sum + coefficient * solution[colIndex]
    ), 0);

    return round(computed - constants[rowIndex]);
  });
}

function verifySolution(matrix, constants, solution) {
  const computed = matrix.map((row) => row.reduce((sum, value, index) => sum + value * solution[index], 0));
  const residuals = computed.map((value, index) => value - constants[index]);
  const residualNorm = Math.max(...residuals.map(Math.abs));
  const scaledResidualNorm = residualNorm / Math.max(1, ...constants.map(Math.abs));
  return { computed, expected: constants.slice(), residuals, residualNorm, scaledResidualNorm };
}

function isDiagonallyDominant(matrix) {
  return matrix.every((row, rowIndex) => {
    const diagonal = Math.abs(row[rowIndex]);
    const offDiagonalSum = row.reduce((sum, value, colIndex) => (
      colIndex === rowIndex ? sum : sum + Math.abs(value)
    ), 0);

    return diagonal >= offDiagonalSum;
  });
}

function hasZeroDiagonal(matrix) {
  return matrix.some((row, rowIndex) => Math.abs(row[rowIndex]) <= Number.EPSILON * Math.max(...row.map(Math.abs)));
}

function buildExplanation(method, status, iterationsUsed, reason, steps) {
  const countLabel = method === 'Gauss Elimination' ? 'Calculation steps' : 'Iterations used';
  return {
    summary: status === 'converged'
      ? `${method} solved the linear system because ${reason.toLowerCase()}.`
      : `${method} stopped with status "${status}" because ${reason.toLowerCase()}.`,
    steps: [
      ...steps,
      `Stop when the solution is found, the tolerance is reached, the matrix is singular, or the iteration limit is reached. ${countLabel}: ${iterationsUsed}.`,
    ],
  };
}

function buildResult({ method, status, input, iterations, finalAnswer, explanation, warnings, start }) {
  return {
    method,
    status,
    input,
    iterations,
    finalAnswer,
    explanation,
    graphData: [],
    warnings,
    executionTimeMs: Date.now() - start,
  };
}

module.exports = {
  buildExplanation,
  buildResult,
  cloneMatrix,
  latexNumber,
  cloneVector,
  hasZeroDiagonal,
  isDiagonallyDominant,
  maxAbsDifference,
  residualVector,
  verifySolution,
  round,
  roundMatrix,
  roundVector,
};
