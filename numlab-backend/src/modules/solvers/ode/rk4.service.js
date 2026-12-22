'use strict';

const { describeTrace, requireProgress, shouldRecord } = require('../solverWork');
const {
  advanceX,
  buildExplanation,
  buildFinalAnswer,
  buildGraphData,
  buildInput,
  buildResult,
  compileDerivative,
  gridX,
  resolveSteps,
  round,
  validateStepGrid,
} = require('./ode.utils');

function solveRK4(params) {
  const start = Date.now();
  const { x0, y0, h, includeExplanation, includeGraphData } = params;
  const steps = resolveSteps(params);
  validateStepGrid(params, steps);
  const derivative = compileDerivative(params.equation, 4 * steps);
  const input = buildInput(params, steps);
  const iterations = [];
  const warnings = [];
  const points = includeGraphData ? [{ x: x0, y: y0 }] : [];

  let x = x0;
  let y = y0;

  for (let step = 1; step <= steps; step++) {
    const record = shouldRecord(step, steps);
    const nextX = gridX(params, step, steps);
    const midX = gridX(params, step - 0.5, steps);
    const result = computeRK4Step(derivative, x, y, h, step, nextX, midX, record);
    x = result.nextX;
    y = result.nextY;
    if (record) {
      iterations.push(result.row);
      if (includeGraphData) points.push({ x, y });
    }
  }
  describeTrace(warnings, iterations.length, steps);

  return buildResult({
    method: 'RK4 Method',
    input,
    iterations,
    finalAnswer: buildFinalAnswer({ x, y }, steps),
    explanation: includeExplanation ? buildExplanation('RK4 Method', [
      'Compute four slopes across the current step.',
      'Weight the two midpoint slopes twice.',
      'Advance y using the weighted average slope.',
    ]) : null,
    graphData: includeGraphData ? buildGraphData(points) : [],
    warnings,
    start,
  });
}

function computeRK4Step(derivative, x, y, h, step, nextX, midX, record = true) {
  advanceX(x, nextX);
  requireProgress(x, midX, 'h is too small to resolve the RK4 midpoint');
  requireProgress(midX, nextX, 'h is too small to resolve the RK4 midpoint');
  const k1 = derivative(x, y);
  const k2 = derivative(midX, y + (h * k1) / 2);
  const k3 = derivative(midX, y + (h * k2) / 2);
  const k4 = derivative(nextX, y + h * k3);
  const nextY = round(y + (h / 6) * (k1 + 2 * k2 + 2 * k3 + k4));

  const row = record ? {
    step,
    x: round(x),
    y: round(y),
    k1: round(k1),
    k2: round(k2),
    k3: round(k3),
    k4: round(k4),
    nextX: round(nextX),
    nextY: round(nextY),
    formulaTemplate: 'y_next = y + (h / 6) * (k1 + 2*k2 + 2*k3 + k4)',
    substitution: `y_next = ${round(y)} + (${round(h)} / 6) * (${round(k1)} + 2*${round(k2)} + 2*${round(k3)} + ${round(k4)}) = ${round(nextY)}`,
  } : null;
  return { nextX, nextY, row };
}

module.exports = {
  computeRK4Step,
  solveRK4,
  rk4: solveRK4,
};
