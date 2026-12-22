'use strict';

const { compileExpression, evaluateAt } = require('../common/utils/mathParser');
const { solveBisection } = require('../modules/solvers/rootFinding/bisection.service');
const { solveFunctionFiniteDifference } = require('../modules/solvers/differentiation/functionFiniteDifference.service');
const { solveLagrangeDifferentiation } = require('../modules/solvers/differentiation/lagrangeDifferentiation.service');
const { solveGaussElimination } = require('../modules/solvers/linearAlgebra/gaussElimination.service');
const { solveJacobi } = require('../modules/solvers/linearAlgebra/jacobi.service');
const { solveGaussSeidel } = require('../modules/solvers/linearAlgebra/gaussSeidel.service');
const { solveEuler } = require('../modules/solvers/ode/euler.service');
const { solveHeun } = require('../modules/solvers/ode/heun.service');
const { solveMilne } = require('../modules/solvers/ode/milne.service');
const { solveRK4 } = require('../modules/solvers/ode/rk4.service');
const { solveGaussLegendre } = require('../modules/solvers/integration/gaussLegendre.service');
const { solveSimpsonOneThird } = require('../modules/solvers/integration/simpsonOneThird.service');
const { validateEulerODE, validateLagrangeInterpolation } = require('../modules/solvers/solvers.validator');

const options = { includeGraphData: true, includeExplanation: true };
const ode = { ...options, x0: 0, y0: 1, h: 0.125, equation: '2' };
const integration = { ...options, lowerBound: 0, upperBound: 1, equation: 'x^2' };

function denseMatrix(order) {
  return Array.from({ length: order }, (_, row) =>
    Array.from({ length: order }, (_, column) => (row === column ? order - 0.9999 : 1)));
}

function payloadBytes(result) {
  return Buffer.byteLength(JSON.stringify(result));
}

test('the expression parser supports scalar arithmetic, implicit multiplication and piecewise formulas', () => {
  const f = compileExpression('x < 0 ? abs(x) : 2x + sin(pi / 2)');
  expect(evaluateAt(f, { x: -3 })).toBe(3);
  expect(evaluateAt(f, { x: 2 })).toBe(5);
});

test.each(['[x, 1]', 'unknown(x)', 'y + 1', '('.repeat(34) + 'x' + ')'.repeat(34)])(
  'expressions outside the scalar grammar or complexity limits are rejected',
  (expression) => {
    expect(() => compileExpression(expression)).toThrow(expect.objectContaining({ code: 'INVALID_EXPRESSION' }));
  }
);

test('expression complexity is budgeted together with the RK4 evaluation count', () => {
  const equation = Array.from({ length: 16 }, () => 'sin(x)').join('+');
  expect(() => solveRK4({ ...ode, equation, steps: 10_000 })).toThrow(/calculation budget/);
  expect(solveRK4({ ...ode, equation, steps: 100 }).finalAnswer.stepsUsed).toBe(100);
});

test.each([solveEuler, solveHeun, solveRK4, solveMilne])(
  'long ODE runs retain bounded steps and plot points with the true endpoint',
  (solve) => {
    const result = solve({ ...ode, steps: 10_000 });
    expect(result.finalAnswer).toMatchObject({ x: 1250, y: 2501, stepsUsed: 10_000 });
    expect(result.iterations.length).toBeLessThanOrEqual(200);
    expect(result.iterations.at(-1).step).toBe(10_000);
    expect(result.graphData.length).toBeLessThanOrEqual(201);
    expect(result.graphData[0]).toEqual({ x: 0, y: 1 });
    expect(result.graphData.at(-1)).toEqual({ x: 1250, y: 2501 });
    expect(result.warnings.join(' ')).toMatch(/of 10000 calculation steps/);
    expect(payloadBytes(result)).toBeLessThan(130_000);
  }
);

test('invalid ODE grids and overflow on the final update are rejected', () => {
  expect(() => validateEulerODE({ ...ode, xn: 1e-15 })).toThrow(/Validation failed/);
  expect(() => solveEuler({ ...ode, x0: 1e15, h: 0.001, steps: 1 })).toThrow(/advance x/);
  expect(() => solveEuler({ ...ode, y0: 1e308, equation: '1e308', h: 1, steps: 1 })).toThrow(/finite numerical range/);
  expect(() => solveEuler({ ...ode, steps: Infinity })).toThrow(/whole number of steps/);
  expect(() => solveRK4({ ...ode, x0: 2 ** 52, h: 1, steps: 1 })).toThrow(/advance x|midpoint/);
});

test('ODE grid positions do not accumulate rounding drift at large coordinates', () => {
  const result = solveEuler({ ...ode, x0: 1e15, h: 0.3, steps: 100 });
  expect(result.finalAnswer.x).toBe(1e15 + 30);
  expect(result.finalAnswer.y).toBeCloseTo(61, 12);
});

test('Simpson includes every ordinate in the integral while bounding the response trace', () => {
  const result = solveSimpsonOneThird({ ...integration, subintervals: 10_000 });
  expect(result.finalAnswer.integral).toBeCloseTo(1 / 3, 13);
  expect(result.iterations.length).toBeLessThanOrEqual(200);
  expect(result.iterations.at(-1)).toMatchObject({ index: 10_000, x: 1 });
  expect(result.graphData).toHaveLength(81);
  expect(payloadBytes(result)).toBeLessThan(70_000);
  expect(() => solveSimpsonOneThird({ ...integration, subintervals: 10_002 })).toThrow(/subinterval/i);
  expect(() => solveSimpsonOneThird({ ...integration, equation: '1e308', subintervals: 4 })).toThrow(/finite numerical range/);
});

test('integration graph gaps do not invalidate finite quadrature nodes', () => {
  const result = solveGaussLegendre({ ...integration, equation: 'sqrt(x - 0.1)', points: 2 });
  expect(Number.isFinite(result.finalAnswer.integral)).toBe(true);
  expect(result.graphData[0].y).toBeNull();
});

test.each([solveJacobi, solveGaussSeidel])('iterative linear work is capped by matrix order', (solve) => {
  const params = { ...options, matrix: denseMatrix(32), constants: Array(32).fill(1), tolerance: 1e-12 };
  expect(() => solve({ ...params, maxIterations: 1001 })).toThrow(/calculation budget/);
  const result = solve({ ...params, maxIterations: 1000 });
  expect(result.iterations.at(-1).iteration).toBe(result.finalAnswer.iterationsUsed);
  expect(result.iterations.length).toBeLessThanOrEqual(16);
  expect(payloadBytes(result)).toBeLessThan(650_000);
});

test('Gaussian elimination retains every operation and bounds full matrix snapshots', () => {
  const matrix = denseMatrix(32);
  const result = solveGaussElimination({ ...options, matrix, constants: Array(32).fill(1) });
  expect(result.iterations.filter((row) => row.phase === 'elimination')).toHaveLength(496);
  expect(result.iterations.filter((row) => row.matrix)).toHaveLength(31);
  expect(result.finalAnswer.verification.residualNorm).toBeLessThan(1e-10);
  expect(payloadBytes(result)).toBeLessThan(750_000);
});

test('a bracket narrowing onto a jump does not report a root', () => {
  const result = solveBisection({
    ...options, equation: 'x < 0.1 ? -1 : 1', lowerBound: -1, upperBound: 1,
    maxIterations: 1000, tolerance: 1e-4,
  });
  expect(result.finalAnswer).toMatchObject({ converged: false, residual: 1 });
  expect(result.finalAnswer.reason).toMatch(/machine precision/);
  expect(result.finalAnswer.iterationsUsed).toBeLessThan(60);
});

test('finite differences reject collapsed stencils and non-real evaluations', () => {
  const params = { ...options, equation: 'sqrt(x)', h: 0.001, variant: 'central' };
  expect(() => solveFunctionFiniteDifference({ ...params, targetX: 1e15 })).toThrow(/resolve.*stencil/);
  expect(() => solveFunctionFiniteDifference({ ...params, targetX: 0 })).toThrow(
    expect.objectContaining({ code: 'EVAL_FAILED' })
  );
});

test('tabular work is bounded and the product-rule recurrence works at a data node', () => {
  const points = Array.from({ length: 100 }, (_, x) => ({ x, y: x ** 2 }));
  expect(() => validateLagrangeInterpolation({ points: [...points, { x: 100, y: 0 }], targetX: 49 })).toThrow(/Validation failed/);
  const result = solveLagrangeDifferentiation({ ...options, points, targetX: 49 });
  expect(result.finalAnswer.derivative).toBeCloseTo(98, 8);
});
