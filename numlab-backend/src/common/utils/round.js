'use strict';

const { AppError, errorCodes } = require('../errors');

/**
 * Retains solver precision, or rounds to explicitly requested decimal places.
 * Normalizes -0 to 0.
 * @param {number} value
 * @param {number} [decimals]
 * @returns {number}
 */
function round(value, decimals) {
  if (!Number.isFinite(value)) {
    throw new AppError(
      'Calculation exceeded the finite numerical range. Check the input scale and mathematical domain.',
      400,
      errorCodes.SOLVER_PRECONDITION_FAILED
    );
  }
  const rounded = decimals === undefined ? value : Number.parseFloat(value.toFixed(decimals));
  return Object.is(rounded, -0) ? 0 : rounded;
}

module.exports = round;
module.exports.round = round;
