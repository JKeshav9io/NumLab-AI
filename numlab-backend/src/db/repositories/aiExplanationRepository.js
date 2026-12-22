'use strict';

const { prisma } = require('../index');
const logger = require('../../config/logger');
const { AppError, errorCodes } = require('../../common/errors');

/**
 * Persists an AI pedagogical explanation linked to a SolverRun.
 * @param {Object} data
 * @param {string|null} [data.solverRunId]
 * @param {string} [data.focusMode='steps']
 * @param {string} data.promptHash - Cache key for the scoped payload and focus mode
 * @param {string} data.responseText - Generated markdown explanation text
 * @param {Date|null} [data.expiresAt] - Optional TTL expiration date
 * @returns {Promise<{ id: string }>}
 */
async function create(data) {
  try {
    const explanation = await prisma.aiExplanation.create({
      data: {
        solverRunId: data.solverRunId || null,
        userId: data.userId || null,
        focusMode: data.focusMode || 'steps',
        promptHash: data.promptHash,
        responseText: data.responseText,
        expiresAt: data.expiresAt || null,
      },
      select: { id: true },
    });

    return explanation;
  } catch (error) {
    logger.error({ err: error, solverRunId: data.solverRunId }, 'Failed to persist AI explanation in database');
    throw new AppError(
      'Failed to persist AI explanation',
      500,
      errorCodes.DATABASE_ERROR
    );
  }
}

/**
 * Looks up a cached AI explanation by its promptHash.
 * Only returns non-expired cache entries.
 * @param {string} promptHash
 * @returns {Promise<{ responseText: string }|null>}
 */
async function findByPromptHash(promptHash) {
  try {
    const now = new Date();

    return await prisma.aiExplanation.findFirst({
      where: {
        promptHash,
        OR: [
          { expiresAt: null },
          { expiresAt: { gt: now } },
        ],
      },
      select: { responseText: true },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
    });
  } catch (error) {
    logger.error({ err: error, promptHash }, 'Failed to query cached AI explanation in database');
    throw new AppError(
      'Failed to query cached AI explanation',
      500,
      errorCodes.DATABASE_ERROR
    );
  }
}

async function deleteExpiredCacheBatch(now = new Date()) {
  return prisma.$executeRaw`
    WITH expired AS MATERIALIZED (
      SELECT id FROM ai_explanations
      WHERE solver_run_id IS NULL AND expires_at <= ${now}
      ORDER BY expires_at, id
      LIMIT 500
      FOR UPDATE SKIP LOCKED
    )
    DELETE FROM ai_explanations
    USING expired
    WHERE ai_explanations.id = expired.id
  `;
}

module.exports = {
  create,
  findByPromptHash,
  deleteExpiredCacheBatch,
};
