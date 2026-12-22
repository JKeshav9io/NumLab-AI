'use strict';

const { randomUUID } = require('node:crypto');
const { prisma } = require('../../db');
const { generateAccessToken, generateRefreshToken, refreshTokenExpiresAt, hashToken } = require('../../modules/auth/token');

async function createTestSession(userId) {
  const sessionId = randomUUID();
  const refreshToken = generateRefreshToken(userId);
  await prisma.refreshToken.create({
    data: {
      userId, sessionId, tokenHash: hashToken(refreshToken),
      expiresAt: refreshTokenExpiresAt(refreshToken),
    },
  });
  return { accessToken: generateAccessToken(userId, sessionId), refreshToken, sessionId };
}

module.exports = { createTestSession };
