'use strict';

const { verifyToken } = require('../../modules/auth/token');
const refreshTokenRepository = require('../../db/repositories/refreshTokenRepository');
const { AppError, errorCodes } = require('../errors');
const asyncHandler = require('../utils/asyncHandler');

/**
 * Express middleware to authenticate requests via Bearer JWT token.
 * Attaches decoded user identity `req.user = { id }` to the request.
 */
async function authenticate(req, res, next) {
  const authHeader = req.headers.authorization;

  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return next(
      new AppError(
        'Authentication required. Please provide a Bearer access token.',
        401,
        errorCodes.UNAUTHORIZED
      )
    );
  }

  const token = authHeader.substring(7).trim();
  if (!token) {
    return next(
      new AppError(
        'Authentication token is empty',
        401,
        errorCodes.UNAUTHORIZED
      )
    );
  }

  try {
    const payload = verifyToken(token, 'access');
    if (!payload.sid) {
      // An existing client can upgrade a pre-migration access JWT via refresh.
      throw new AppError('Authentication token must be refreshed', 401, errorCodes.TOKEN_EXPIRED);
    }
    if (!await refreshTokenRepository.hasActiveSession(payload.sub, payload.sid)) {
      throw new AppError('Session has expired or been revoked', 401, errorCodes.TOKEN_REVOKED);
    }
    if (res.destroyed) return;
    req.user = {
      id: payload.sub,
    };

    return next();
  } catch (error) {
    return next(error);
  }
}

module.exports = asyncHandler(authenticate);
