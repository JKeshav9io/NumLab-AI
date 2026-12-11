'use strict';

/**
 * Retains solver precision, or rounds to explicitly requested decimal places.
 * Normalizes -0 to 0.
 * @param {number} value
 * @param {number} [decimals]
 * @returns {number}
 */
function round(value, decimals) {
  const rounded = decimals === undefined ? value : Number.parseFloat(value.toFixed(decimals));
  return Object.is(rounded, -0) ? 0 : rounded;
}

module.exports = round;
module.exports.round = round;
