'use strict';

const refreshTokenRepository = require('./repositories/refreshTokenRepository');
const aiExplanationRepository = require('./repositories/aiExplanationRepository');
const logger = require('../config/logger');
const CLEANUP_INTERVAL_MS = 5 * 60 * 1000;

function startDatabaseCleanup() {
  let running;
  const timer = setInterval(() => {
    if (running) return;
    running = cleanupExpiredRecords()
      .catch((error) => logger.warn({ code: error.code }, 'Database TTL cleanup failed'))
      .finally(() => { running = undefined; });
  }, CLEANUP_INTERVAL_MS);
  timer.unref();
  return async function stopDatabaseCleanup() {
    clearInterval(timer);
    await running;
  };
}

/**
 * Cleans up expired refresh tokens.
 * @param {Date} [now=new Date()]
 * @returns {Promise<number>} Count of deleted tokens
 */
async function cleanupExpiredRefreshTokens(now = new Date()) {
  return await refreshTokenRepository.deleteExpired(now);
}

/**
 * Cleans up expired stateless AI cache records.
 * @param {Date} [now=new Date()]
 * @returns {Promise<number>} Count of deleted explanations
 */
async function cleanupExpiredAiExplanations(now = new Date()) {
  return await aiExplanationRepository.deleteExpiredCacheBatch(now);
}

/**
 * Cleans up one batch per table. Wait for both operations, even if one fails.
 * @param {Date} [now=new Date()]
 * @returns {Promise<{ refreshTokensDeleted: number, aiExplanationsDeleted: number }>}
 */
async function cleanupExpiredRecords(now = new Date()) {
  const [refreshResult, aiResult] = await Promise.allSettled([
    cleanupExpiredRefreshTokens(now),
    cleanupExpiredAiExplanations(now),
  ]);
  if (refreshResult.status === 'rejected') throw refreshResult.reason;
  if (aiResult.status === 'rejected') throw aiResult.reason;
  const refreshTokensDeleted = refreshResult.value;
  const aiExplanationsDeleted = aiResult.value;

  logger.info(
    { refreshTokensDeleted, aiExplanationsDeleted },
    'Completed TTL cleanup of expired records'
  );

  return {
    refreshTokensDeleted,
    aiExplanationsDeleted,
  };
}

module.exports = {
  cleanupExpiredRefreshTokens,
  cleanupExpiredAiExplanations,
  cleanupExpiredRecords,
  startDatabaseCleanup,
};
