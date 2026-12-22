'use strict';

const { describeTrace, shouldRecord } = require('../solverWork');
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

function solveEuler(params) {
  const start = Date.now();
  const { x0, y0, h, includeExplanation, includeGraphData } = params;
  const steps = resolveSteps(params);
  validateStepGrid(params, steps);
  const derivative = compileDerivative(params.equation, steps * 1);
  const input = buildInput(params, steps);
  const iterations = [];
  const warnings = [];
  const points = includeGraphData ? [{ x: x0, y: y0 }] : [];

  let x = x0;
  let y = y0;

  for (let step = 1; step <= steps; step++) {
    const slope = derivative(x, y);
    const nextX = advanceX(x, gridX(params, step, steps));
    const nextY = round(y + h * slope);

    if (shouldRecord(step, steps)) {
      iterations.push({
        step,
        x: round(x),
        y: round(y),
        fXY: round(slope),
        nextX: round(nextX),
        nextY: round(nextY),
        formulaTemplate: 'y_next = y + h * f(x, y)',
        substitution: `y_next = ${round(y)} + ${round(h)} * ${round(slope)} = ${round(nextY)}`,
      });
      if (includeGraphData) points.push({ x: nextX, y: nextY });
    }

    x = nextX;
    y = nextY;
  }
  describeTrace(warnings, iterations.length, steps);

  return buildResult({
    method: 'Euler Method',
    input,
    iterations,
    finalAnswer: buildFinalAnswer({ x, y }, steps),
    explanation: includeExplanation ? buildExplanation('Euler Method', [
      'Evaluate the slope f(x, y) at the current point.',
      'Advance y using y_next = y + h * f(x, y).',
      'Repeat until the requested number of steps is complete.',
    ]) : null,
    graphData: includeGraphData ? buildGraphData(points) : [],
    warnings,
    start,
  });
}

module.exports = {
  solveEuler,
  euler: solveEuler,
};
