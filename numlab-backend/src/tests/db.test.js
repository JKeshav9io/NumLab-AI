'use strict';

const { randomUUID } = require('node:crypto');
const { prisma, healthCheck } = require('../db');
const userRepository = require('../db/repositories/userRepository');
const solverRunRepository = require('../db/repositories/solverRunRepository');
const aiExplanationRepository = require('../db/repositories/aiExplanationRepository');

describe('Phase 3 query contracts', () => {
  afterEach(() => jest.restoreAllMocks());

  test('solver persistence builds a bounded summary and returns only its metadata', async () => {
    const insert = jest.spyOn(prisma.solverRun, 'create').mockResolvedValue({ id: 'run' });
    await solverRunRepository.create({
      method: 'root/bisection', inputPayload: { equation: 'x'.repeat(500) },
      outputPayload: { method: 'Bisection', status: 'converged', graphData: [1, 2, 3] },
    });
    expect(insert.mock.calls[0][0].data.summaryPayload).toEqual({
      method: 'Bisection', status: 'converged', equation: 'x'.repeat(120),
    });
    expect(insert.mock.calls[0][0].select).toEqual({
      id: true, createdAt: true,
    });
  });

  test('refresh lookup excludes the unused user data but still checks active users', async () => {
    const lookup = jest.spyOn(prisma.refreshToken, 'findFirst').mockResolvedValue(null);
    await require('../db/repositories/refreshTokenRepository').findByTokenHash('hash');
    expect(lookup.mock.calls[0][0]).not.toHaveProperty('include');
    expect(lookup.mock.calls[0][0].where.user).toEqual({ deletedAt: null });
  });

  test('refresh and history emit only four small request-correlated DB timings', async () => {
    const repository = require('../db/repositories/refreshTokenRepository');
    const logger = require('../config/logger');
    const { generateRefreshToken } = require('../modules/auth/token');
    const info = jest.spyOn(logger, 'info').mockImplementation(() => {});
    jest.spyOn(repository, 'lockActiveUser').mockResolvedValue(true);
    jest.spyOn(repository, 'findByTokenHash').mockResolvedValue({ sessionId: randomUUID() });
    jest.spyOn(repository, 'revokeToken').mockResolvedValue(1);
    jest.spyOn(repository, 'create').mockResolvedValue({ id: 'new-token' });
    jest.spyOn(prisma, '$transaction').mockImplementation((fn) => fn(prisma));
    jest.spyOn(prisma, '$queryRaw').mockResolvedValue([{ id: null, total: 0n }]);
    await require('../modules/auth/auth.service').refresh(generateRefreshToken(randomUUID()), 'request-123');
    await solverRunRepository.findByUserId('user', { requestId: 'request-123' });
    const timings = info.mock.calls.filter(([, message]) => message === 'DB timing').map(([data]) => data);
    expect(timings.map((entry) => entry.operation).sort()).toEqual([
      'history.list', 'refresh.insert', 'refresh.lookup', 'refresh.revoke',
    ]);
    for (const timing of timings) {
      expect(timing).toEqual({ requestId: 'request-123', operation: expect.any(String), elapsedMs: expect.any(Number) });
      expect(timing.elapsedMs).toBeGreaterThanOrEqual(0);
    }
  });
});

describe('Database & Repository Layer Integration', () => {
  const testEmail = `test_${Date.now()}@example.com`;
  let testUserId = null;
  let testSolverRunId = null;
  let testExplanationId = null;
  const testPromptHash = `hash_${Date.now()}`;

  afterAll(async () => {
    // Clean up created test data
    try {
      if (testExplanationId) {
        await prisma.aiExplanation.deleteMany({
          where: { id: testExplanationId },
        });
      }
      if (testSolverRunId) {
        await prisma.solverRun.deleteMany({
          where: { id: testSolverRunId },
        });
      }
      if (testUserId) {
        await prisma.user.deleteMany({
          where: { id: testUserId },
        });
      }
    } finally {
      await prisma.$disconnect();
    }
  });

  test('healthCheck returns healthy status when database is reachable', async () => {
    const health = await healthCheck();
    expect(health.status).toBe('healthy');
    expect(health.database).toBe('connected');
  });

  test('userRepository creates, queries, and soft-deletes a user', async () => {
    // 1. Create User
    const user = await userRepository.createUser({
      email: testEmail,
      passwordHash: 'dummy_hashed_password_for_testing',
    });

    expect(user).toBeDefined();
    expect(user.id).toBeDefined();
    expect(user.email).toBe(testEmail);
    expect(user.deletedAt).toBeNull();
    testUserId = user.id;

    // 2. Find by email
    const byEmail = await userRepository.findByEmail(testEmail);
    expect(byEmail).toBeDefined();
    expect(byEmail.id).toBe(testUserId);

    // 3. Find by ID
    const byId = await userRepository.findById(testUserId);
    expect(byId).toBeDefined();
    expect(byId.email).toBe(testEmail);

    // 4. Soft delete
    const deleted = await userRepository.softDeleteUser(testUserId);
    expect(deleted.deletedAt).not.toBeNull();

    // 5. Query after soft-delete should return null
    const afterDelete = await userRepository.findById(testUserId);
    expect(afterDelete).toBeNull();
  });

  test('solverRunRepository creates and queries solver run records', async () => {
    const run = await solverRunRepository.create({
      userId: testUserId,
      method: 'root/bisection',
      inputPayload: { equation: 'x^2 - 4', lowerBound: 0, upperBound: 3 },
      outputPayload: { status: 'converged', finalAnswer: { root: 2 } },
    });

    expect(run).toBeDefined();
    expect(run.id).toBeDefined();
    expect(Object.keys(run).sort()).toEqual(['createdAt', 'id']);
    testSolverRunId = run.id;

    const fetched = await solverRunRepository.findOwnedRun(run.id, testUserId);
    expect(fetched).toBeDefined();
    expect(fetched.id).toBe(run.id);
    expect(fetched.method).toBe('root/bisection');
    expect(fetched.inputPayload.equation).toBe('x^2 - 4');
    expect(fetched.aiExplanations).toEqual([]);

    const userRuns = await solverRunRepository.findByUserId(testUserId);
    expect(userRuns.total).toBeGreaterThanOrEqual(1);
    expect(userRuns.runs.some((r) => r.id === run.id)).toBe(true);
  });

  test('aiExplanationRepository creates and finds explanations by promptHash', async () => {
    const explanation = await aiExplanationRepository.create({
      solverRunId: testSolverRunId,
      focusMode: 'steps',
      promptHash: testPromptHash,
      responseText: 'The bisection method converged to the root 2 in 14 steps.',
      expiresAt: new Date(Date.now() + 86400000), // 24h in future
    });

    expect(explanation).toBeDefined();
    expect(explanation.id).toBeDefined();
    testExplanationId = explanation.id;

    const cached = await aiExplanationRepository.findByPromptHash(testPromptHash);
    expect(cached).toBeDefined();
    expect(cached).toEqual({ responseText: 'The bisection method converged to the root 2 in 14 steps.' });
  });

  test('history pages break identical creation timestamps by descending run ID', async () => {
    const ids = [require('crypto').randomUUID(), require('crypto').randomUUID()].sort();
    try {
      for (const id of ids) {
        await prisma.solverRun.create({ data: {
          id, userId: testUserId, method: 'root/bisection',
          inputPayload: {}, outputPayload: {}, createdAt: new Date('2100-01-01'),
        } });
      }
      const first = await solverRunRepository.findByUserId(testUserId, { limit: 1 });
      const next = await solverRunRepository.findByUserId(testUserId, { limit: 1, offset: 1 });
      expect([first.runs[0].id, next.runs[0].id]).toEqual([...ids].reverse());
      const beyond = await solverRunRepository.findByUserId(testUserId, { limit: 1, offset: 2147483648 });
      expect(beyond).toEqual({ runs: [], total: first.total });
    } finally {
      await prisma.solverRun.deleteMany({ where: { id: { in: ids } } });
    }
  });

  test('foreign keys reject orphan links and preserve the intended deletion behavior', async () => {
    const user = await userRepository.createUser({
      email: `${randomUUID()}@example.com`, passwordHash: 'fixture',
    });
    const run = await solverRunRepository.create({
      userId: user.id, method: 'root/bisection', inputPayload: {}, outputPayload: {},
    });
    const createExplanation = (solverRunId) => aiExplanationRepository.create({
      userId: user.id, solverRunId, promptHash: randomUUID(), responseText: 'fixture',
    });
    try {
      await expect(createExplanation(randomUUID())).rejects.toMatchObject({ code: 'DATABASE_ERROR' });
      const explanation = await createExplanation(run.id);
      const token = await prisma.refreshToken.create({
        data: { userId: user.id, tokenHash: randomUUID(), expiresAt: new Date('2099-01-01') },
      });
      await prisma.user.delete({ where: { id: user.id } });
      expect(await prisma.refreshToken.findUnique({ where: { id: token.id } })).toBeNull();
      expect(await prisma.solverRun.findUnique({ where: { id: run.id } })).toMatchObject({ userId: null });
      expect(await prisma.aiExplanation.findUnique({ where: { id: explanation.id } })).toMatchObject({
        userId: null, solverRunId: run.id,
      });
      await prisma.solverRun.delete({ where: { id: run.id } });
      expect(await prisma.aiExplanation.findUnique({ where: { id: explanation.id } })).toBeNull();
    } finally {
      await prisma.solverRun.deleteMany({ where: { id: run.id } });
      await prisma.user.deleteMany({ where: { id: user.id } });
    }
  });
});
