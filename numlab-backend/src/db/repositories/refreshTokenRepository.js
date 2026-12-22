'use strict';

const { prisma } = require('../index');
const logger = require('../../config/logger');
const { AppError, errorCodes } = require('../../common/errors');

/**
 * Stores a hashed refresh token in the database.
 * @param {Object} data
 * @param {string} data.userId - User UUID
 * @param {string} data.tokenHash - SHA-256 hash of the refresh token
 * @param {Date} data.expiresAt - Expiration timestamp
 * @returns {Promise<Object>} Created RefreshToken record
 */
async function create(data, client = prisma) {
  try {
    return await client.refreshToken.create({
      data: {
        userId: data.userId,
        sessionId: data.sessionId,
        tokenHash: data.tokenHash,
        expiresAt: data.expiresAt,
      },
      select: { id: true },
    });
  } catch (error) {
    logger.error({ err: error, userId: data.userId }, 'Failed to persist refresh token in database');
    throw new AppError(
      'Failed to persist refresh token',
      500,
      errorCodes.DATABASE_ERROR
    );
  }
}

/**
 * Finds an active, unrevoked, non-expired refresh token by its SHA-256 hash.
 * Excludes deleted users.
 * @param {string} tokenHash
 * @returns {Promise<Object|null>}
 */
async function findByTokenHash(tokenHash, client = prisma) {
  try {
    const now = new Date();

    return await client.refreshToken.findFirst({
      where: {
        tokenHash,
        revokedAt: null,
        expiresAt: { gt: now },
        user: {
          deletedAt: null,
        },
      },
      select: { sessionId: true },
    });
  } catch (error) {
    logger.error({ err: error }, 'Failed to query refresh token by hash in database');
    throw new AppError(
      'Failed to query refresh token by hash',
      500,
      errorCodes.DATABASE_ERROR
    );
  }
}

/**
 * Revokes a single refresh token by its SHA-256 hash.
 * @param {string} tokenHash
 * @returns {Promise<number>} Count of revoked tokens (0 or 1)
 */
async function revokeToken(tokenHash, client = prisma) {
  try {
    const result = await client.refreshToken.updateMany({
      where: {
        tokenHash,
        revokedAt: null,
        expiresAt: { gt: new Date() },
      },
      data: {
        revokedAt: new Date(),
      },
    });

    return result.count;
  } catch (error) {
    logger.error({ err: error }, 'Failed to revoke refresh token in database');
    throw new AppError(
      'Failed to revoke refresh token',
      500,
      errorCodes.DATABASE_ERROR
    );
  }
}

/**
 * Revokes all active refresh tokens for a user (e.g. "log out all devices").
 * @param {string} userId
 * @returns {Promise<number>} Count of revoked tokens
 */
async function revokeAllForUser(userId, client, sessionId) {
  try {
    const result = await client.refreshToken.updateMany({
      where: {
        userId,
        ...(sessionId ? { sessionId } : {}),
        revokedAt: null,
      },
      data: {
        revokedAt: new Date(),
      },
    });

    return result.count;
  } catch (error) {
    logger.error({ err: error, userId }, 'Failed to revoke all user refresh tokens in database');
    throw new AppError(
      'Failed to revoke all user refresh tokens',
      500,
      errorCodes.DATABASE_ERROR
    );
  }
}

// Every rotation and logout takes this lock before reading or changing the
// token rows, so a replacement cannot escape a concurrent revocation.
async function lockActiveUser(userId, client) {
  const [user] = await client.$queryRaw`
    SELECT id FROM users WHERE id = ${userId}::uuid AND deleted_at IS NULL FOR UPDATE
  `;
  return Boolean(user);
}

async function hasActiveSession(userId, sessionId) {
  const token = await prisma.refreshToken.findFirst({
    where: { userId, sessionId, revokedAt: null, expiresAt: { gt: new Date() }, user: { deletedAt: null } },
    select: { id: true },
  });
  return Boolean(token);
}

async function findSessionForLogout(userId, tokenHash, client) {
  return client.refreshToken.findUnique({
    where: { tokenHash, userId, expiresAt: { gt: new Date() } },
    select: { sessionId: true },
  });
}

/**
 * Deletes a bounded batch of refresh tokens past their stored expiration.
 * @param {Date} [now=new Date()]
 * @returns {Promise<number>} Count of deleted records
 */
async function deleteExpired(now = new Date()) {
  try {
    return await prisma.$executeRaw`
      WITH expired AS MATERIALIZED (
        SELECT id FROM refresh_tokens
        WHERE expires_at <= ${now}
        ORDER BY expires_at
        LIMIT 500
        FOR UPDATE SKIP LOCKED
      )
      DELETE FROM refresh_tokens
      USING expired
      WHERE refresh_tokens.id = expired.id
    `;
  } catch (error) {
    logger.error({ err: error }, 'Failed to delete expired refresh tokens in database');
    throw new AppError(
      'Failed to clean up expired refresh tokens',
      500,
      errorCodes.DATABASE_ERROR
    );
  }
}

module.exports = {
  create,
  findByTokenHash,
  revokeToken,
  revokeAllForUser,
  lockActiveUser,
  hasActiveSession,
  findSessionForLogout,
  deleteExpired,
};
