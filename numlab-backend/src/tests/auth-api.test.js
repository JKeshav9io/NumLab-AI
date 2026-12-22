'use strict';

const { prisma } = require('../db');
const { generateRefreshToken, generateAccessToken, hashToken } = require('../modules/auth/token');
const { randomUUID } = require('node:crypto');
const jwt = require('jsonwebtoken');
const env = require('../config/env');
const { createTestSession } = require('./helpers/authSession');

describe('Authentication API & Protected Routes', () => {
  test('refresh tokens issued in the same second have distinct IDs', () => {
    const clock = jest.spyOn(Date, 'now').mockReturnValue(1793880000000);
    try {
      const first = generateRefreshToken('same-user');
      const second = generateRefreshToken('same-user');
      expect(first === second).toBe(false);
    } finally {
      clock.mockRestore();
    }
  });
  let server;
  let baseUrl;
  const uniquePrefix = `auth_test_${Date.now()}`;
  const testEmail = `${uniquePrefix}@example.com`;
  const testPassword = 'Password123';
  let registeredUserId = null;
  let currentRefreshToken = null;
  let currentAccessToken = null;

  const authRequest = (path, { token, body, method = 'POST' } = {}) =>
    fetch(`${baseUrl}/api/v1${path}`, {
      method,
      headers: {
        ...(token && { Authorization: `Bearer ${token}` }),
        ...(body && { 'Content-Type': 'application/json' }),
      },
      body: body && JSON.stringify(body),
    });

  const expectDenied = async (response, code) => {
    expect(response.status).toBe(401);
    expect((await response.json()).error.code).toBe(code);
  };

  beforeAll(async () => {
    process.env.NODE_ENV = 'test';
    const createApp = require('../app');
    const app = createApp();
    server = app.listen(0);
    const { port } = server.address();
    baseUrl = `http://127.0.0.1:${port}`;
  });

  afterAll(async () => {
    // Clean up created test user and associated refresh tokens
    try {
      if (registeredUserId) {
        await prisma.refreshToken.deleteMany({
          where: { userId: registeredUserId },
        });
        await prisma.user.deleteMany({
          where: { id: registeredUserId },
        });
      }
    } finally {
      await new Promise((resolve) => server.close(resolve));
      await prisma.$disconnect();
    }
  });

  describe('POST /api/v1/auth/register', () => {
    test('failed initial token persistence rolls back registration', async () => {
      const repository = require('../db/repositories/refreshTokenRepository');
      const insert = jest.spyOn(repository, 'create').mockRejectedValueOnce(new Error('Simulated insert failure'));
      const email = `rollback_${testEmail}`;
      try {
        const response = await authRequest('/auth/register', { body: { email, password: testPassword } });
        expect(response.status).toBe(500);
        expect(await prisma.user.findUnique({ where: { email } })).toBeNull();
      } finally {
        insert.mockRestore();
        await prisma.user.deleteMany({ where: { email } });
      }
    });

    test('concurrent registration creates exactly one account and one session', async () => {
      const email = `concurrent_${testEmail}`;
      const register = () => authRequest('/auth/register', { body: { email, password: testPassword } });
      try {
        const results = await Promise.all([register(), register()]);
        expect(results.map(({ status }) => status).sort()).toEqual([201, 409]);
        const user = await prisma.user.findUnique({ where: { email }, include: { _count: { select: { refreshTokens: true } } } });
        expect(user._count.refreshTokens).toBe(1);
      } finally {
        await prisma.user.deleteMany({ where: { email } });
      }
    });

    test('registration rejects passwords beyond the bcrypt UTF-8 limit', async () => {
      const response = await authRequest('/auth/register', {
        body: { email: testEmail, password: `1${'🔑'.repeat(18)}` },
      });
      expect(response.status).toBe(400);
      expect((await response.json()).error.code).toBe('VALIDATION_ERROR');
    });

    test('login rejects input past bcrypt’s byte limit even when the first 72 bytes match', async () => {
      const { hashPassword } = require('../modules/auth/password');
      const password = '1'.padEnd(72, 'a');
      const user = await prisma.user.create({
        data: { email: `long_${testEmail}`, passwordHash: await hashPassword(password) },
      });
      try {
        await expectDenied(await authRequest('/auth/login', {
          body: { email: user.email, password: `${password}extra` },
        }), 'INVALID_CREDENTIALS');
      } finally {
        await prisma.user.delete({ where: { id: user.id } });
      }
    });

    test('auth and authenticated responses prevent shared caching, including errors', async () => {
      for (const [path, options] of [
        ['/auth/login', { method: 'POST' }],
        ['/auth/refresh', { method: 'POST' }],
        ['/users/me', {}],
        ['/reports/invalid', { method: 'POST' }],
        ['/solve/root/bisection', { method: 'POST', headers: { Authorization: 'Bearer invalid' } }],
      ]) {
        const response = await fetch(`${baseUrl}/api/v1${path}`, options);
        expect(response.status).toBeGreaterThanOrEqual(400);
        expect(response.headers.get('cache-control')).toBe('private, no-store');
        await response.arrayBuffer();
      }
    });

    test('successfully registers a new user and returns token pair', async () => {
      const response = await fetch(`${baseUrl}/api/v1/auth/register`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          email: testEmail,
          password: testPassword,
        }),
      });

      const body = await response.json();

      expect(response.status).toBe(201);
      expect(body.success).toBe(true);
      expect(body.data.user).toBeDefined();
      expect(body.data.user.id).toBeDefined();
      expect(body.data.user.email).toBe(testEmail);
      expect(body.data.user.passwordHash).toBeUndefined(); // Must never expose password hash
      expect(body.data.tokens.accessToken).toBeDefined();
      expect(body.data.tokens.refreshToken).toBeDefined();
      expect(body.data.tokens.expiresIn).toBe(900);

      registeredUserId = body.data.user.id;
      currentAccessToken = body.data.tokens.accessToken;
      currentRefreshToken = body.data.tokens.refreshToken;
    });

    test('rejects duplicate email with 409 CONFLICT', async () => {
      const response = await fetch(`${baseUrl}/api/v1/auth/register`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          email: testEmail,
          password: testPassword,
        }),
      });

      const body = await response.json();

      expect(response.status).toBe(409);
      expect(body.success).toBe(false);
      expect(body.error.code).toBe('CONFLICT');
    });

    test.each([
      ['password too short (< 8 chars)', { email: `short_${Date.now()}@test.com`, password: 'Pass1' }],
      ['password missing number', { email: `nonum_${Date.now()}@test.com`, password: 'PasswordOnly' }],
      ['invalid email format', { email: 'not-an-email', password: 'Password123' }],
    ])('validates registration input: %s', async (_name, requestBody) => {
      const response = await fetch(`${baseUrl}/api/v1/auth/register`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(requestBody),
      });

      const body = await response.json();

      expect(response.status).toBe(400);
      expect(body.success).toBe(false);
      expect(body.error.code).toBe('VALIDATION_ERROR');
    });
  });

  describe('POST /api/v1/auth/login', () => {
    test('successfully authenticates with valid credentials', async () => {
      const response = await fetch(`${baseUrl}/api/v1/auth/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          email: testEmail,
          password: testPassword,
        }),
      });

      const body = await response.json();

      expect(response.status).toBe(200);
      expect(body.success).toBe(true);
      expect(body.data.user.email).toBe(testEmail);
      expect(body.data.tokens.accessToken).toBeDefined();
      expect(body.data.tokens.refreshToken).toBeDefined();

      currentAccessToken = body.data.tokens.accessToken;
      currentRefreshToken = body.data.tokens.refreshToken;
    });

    test('rejects wrong password with generic INVALID_CREDENTIALS', async () => {
      const response = await fetch(`${baseUrl}/api/v1/auth/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          email: testEmail,
          password: 'WrongPassword999',
        }),
      });

      const body = await response.json();

      expect(response.status).toBe(401);
      expect(body.success).toBe(false);
      expect(body.error.code).toBe('INVALID_CREDENTIALS');
      expect(body.error.message).toBe('Invalid email or password');
    });

    test('rejects non-existent email with identical generic INVALID_CREDENTIALS', async () => {
      const response = await fetch(`${baseUrl}/api/v1/auth/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          email: `nonexistent_${Date.now()}@example.com`,
          password: 'Password123',
        }),
      });

      const body = await response.json();

      expect(response.status).toBe(401);
      expect(body.success).toBe(false);
      expect(body.error.code).toBe('INVALID_CREDENTIALS');
      expect(body.error.message).toBe('Invalid email or password');
    });
  });

  describe('POST /api/v1/auth/refresh (Token Rotation)', () => {
    test('nondefault refresh lifetime is identical in the JWT and PostgreSQL', async () => {
      const ttl = jest.replaceProperty(env, 'JWT_REFRESH_TTL_SECONDS', 120);
      try {
        const response = await authRequest('/auth/refresh', { body: { refreshToken: currentRefreshToken } });
        expect(response.status).toBe(200);
        const { data: { tokens } } = await response.json();
        currentRefreshToken = tokens.refreshToken;
        currentAccessToken = tokens.accessToken;
        const claims = jwt.decode(tokens.refreshToken);
        const stored = await prisma.refreshToken.findUnique({ where: { tokenHash: hashToken(tokens.refreshToken) } });
        expect(claims.exp - claims.iat).toBe(120);
        expect(stored.expiresAt.getTime()).toBe(claims.exp * 1000);
      } finally {
        ttl.restore();
      }
    });

    test('failed replacement insert rolls back the old token revocation', async () => {
      const repository = require('../db/repositories/refreshTokenRepository');
      const { hashToken } = require('../modules/auth/token');
      const { AppError, errorCodes } = require('../common/errors');
      const insert = jest.spyOn(repository, 'create').mockRejectedValueOnce(
        new AppError('Failed to persist refresh token', 500, errorCodes.DATABASE_ERROR)
      );
      try {
        const response = await fetch(`${baseUrl}/api/v1/auth/refresh`, {
          method: 'POST', headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ refreshToken: currentRefreshToken }),
        });
        expect(response.status).toBe(500);
        const stored = await prisma.refreshToken.findUnique({
          where: { tokenHash: hashToken(currentRefreshToken) },
        });
        expect(stored.revokedAt).toBeNull();
      } finally {
        insert.mockRestore();
      }
    });
    test('rotates refresh token and returns new token pair', async () => {
      const oldRefreshToken = currentRefreshToken;

      const response = await fetch(`${baseUrl}/api/v1/auth/refresh`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          refreshToken: oldRefreshToken,
        }),
      });

      const body = await response.json();

      expect(response.status).toBe(200);
      expect(body.success).toBe(true);
      expect(body.data.tokens.accessToken).toBeDefined();
      expect(body.data.tokens.refreshToken).toBeDefined();
      expect(body.data.tokens.refreshToken).not.toBe(oldRefreshToken); // Must be a new token

      currentAccessToken = body.data.tokens.accessToken;
      currentRefreshToken = body.data.tokens.refreshToken;

      // Re-using the OLD refresh token must now be rejected (single-use rotation protection)
      const reuseResponse = await fetch(`${baseUrl}/api/v1/auth/refresh`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          refreshToken: oldRefreshToken,
        }),
      });

      const reuseBody = await reuseResponse.json();
      expect(reuseResponse.status).toBe(401);
      expect(reuseBody.error.code).toBe('TOKEN_REVOKED');
    });

    test('rejects invalid or malformed refresh token', async () => {
      const response = await fetch(`${baseUrl}/api/v1/auth/refresh`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          refreshToken: 'invalid.jwt.token',
        }),
      });

      const body = await response.json();

      expect(response.status).toBe(401);
      expect(body.success).toBe(false);
      expect(body.error.code).toBe('INVALID_TOKEN');
    });

    test('regression: concurrent refresh calls with the same token result in exactly one success and one TOKEN_REVOKED', async () => {
      // 1. Log in to get a fresh active token pair
      const loginRes = await fetch(`${baseUrl}/api/v1/auth/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          email: testEmail,
          password: testPassword,
        }),
      });
      const loginBody = await loginRes.json();
      const tokenToRace = loginBody.data.tokens.refreshToken;

      // 2. Dispatch two simultaneous refresh requests using the exact same refresh token
      const [res1, res2] = await Promise.all([
        fetch(`${baseUrl}/api/v1/auth/refresh`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ refreshToken: tokenToRace }),
        }),
        fetch(`${baseUrl}/api/v1/auth/refresh`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ refreshToken: tokenToRace }),
        }),
      ]);

      const [body1, body2] = await Promise.all([res1.json(), res2.json()]);

      const statuses = [res1.status, res2.status].sort();
      // Exactly ONE must succeed (200) and ONE must fail with 401
      expect(statuses).toEqual([200, 401]);

      const successfulBody = res1.status === 200 ? body1 : body2;
      const failedBody = res1.status === 401 ? body1 : body2;

      expect(successfulBody.success).toBe(true);
      expect(successfulBody.data.tokens.accessToken).toBeDefined();
      expect(successfulBody.data.tokens.refreshToken).toBeDefined();

      expect(failedBody.success).toBe(false);
      expect(failedBody.error.code).toBe('TOKEN_REVOKED');
      expect(failedBody.error.message).toContain('revoked');
    });
  });

  describe('Protected Routes & Authorization Middleware', () => {
    test('invalid, expired and mismatched JWT claims are rejected before private handlers', async () => {
      const { sessionId } = await createTestSession(registeredUserId);
      const payload = { sub: registeredUserId, sid: sessionId, type: 'access' };
      const sign = (claims, options) => jwt.sign(claims, env.JWT_SECRET, { issuer: 'numlab-backend', ...options });
      for (const [token, code] of [
        [sign(payload, {}), 'INVALID_TOKEN'],
        [sign(payload, { expiresIn: 60, algorithm: 'HS384' }), 'INVALID_TOKEN'],
        [sign({ ...payload, sub: 'invalid' }, { expiresIn: 60 }), 'INVALID_TOKEN'],
        [sign(payload, { expiresIn: -1 }), 'TOKEN_EXPIRED'],
        [generateAccessToken(randomUUID(), sessionId), 'TOKEN_REVOKED'],
      ]) {
        await expectDenied(await authRequest('/users/me', { token, method: 'GET' }), code);
      }
    });

    test('a session past its stored expiration cannot access private routes or refresh', async () => {
      const { accessToken, refreshToken, sessionId } = await createTestSession(registeredUserId);
      await prisma.refreshToken.updateMany({
        where: { sessionId }, data: { expiresAt: new Date(Date.now() - 1000) },
      });
      await expectDenied(await authRequest('/users/me/history', { token: accessToken, method: 'GET' }), 'TOKEN_REVOKED');
      await expectDenied(await authRequest('/auth/refresh', { body: { refreshToken } }), 'TOKEN_REVOKED');
    });

    test.each([
      ['PATCH', '/users/me', { name: 'Unauthorized' }],
      ['GET', '/users/me/history', undefined],
      ['GET', `/users/me/history/${randomUUID()}`, undefined],
      ['POST', `/reports/${randomUUID()}`, undefined],
      ['POST', '/auth/logout-all', undefined],
    ])('%s %s requires a bearer session', async (method, path, body) => {
      await expectDenied(await authRequest(path, { method, body }), 'UNAUTHORIZED');
    });

    test('GET /api/v1/users/me returns authenticated user profile with valid Bearer token', async () => {
      const response = await fetch(`${baseUrl}/api/v1/users/me`, {
        headers: {
          Authorization: `Bearer ${currentAccessToken}`,
        },
      });

      const body = await response.json();

      expect(response.status).toBe(200);
      expect(body.success).toBe(true);
      expect(body.data.id).toBe(registeredUserId);
      expect(body.data.email).toBe(testEmail);
      expect(body.data.passwordHash).toBeUndefined();
    });

    test('GET /api/v1/users/me rejects request without Authorization header with 401', async () => {
      const response = await fetch(`${baseUrl}/api/v1/users/me`);
      const body = await response.json();

      expect(response.status).toBe(401);
      expect(body.success).toBe(false);
      expect(body.error.code).toBe('UNAUTHORIZED');
    });

    test('GET /api/v1/users/me rejects refresh token used as access token with 401 INVALID_TOKEN', async () => {
      const response = await fetch(`${baseUrl}/api/v1/users/me`, {
        headers: {
          Authorization: `Bearer ${currentRefreshToken}`,
        },
      });

      const body = await response.json();

      expect(response.status).toBe(401);
      expect(body.error.code).toBe('INVALID_TOKEN');
    });
  });

  describe('POST /api/v1/auth/logout & /api/v1/auth/logout-all', () => {
    test('logout using the previous refresh token revokes its rotated session only', async () => {
      const session = await createTestSession(registeredUserId);
      const independent = await createTestSession(registeredUserId);
      const refreshed = await authRequest('/auth/refresh', { body: { refreshToken: session.refreshToken } });
      expect(refreshed.status).toBe(200);
      const { data: { tokens } } = await refreshed.json();
      const logout = await authRequest('/auth/logout', { body: { refreshToken: session.refreshToken } });
      expect(logout.status).toBe(200);
      await expectDenied(await authRequest('/users/me', { token: session.accessToken, method: 'GET' }), 'TOKEN_REVOKED');
      await expectDenied(await authRequest('/users/me', { token: tokens.accessToken, method: 'GET' }), 'TOKEN_REVOKED');
      await expectDenied(await authRequest('/auth/refresh', { body: { refreshToken: tokens.refreshToken } }), 'TOKEN_REVOKED');
      expect((await authRequest('/users/me', { token: independent.accessToken, method: 'GET' })).status).toBe(200);
    });

    test.each(['/auth/logout', '/auth/logout-all'])('%s leaves no surviving concurrent rotation', async (path) => {
      const session = await createTestSession(registeredUserId);
      const [refreshed, logout] = await Promise.all([
        authRequest('/auth/refresh', { body: { refreshToken: session.refreshToken } }),
        authRequest(path, path.endsWith('-all')
          ? { token: session.accessToken }
          : { body: { refreshToken: session.refreshToken } }),
      ]);
      expect(logout.status).toBe(200);
      if (refreshed.status === 200) {
        const { data: { tokens } } = await refreshed.json();
        await expectDenied(await authRequest('/users/me', { token: tokens.accessToken, method: 'GET' }), 'TOKEN_REVOKED');
      } else {
        await expectDenied(refreshed, 'TOKEN_REVOKED');
      }
      expect(await prisma.refreshToken.count({ where: { sessionId: session.sessionId, revokedAt: null } })).toBe(0);
    });

    test('POST /api/v1/auth/logout revokes specific refresh token', async () => {
      const { accessToken, refreshToken } = await createTestSession(registeredUserId);
      const response = await fetch(`${baseUrl}/api/v1/auth/logout`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          refreshToken,
        }),
      });

      const body = await response.json();
      expect(response.status).toBe(200);
      expect(body.success).toBe(true);

      // Refreshing with logged-out token should fail
      const refreshResponse = await fetch(`${baseUrl}/api/v1/auth/refresh`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          refreshToken,
        }),
      });

      expect(refreshResponse.status).toBe(401);
      await expectDenied(await authRequest('/users/me', { token: accessToken, method: 'GET' }), 'TOKEN_REVOKED');
    });

    test('POST /api/v1/auth/logout-all revokes all sessions for user', async () => {
      const secondDevice = await createTestSession(registeredUserId);
      // 1. Log in again to get active tokens
      const loginRes = await fetch(`${baseUrl}/api/v1/auth/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          email: testEmail,
          password: testPassword,
        }),
      });
      const loginBody = await loginRes.json();
      const newAccess = loginBody.data.tokens.accessToken;
      const newRefresh = loginBody.data.tokens.refreshToken;

      // 2. Call logout-all
      const logoutAllRes = await fetch(`${baseUrl}/api/v1/auth/logout-all`, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${newAccess}`,
        },
      });

      const logoutAllBody = await logoutAllRes.json();
      expect(logoutAllRes.status).toBe(200);
      expect(logoutAllBody.success).toBe(true);

      // 3. Refresh should fail
      const refreshRes = await fetch(`${baseUrl}/api/v1/auth/refresh`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          refreshToken: newRefresh,
        }),
      });
      expect(refreshRes.status).toBe(401);
      await expectDenied(await authRequest('/users/me', { token: secondDevice.accessToken, method: 'GET' }), 'TOKEN_REVOKED');
    });
  });

  describe('Public Solver Endpoints (Must Remain Unauthenticated)', () => {
    test('POST /api/v1/solve/root/bisection operates without Authorization header', async () => {
      const response = await fetch(`${baseUrl}/api/v1/solve/root/bisection`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          equation: 'x^2 - 4',
          lowerBound: 0,
          upperBound: 3,
        }),
      });

      const body = await response.json();

      expect(response.status).toBe(200);
      expect(body.success).toBe(true);
      expect(body.data.finalAnswer.root).toBeCloseTo(2, 4);
    });
  });
});
