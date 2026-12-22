'use strict';

const round = require('../common/utils/round');
const { solveNewtonRaphson } = require('../modules/solvers/rootFinding/newtonRaphson.service');
const { solveSecant } = require('../modules/solvers/rootFinding/secant.service');
const { solveGaussElimination } = require('../modules/solvers/linearAlgebra/gaussElimination.service');
const { solveJacobi } = require('../modules/solvers/linearAlgebra/jacobi.service');
const { solveGaussSeidel } = require('../modules/solvers/linearAlgebra/gaussSeidel.service');

const options = { tolerance: 1e-12, maxIterations: 100, includeExplanation: true, includeGraphData: false };

test('preserves small nonzero values, full solver precision, and normalizes negative zero', () => {
  expect(round(1e-25)).toBe(1e-25);
  expect(round(1 / 3)).toBe(1 / 3);
  expect(Object.is(round(-0), -0)).toBe(false);
  expect(round(1.23456, 2)).toBe(1.23);
});

test('an exact Newton starting root precedes derivative validation and uses zero iterations', () => {
  const result = solveNewtonRaphson({ ...options, equation: 'sqrt(x)', initialGuess: 0 });
  expect(result.status).toBe('converged');
  expect(result.finalAnswer).toMatchObject({ root: 0, functionValue: 0, iterationsUsed: 0 });
  expect(result.iterations).toHaveLength(0);
  expect(result.warnings).not.toContain('No derivativeEquation provided; numerical derivative was used');
});

test('Secant accepts either exact starting root before testing its denominator', () => {
  const result = solveSecant({ ...options, equation: 'x*(x-1)', firstGuess: 0, secondGuess: 1 });
  expect(result.status).toBe('converged');
  expect(result.finalAnswer.iterationsUsed).toBe(0);
});

test.each([
  [solveNewtonRaphson, { initialGuess: 0, derivativeEquation: '1' }],
  [solveSecant, { firstGuess: 0, secondGuess: 2 }],
])('an exact root on the last allowed update is converged', (solve, guesses) => {
  const result = solve({ ...options, ...guesses, equation: 'x-1', maxIterations: 1 });
  expect(result.status).toBe('converged');
  expect(result.finalAnswer).toMatchObject({ root: 1, functionValue: 0, iterationsUsed: 1 });
});

test('numerical differentiation of a large Newton iterate uses a representable step', () => {
  const result = solveNewtonRaphson({ ...options, equation: 'x-1e12', initialGuess: 1e12 + 1 });
  expect(result.status).toBe('converged');
  expect(result.finalAnswer.root).toBe(1e12);
});

test('a tiny Newton step with a large residual is not reported as converged', () => {
  const result = solveNewtonRaphson({ ...options, equation: 'x^2+1', derivativeEquation: '1e20', initialGuess: 0, maxIterations: 2 });
  expect(result.status).toBe('max_iterations_reached');
  expect(result.finalAnswer.functionValue).toBeGreaterThanOrEqual(1);
  expect(result.finalAnswer.iterationsUsed).toBe(result.iterations.length);
});

test.each([
  [solveNewtonRaphson, { equation: '1e-20*(x-1)', derivativeEquation: '1e-20', initialGuess: 0 }],
  [solveSecant, { equation: '1e-20*(x-1)', firstGuess: 0, secondGuess: 2 }],
])('a rescaled equation does not trip an absolute derivative/denominator guard', (solve, input) => {
  const result = solve({ ...options, ...input });
  expect(result.status).toBe('converged');
  expect(result.finalAnswer.root).toBeCloseTo(1, 12);
});

test('out-of-domain plotting samples do not fail a valid root calculation', () => {
  const result = solveNewtonRaphson({ ...options, equation: 'sqrt(x)-1', derivativeEquation: '1/(2*sqrt(x))', initialGuess: 1, includeGraphData: true });
  expect(result.status).toBe('converged');
  expect(result.graphData.some((point) => point.y === null)).toBe(true);
  expect(result.graphData.some((point) => point.y !== null)).toBe(true);
});

test.each([solveJacobi, solveGaussSeidel])('linear iteration checks the residual as well as the step change', (solve) => {
  const result = solve({ ...options, matrix: [[1, 1e12], [1e12, 1]], constants: [1, 1], initialGuess: [1e-12, 1e-12], tolerance: 1e-4, maxIterations: 1 });
  expect(result.status).not.toBe('converged');
  expect(result.finalAnswer.verification.residualNorm).toBeGreaterThan(1e-4);
});

test.each([solveGaussElimination, solveJacobi, solveGaussSeidel])('uniformly small nonsingular systems remain solvable', (solve) => {
  const matrix = [[2e-20, 0], [0, 4e-20]];
  const constants = [2e-20, 8e-20];
  const result = solve({ ...options, matrix, constants });
  expect(result.status).toBe('converged');
  expect(result.finalAnswer.solution).toEqual([1, 2]);
  expect(result.finalAnswer.verification.residualNorm).toBe(0);
});

test.each([solveJacobi, solveGaussSeidel])('a valid large solution is not mistaken for divergence', (solve) => {
  const result = solve({ ...options, matrix: [[1, 0], [0, 1]], constants: [1e20, 2e20] });
  expect(result.status).toBe('converged');
  expect(result.finalAnswer.solution).toEqual([1e20, 2e20]);
  expect(result.finalAnswer.verification.residualNorm).toBe(0);
});

test('elimination supplies actual back substitution and verification of its returned solution', () => {
  const result = solveGaussElimination({ matrix: [[0, 2], [3, 4]], constants: [4, 11], includeExplanation: true });
  expect(result.iterations.some((row) => row.phase === 'pivot')).toBe(true);
  expect(result.iterations.filter((row) => row.phase === 'back-substitution')).toHaveLength(2);
  expect(result.finalAnswer.solution).toEqual([1, 2]);
  expect(result.finalAnswer.verification.computed).toEqual([4, 11]);
});

test('singular systems still reject with the precondition code', () => {
  expect(() => solveGaussElimination({ matrix: [[1, 2], [2, 4]], constants: [1, 2] })).toThrow('singular');
});
