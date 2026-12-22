'use strict';

const { performance } = require('node:perf_hooks');
const { join, resolve } = require('node:path');
const solverDir = process.argv[2] ? resolve(process.argv[2]) : join(__dirname, '../src/modules/solvers');
const jacobiIterations = process.argv[3] ? Number(process.argv[3]) : 1000;
const { solveRK4 } = require(join(solverDir, 'ode/rk4.service'));
const { solveSimpsonOneThird } = require(join(solverDir, 'integration/simpsonOneThird.service'));
const { solveJacobi } = require(join(solverDir, 'linearAlgebra/jacobi.service'));
const { solveGaussElimination } = require(join(solverDir, 'linearAlgebra/gaussElimination.service'));
const { solveLagrangeDifferentiation } = require(join(solverDir, 'differentiation/lagrangeDifferentiation.service'));

const options = { includeExplanation: true, includeGraphData: true };
const order = 32;
const denseMatrix = Array.from({ length: order }, (_, i) =>
  Array.from({ length: order }, (_, j) => (i === j ? 31.0001 : 1)));
const gaussianMatrix = denseMatrix.map((row, index) =>
  row.map((value, column) => value + Math.sin(index + column / 5)));
const constants = Array(order).fill(1);
const cases = {
  rk4: () => solveRK4({ ...options, equation: 'sin(x)+cos(x)-y/(1+x^2)', x0: 0, y0: 1, h: 0.001, steps: 10000 }),
  simpson: () => solveSimpsonOneThird({
    ...options, equation: 'sin(x)+cos(x)+1/(1+x^2)', lowerBound: 0, upperBound: 10, subintervals: 10000,
  }),
  jacobi: () => solveJacobi({ ...options, matrix: denseMatrix, constants, tolerance: 1e-12, maxIterations: jacobiIterations }),
  gaussian: () => solveGaussElimination({ ...options, matrix: gaussianMatrix, constants }),
  lagrangeDerivative: () => solveLagrangeDifferentiation({
    ...options, points: Array.from({ length: 100 }, (_, x) => ({ x, y: x * x })), targetX: 49.5,
  }),
};

function median(values) {
  return values.sort((a, b) => a - b)[Math.floor(values.length / 2)];
}

async function measure(solve) {
  solve();
  solve();
  const runs = [];
  for (let index = 0; index < 5; index++) {
    global.gc();
    const heapBefore = process.memoryUsage().heapUsed;
    const start = performance.now();
    const timer = new Promise((resolve) => setTimeout(() => resolve(performance.now() - start), 0));
    const result = solve();
    const solveMs = performance.now() - start;
    const json = JSON.stringify(result);
    runs.push({
      solveMs,
      eventLoopMs: await timer,
      heapDeltaMiB: (process.memoryUsage().heapUsed - heapBefore) / (1024 ** 2),
      jsonBytes: Buffer.byteLength(json),
      rows: result.iterations.length,
    });
  }
  return Object.fromEntries(Object.keys(runs[0]).map((key) =>
    [key, Number(median(runs.map((run) => run[key])).toFixed(2))]));
}

async function main() {
  for (const [name, solve] of Object.entries(cases)) {
    console.log(name, await measure(solve));
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
