'use strict';

const math = require('mathjs/number');
const { AppError, errorCodes } = require('../errors');

const MAX_EXPRESSION_LENGTH = 500;
const MAX_EXPRESSION_NODES = 128;
const MAX_EXPRESSION_DEPTH = 32;
// A request can trade expression complexity for evaluations, up to this cost.
const MAX_EXPRESSION_WORK = 450_000;
const GRAPH_SEGMENTS = 80;
const constants = new Set(['pi', 'e', 'tau', 'phi', 'PI', 'E']);
const operators = new Set([
  'add', 'subtract', 'multiply', 'divide', 'pow', 'mod', 'unaryPlus', 'unaryMinus',
  'equal', 'unequal', 'smaller', 'smallerEq', 'larger', 'largerEq', 'and', 'or', 'not',
]);
const unaryFunctions = new Set([
  'abs', 'sqrt', 'cbrt', 'exp', 'expm1', 'log10', 'log2', 'log1p',
  'sin', 'cos', 'tan', 'asin', 'acos', 'atan', 'sinh', 'cosh', 'tanh',
  'asinh', 'acosh', 'atanh', 'sec', 'csc', 'cot', 'sign', 'floor', 'ceil', 'fix',
]);
const optionalBinaryFunctions = new Set(['log', 'round']);
const binaryFunctions = new Set(['atan2', 'pow', 'mod', 'nthRoot']);
const scalarReductions = new Set(['min', 'max', 'hypot']);

function invalidExpression(message) {
  return new AppError(message, 400, errorCodes.INVALID_EXPRESSION);
}

function compileExpression(expression, { allowY = false, evaluations = 1 } = {}) {
  if (typeof expression !== 'string' || expression.length > MAX_EXPRESSION_LENGTH) {
    throw invalidExpression(`Provide an expression of at most ${MAX_EXPRESSION_LENGTH} characters`);
  }

  let ast;
  try {
    ast = math.parse(expression);
  } catch {
    throw invalidExpression('Invalid mathematical expression');
  }

  let nodeCount = 0;
  let operations = 0;

  function visit(node, depth) {
    if (++nodeCount > MAX_EXPRESSION_NODES || depth > MAX_EXPRESSION_DEPTH) {
      throw invalidExpression('Expression is too complex. Simplify it or split the calculation.');
    }
    if (node.isConstantNode && Number.isFinite(node.value)) return;
    if (node.isSymbolNode && (node.name === 'x' || (allowY && node.name === 'y') || constants.has(node.name))) return;

    if (node.isParenthesisNode) {
      visit(node.content, depth + 1);
      return;
    }

    operations++;
    if (node.isOperatorNode && operators.has(node.fn) && !node.isPercentage) {
      node.args.forEach((arg) => visit(arg, depth + 1));
    } else if (node.isFunctionNode && node.fn.isSymbolNode && allowedFunction(node.name, node.args.length)) {
      node.args.forEach((arg) => visit(arg, depth + 1));
    } else if (node.isConditionalNode) {
      [node.condition, node.trueExpr, node.falseExpr].forEach((arg) => visit(arg, depth + 1));
    } else {
      throw invalidExpression('Use real scalar arithmetic, supported math functions and the variables for this solver');
    }
  }

  visit(ast, 1);
  if (!Number.isSafeInteger(evaluations) || (operations + 1) * evaluations > MAX_EXPRESSION_WORK) {
    throw new AppError(
      'Expression and requested steps exceed the calculation budget. Reduce the step count or simplify the expression.',
      400,
      errorCodes.SOLVER_PRECONDITION_FAILED
    );
  }
  return ast.compile();
}

function allowedFunction(name, arity) {
  return (unaryFunctions.has(name) && arity === 1)
    || (optionalBinaryFunctions.has(name) && (arity === 1 || arity === 2))
    || (binaryFunctions.has(name) && arity === 2)
    || (scalarReductions.has(name) && arity >= 1 && arity <= 8);
}

function evaluateAt(compiled, scope) {
  try {
    const x = scope instanceof Map ? scope.get('x') : scope.x;
    const y = scope instanceof Map ? scope.get('y') : scope.y;
    if (!Number.isFinite(x) || (y !== undefined && !Number.isFinite(y))) {
      throw new Error('Non-finite input');
    }
    const value = compiled.evaluate(scope);

    if (typeof value !== 'number' || !Number.isFinite(value)) {
      throw new Error('Expression did not evaluate to a finite number');
    }

    return value;
  } catch (_err) {
    throw new AppError(
      'Expression is undefined or outside the finite real-number range at a calculation point',
      400,
      errorCodes.EVAL_FAILED
    );
  }
}

function numericalDerivative(compiled, x, h = Math.cbrt(Number.EPSILON) * Math.max(1, Math.abs(x))) {
  const forward = evaluateAt(compiled, { x: x + h });
  const backward = evaluateAt(compiled, { x: x - h });

  return (forward - backward) / (2 * h);
}

function sampleFunctionGraph(compiled, start, end) {
  const points = [];
  const scope = new Map();
  for (let index = 0; index <= GRAPH_SEGMENTS; index++) {
    const fraction = index / GRAPH_SEGMENTS;
    const x = index === GRAPH_SEGMENTS ? end : start * (1 - fraction) + end * fraction;
    scope.set('x', x);
    try {
      points.push({ x, y: evaluateAt(compiled, scope) });
    } catch (error) {
      if (error.code !== errorCodes.EVAL_FAILED) throw error;
      points.push({ x, y: null });
    }
  }
  return points;
}

module.exports = {
  compileExpression,
  evaluateAt,
  GRAPH_SEGMENTS,
  MAX_EXPRESSION_LENGTH,
  numericalDerivative,
  sampleFunctionGraph,
};
