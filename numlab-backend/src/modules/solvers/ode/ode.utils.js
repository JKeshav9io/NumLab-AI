'use strict';

const { compileExpression, evaluateAt } = require('../../../common/utils/mathParser');
const { AppError, errorCodes } = require('../../../common/errors');
const round = require('../../../common/utils/round');
const { MAX_ODE_STEPS, requireProgress } = require('../solverWork');

const STEP_MULTIPLE_TOLERANCE = 1e-10;

function buildInput(params, resolvedSteps) {
  return {
    equation: params.equation,
    x0: round(params.x0),
    y0: round(params.y0),
    h: round(params.h),
    xn: params.xn === undefined ? null : round(params.xn),
    steps: resolvedSteps,
  };
}

function resolveSteps(params) {
  if (params.steps !== undefined) {
    return params.steps;
  }

  return Math.round((params.xn - params.x0) / params.h);
}

function validateStepGrid(params, steps) {
  const { x0, h, xn } = params;
  if (!Number.isSafeInteger(steps) || steps < 1 || steps > MAX_ODE_STEPS
    || (xn !== undefined && !isWholeStepMultiple(x0, xn, h))) {
    throw new AppError('ODE requires a whole number of steps from 1 to 10000', 400, errorCodes.SOLVER_PRECONDITION_FAILED);
  }
  const end = xn ?? x0 + steps * h;
  requireProgress(x0, x0 + h, 'h is too small to advance x at this scale');
  requireProgress(x0, end, 'ODE endpoint is outside the finite numerical range');
  requireProgress(end - h, end, 'h is too small to advance x at the endpoint scale');
}

function advanceX(x, nextX) {
  return requireProgress(x, nextX, 'h cannot advance x within the finite numerical range');
}

function gridX({ x0, h, xn }, step, steps) {
  return step === steps && xn !== undefined ? xn : x0 + step * h;
}

function compileDerivative(equation, evaluations) {
  const compiled = compileExpression(equation, { allowY: true, evaluations });
  const scope = new Map();
  return function derivative(x, y) {
    scope.set('x', x);
    scope.set('y', y);
    return evaluateAt(compiled, scope);
  };
}

function buildGraphData(points) {
  return points.map((point) => ({
    x: round(point.x),
    y: round(point.y),
  }));
}

function buildFinalAnswer(point, stepsUsed, reason = 'Completed requested steps') {
  return {
    x: round(point.x),
    y: round(point.y),
    stepsUsed,
    converged: true,
    reason,
  };
}

function buildExplanation(method, steps) {
  return {
    summary: `${method} computed the approximate solution for the requested ODE initial value problem.`,
    steps,
  };
}

function buildResult({ method, input, iterations, finalAnswer, explanation, graphData, warnings, start }) {
  return {
    method,
    status: 'converged',
    input,
    iterations,
    finalAnswer,
    explanation,
    graphData,
    warnings,
    executionTimeMs: Date.now() - start,
  };
}

function isWholeStepMultiple(x0, xn, h) {
  const rawSteps = (xn - x0) / h;
  return Math.round(rawSteps) >= 1 && Math.abs(rawSteps - Math.round(rawSteps)) <= STEP_MULTIPLE_TOLERANCE;
}

module.exports = {
  STEP_MULTIPLE_TOLERANCE,
  advanceX,
  buildExplanation,
  buildFinalAnswer,
  buildGraphData,
  buildInput,
  buildResult,
  compileDerivative,
  gridX,
  isWholeStepMultiple,
  resolveSteps,
  round,
  validateStepGrid,
};
