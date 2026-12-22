'use strict';

const { AppError, errorCodes } = require('../../../common/errors');
const {
  buildExplanation,
  buildResult,
  cloneMatrix,
  latexNumber,
  cloneVector,
  verifySolution,
  round,
  roundMatrix,
  roundVector,
} = require('./linearAlgebra.utils');

function solveGaussElimination(params) {
  const start = Date.now();
  const {
    matrix,
    constants,
    includeExplanation,
  } = params;
  const input = {
    matrix: roundMatrix(matrix),
    constants: roundVector(constants),
  };
  const a = cloneMatrix(matrix);
  const b = cloneVector(constants);
  const n = a.length;
  const pivotThreshold = Number.EPSILON * n * Math.max(...matrix.flat().map(Math.abs));
  const iterations = [];
  const warnings = [];
  const fullSnapshots = n <= 8;
  if (!fullSnapshots) warnings.push('Matrix snapshots show row swaps and the end of each pivot stage.');

  for (let pivotIndex = 0; pivotIndex < n - 1; pivotIndex++) {
    const maxRow = findPivotRow(a, pivotIndex);

    if (Math.abs(a[maxRow][pivotIndex]) <= pivotThreshold) {
      throw new AppError(
        'Matrix is singular or nearly singular',
        400,
        errorCodes.SOLVER_PRECONDITION_FAILED,
        { pivotIndex }
      );
    }

    if (maxRow !== pivotIndex) {
      [a[pivotIndex], a[maxRow]] = [a[maxRow], a[pivotIndex]];
      [b[pivotIndex], b[maxRow]] = [b[maxRow], b[pivotIndex]];

      iterations.push({
        step: iterations.length + 1,
        phase: 'pivot',
        pivotRow: pivotIndex + 1,
        swappedWithRow: maxRow + 1,
        matrix: roundMatrix(a),
        constants: roundVector(b),
        description: `Swapped row ${pivotIndex + 1} with row ${maxRow + 1} for numerical stability`,
      });
    }

    for (let row = pivotIndex + 1; row < n; row++) {
      const factor = a[row][pivotIndex] / a[pivotIndex][pivotIndex];

      for (let col = pivotIndex; col < n; col++) {
        a[row][col] = round(a[row][col] - factor * a[pivotIndex][col]);
      }
      b[row] = round(b[row] - factor * b[pivotIndex]);

      iterations.push({
        step: iterations.length + 1,
        phase: 'elimination',
        pivotRow: pivotIndex + 1,
        targetRow: row + 1,
        factor: round(factor),
        formulaTemplate: 'R_target = R_target - factor * R_pivot',
        substitution: `R${row + 1} = R${row + 1} - (${round(factor)}) * R${pivotIndex + 1}`,
        rowOperation: `R_{${row + 1}} \\leftarrow R_{${row + 1}} - (${latexNumber(factor)}) R_{${pivotIndex + 1}}`,
        ...(fullSnapshots || row === n - 1 ? { matrix: roundMatrix(a), constants: roundVector(b) } : {}),
      });
    }
  }

  if (Math.abs(a[n - 1][n - 1]) <= pivotThreshold) {
    throw new AppError(
      'Matrix is singular or nearly singular',
      400,
      errorCodes.SOLVER_PRECONDITION_FAILED,
      { pivotIndex: n - 1 }
    );
  }

  const solution = backSubstitute(a, b, iterations);
  const verification = verifySolution(matrix, constants, solution);
  const accurate = Number.isFinite(verification.scaledResidualNorm) && verification.scaledResidualNorm <= 1e-10;
  if (!accurate) warnings.push('Solution verification failed: the residual is too large or non-finite');
  const reason = accurate ? 'Back substitution completed' : 'Solution verification failed';

  return buildResult({
    method: 'Gauss Elimination',
    status: accurate ? 'converged' : 'failed',
    input,
    iterations,
    finalAnswer: {
      solution: roundVector(solution),
      residuals: verification.residuals,
      variables: buildVariableMap(solution),
      verification,
      converged: accurate,
      reason,
    },
    explanation: includeExplanation
      ? buildExplanation('Gauss Elimination', accurate ? 'converged' : 'failed', iterations.length, reason, [
        'Use partial pivoting to choose a stable pivot row.',
        'Eliminate entries below each pivot to form an upper triangular system.',
        'Apply back substitution to compute each variable from bottom to top.',
      ])
      : null,
    warnings,
    start,
  });
}

function findPivotRow(matrix, pivotIndex) {
  let maxRow = pivotIndex;

  for (let row = pivotIndex + 1; row < matrix.length; row++) {
    if (Math.abs(matrix[row][pivotIndex]) > Math.abs(matrix[maxRow][pivotIndex])) {
      maxRow = row;
    }
  }

  return maxRow;
}

function backSubstitute(matrix, constants, iterations) {
  const n = matrix.length;
  const solution = Array(n).fill(0);

  for (let row = n - 1; row >= 0; row--) {
    let sum = constants[row];

    for (let col = row + 1; col < n; col++) {
      sum -= matrix[row][col] * solution[col];
    }

    solution[row] = round(sum / matrix[row][row]);
    iterations.push({
      step: iterations.length + 1, phase: 'back-substitution', variable: row + 1,
      value: solution[row], numerator: sum, pivot: matrix[row][row],
      substitution: `x${row + 1} = ${sum} / ${matrix[row][row]} = ${solution[row]}`,
      equation: `x_{${row + 1}} = \\frac{${latexNumber(sum)}}{${latexNumber(matrix[row][row])}} = ${latexNumber(solution[row])}`,
    });
  }

  return solution;
}

function buildVariableMap(solution) {
  return solution.reduce((variables, value, index) => {
    variables[`x${index + 1}`] = round(value);
    return variables;
  }, {});
}

module.exports = {
  solveGaussElimination,
  gaussElimination: solveGaussElimination,
};
