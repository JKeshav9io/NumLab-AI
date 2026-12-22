'use strict';

const { AppError, errorCodes } = require('../../../common/errors');
const { computeRK4Step } = require('./rk4.service');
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

function solveMilne(params) {
  const start = Date.now();
  const { x0, y0, h, includeExplanation, includeGraphData } = params;
  const steps = resolveSteps(params);

  if (steps < 4) {
    throw new AppError(
      'Milne Predictor-Corrector Method requires at least 4 steps',
      400,
      errorCodes.SOLVER_PRECONDITION_FAILED,
      { steps }
    );
  }

  validateStepGrid(params, steps);
  // One initial slope, five evaluations per RK4 starter, two per correction.
  const derivative = compileDerivative(params.equation, 16 + 2 * (steps - 3));
  const input = buildInput(params, steps);
  const iterations = [];
  const warnings = ['Milne Predictor-Corrector Method used RK4 starter values for the first 4 points'];
  const recent = [{
    x: x0,
    y: y0,
    f: derivative(x0, y0),
  }];
  const points = includeGraphData ? [recent[0]] : [];

  for (let step = 1; step <= 3; step++) {
    const previous = recent[recent.length - 1];
    const { nextX, nextY, row } = computeRK4Step(
      derivative, previous.x, previous.y, h, step,
      gridX(params, step, steps), gridX(params, step - 0.5, steps)
    );
    const nextPoint = {
      x: nextX,
      y: nextY,
      f: derivative(nextX, nextY),
    };

    iterations.push({ ...row, phase: 'rk4-starter' });
    recent.push(nextPoint);
    if (includeGraphData) points.push(nextPoint);
  }

  for (let step = 4; step <= steps; step++) {
    const [oldest, second, third, current] = recent;
    const yNMinus3 = oldest.y;
    const fNMinus2 = second.f;
    const fNMinus1 = third.f;
    const fN = current.f;
    const nextX = advanceX(current.x, gridX(params, step, steps));
    const predictedY = yNMinus3 + (4 * h / 3) * (2 * fN - fNMinus1 + 2 * fNMinus2);
    const predictedSlope = derivative(nextX, predictedY);
    const correctedY = third.y + (h / 3) * (fNMinus1 + 4 * fN + predictedSlope);
    const correctedSlope = derivative(nextX, correctedY);

    const nextPoint = { x: nextX, y: correctedY, f: correctedSlope };
    if (shouldRecord(step, steps)) {
      iterations.push({
        step,
        phase: 'milne-corrector',
        x: round(current.x),
        y: round(current.y),
        nextX: round(nextX),
        fNMinus2: round(fNMinus2),
        fNMinus1: round(fNMinus1),
        fN: round(fN),
        predictedY: round(predictedY),
        predictedSlope: round(predictedSlope),
        correctedY: round(correctedY),
        formulaTemplate: 'predict: y_{n+1} = y_{n-3} + (4h/3)*(2f_n - f_{n-1} + 2f_{n-2}); correct: y_{n+1} = y_{n-1} + (h/3)*(f_{n-1} + 4f_n + f_{n+1})',
        substitution: `predictedY = ${round(predictedY)}, correctedY = ${round(correctedY)}`,
      });
      if (includeGraphData) points.push(nextPoint);
    }
    recent.shift();
    recent.push(nextPoint);
  }
  describeTrace(warnings, iterations.length, steps);

  return buildResult({
    method: 'Milne Predictor-Corrector Method',
    input,
    iterations,
    finalAnswer: buildFinalAnswer(recent[3], steps),
    explanation: includeExplanation ? buildExplanation('Milne Predictor-Corrector Method', [
      'Generate the first 4 points using RK4 starter values.',
      'Predict the next value with Milne predictor formula.',
      'Correct the predicted value with the Milne-Simpson corrector formula.',
    ]) : null,
    graphData: includeGraphData ? buildGraphData(points) : [],
    warnings,
    start,
  });
}

module.exports = {
  solveMilne,
  milne: solveMilne,
};
