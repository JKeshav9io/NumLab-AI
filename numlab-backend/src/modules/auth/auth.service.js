'use strict';

const { randomUUID } = require('node:crypto');
const { checkRefreshQuota } = require('../../common/middleware/rateLimiter');

const { prisma } = require('../../db');
const userRepository = require('../../db/repositories/userRepository');
const refreshTokenRepository = require('../../db/repositories/refreshTokenRepository');
const { hashPassword, verifyPassword } = require('./password');
const {
  generateAccessToken,
  generateRefreshToken,
  verifyToken,
  hashToken,
  refreshTokenExpiresAt,
  ACCESS_TOKEN_EXPIRY_SECONDS,
} = require('./token');
const { AppError, errorCodes } = require('../../common/errors');
const logger = require('../../config/logger');

/**
 * Registers a new user and issues their initial token pair.
 * @param {string} email
 * @param {string} password
 * @returns {Promise<{ user: Object, tokens: Object }>}
 */
async function register(email, password) {
  const normalizedEmail = email.toLowerCase().trim();

  const passwordHash = await hashPassword(password);

  const { user, tokens } = await prisma.$transaction(async (tx) => {
    // The unique email constraint resolves concurrent registration attempts.
    const user = await userRepository.createUser({ email: normalizedEmail, passwordHash }, tx);
    const tokens = await issueTokenPair(user.id, tx);
    return { user, tokens };
  });

  logger.info({ userId: user.id }, 'User registered successfully');

  return {
    user: sanitizeUser(user),
    tokens,
  };
}

// Constant dummy bcrypt hash (cost factor 12) used to equalize execution timing
// and prevent user enumeration side-channel attacks when a user is not found.
const DUMMY_BCRYPT_HASH = '$2b$12$e8uq5e.K3w6qTz4nOqW5Ie6jN6k9I3R1X8m7fF.fV0e5yJ6kL9a2';

/**
 * Authenticates a user by email and password and issues a new token pair.
 * @param {string} email
 * @param {string} password
 * @returns {Promise<{ user: Object, tokens: Object }>}
 */
async function login(email, password) {
  const normalizedEmail = email.toLowerCase().trim();
  const user = await userRepository.findByEmail(normalizedEmail);

  if (!user) {
    // Perform dummy bcrypt comparison to ensure non-existent users incur the same
    // CPU processing time as existing users, eliminating the timing side-channel.
    await verifyPassword(password, DUMMY_BCRYPT_HASH);
    throw new AppError(
      'Invalid email or password',
      401,
      errorCodes.INVALID_CREDENTIALS
    );
  }

  const isPasswordValid = await verifyPassword(password, user.passwordHash);
  if (!isPasswordValid) {
    throw new AppError(
      'Invalid email or password',
      401,
      errorCodes.INVALID_CREDENTIALS
    );
  }

  const tokens = await prisma.$transaction(async (tx) => {
    const updated = await tx.user.updateMany({
      where: { id: user.id, deletedAt: null },
      data: { lastLoginAt: new Date() },
    });
    if (!updated.count) {
      throw new AppError('Invalid email or password', 401, errorCodes.INVALID_CREDENTIALS);
    }
    return issueTokenPair(user.id, tx);
  });

  logger.info({ userId: user.id }, 'User logged in successfully');

  return {
    user: sanitizeUser(user),
    tokens,
  };
}

/**
 * Validates a refresh token, performs single-use rotation, and issues a fresh token pair.
 * @param {string} rawRefreshToken
 * @returns {Promise<{ tokens: Object }>}
 */
async function refresh(rawRefreshToken, requestId) {
  // Verify token format and signature
  const decoded = verifyToken(rawRefreshToken, 'refresh');
  checkRefreshQuota(decoded.sub);
  const tokenHash = hashToken(rawRefreshToken);

  const tokens = await prisma.$transaction(async (tx) => {
    if (!await refreshTokenRepository.lockActiveUser(decoded.sub, tx)) throw revokedRefreshToken();
    // Legacy rows can outlive their signed JWT. Recheck after waiting on the lock.
    if (Date.now() >= decoded.exp * 1000) {
      throw new AppError('Authentication token has expired', 401, errorCodes.TOKEN_EXPIRED);
    }

    const lookupStarted = Date.now();
    const storedToken = await refreshTokenRepository.findByTokenHash(tokenHash, tx)
      .finally(() => logger.info({ requestId, operation: 'refresh.lookup', elapsedMs: Date.now() - lookupStarted }, 'DB timing'));
    if (!storedToken) throw revokedRefreshToken();

    // A concurrent rotation must not consume the same token twice.
    const revokeStarted = Date.now();
    const revokedCount = await refreshTokenRepository.revokeToken(tokenHash, tx)
      .finally(() => logger.info({ requestId, operation: 'refresh.revoke', elapsedMs: Date.now() - revokeStarted }, 'DB timing'));
    if (!revokedCount) throw revokedRefreshToken();
    return issueTokenPair(decoded.sub, tx, requestId, storedToken.sessionId);
  });

  logger.info({ userId: decoded.sub }, 'Refresh token rotated successfully');

  return {
    tokens,
  };
}

function revokedRefreshToken() {
  return new AppError('Refresh token is invalid or has been revoked', 401, errorCodes.TOKEN_REVOKED);
}

/**
 * Revokes a specific refresh token (logging out current session).
 * @param {string} rawRefreshToken
 * @returns {Promise<{ message: string }>}
 */
async function logout(rawRefreshToken) {
  const result = { message: 'Logged out successfully' };
  let decoded;
  try {
    decoded = verifyToken(rawRefreshToken, 'refresh');
  } catch (error) {
    if (error.statusCode === 401) return result;
    throw error;
  }
  await prisma.$transaction(async (tx) => {
    if (!await refreshTokenRepository.lockActiveUser(decoded.sub, tx)) return;

    const tokenHash = hashToken(rawRefreshToken);
    const token = await refreshTokenRepository.findSessionForLogout(decoded.sub, tokenHash, tx);
    if (token) await refreshTokenRepository.revokeAllForUser(decoded.sub, tx, token.sessionId);
  });
  return result;
}

/**
 * Revokes all refresh tokens for a user across all devices.
 * @param {string} userId
 * @returns {Promise<{ message: string }>}
 */
async function logoutAllDevices(userId) {
  await prisma.$transaction(async (tx) => {
    if (await refreshTokenRepository.lockActiveUser(userId, tx)) {
      await refreshTokenRepository.revokeAllForUser(userId, tx);
    }
  });
  logger.info({ userId }, 'All refresh tokens revoked for user');

  return { message: 'Logged out of all devices successfully' };
}

/**
 * Internal helper to generate and store a new token pair.
 * @param {string} userId
 * @returns {Promise<{ accessToken: string, refreshToken: string, expiresIn: number }>}
 */
async function issueTokenPair(userId, client, requestId, sessionId = randomUUID()) {
  const accessToken = generateAccessToken(userId, sessionId);
  const refreshToken = generateRefreshToken(userId);
  const tokenHash = hashToken(refreshToken);
  const expiresAt = refreshTokenExpiresAt(refreshToken);

  // Persist refresh token hash in DB
  const insertStarted = Date.now();
  await refreshTokenRepository.create({
    userId,
    sessionId,
    tokenHash,
    expiresAt,
  }, client).finally(() => {
    if (requestId) logger.info({ requestId, operation: 'refresh.insert', elapsedMs: Date.now() - insertStarted }, 'DB timing');
  });

  return {
    accessToken,
    refreshToken,
    expiresIn: ACCESS_TOKEN_EXPIRY_SECONDS,
  };
}

/**
 * Strips passwordHash and internal fields before returning user data.
 * @param {Object} user
 * @returns {Object}
 */
function sanitizeUser(user) {
  return {
    id: user.id,
    email: user.email,
    name: user.name?.trim() || user.email.split('@')[0],
    emailVerified: user.emailVerified,
    createdAt: user.createdAt,
    lastLoginAt: user.lastLoginAt,
  };
}

module.exports = {
  register,
  login,
  refresh,
  logout,
  logoutAllDevices,
  sanitizeUser,
};
