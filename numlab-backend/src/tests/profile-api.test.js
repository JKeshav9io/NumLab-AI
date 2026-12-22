'use strict';

const { prisma } = require('../db');
const { createTestSession } = require('./helpers/authSession');

describe('Authenticated profile name update', () => {
  let server, baseUrl, owner, other, token;
  const ids = [];
  beforeAll(async () => {
    process.env.NODE_ENV = 'test';
    server = require('../app')().listen(0);
    baseUrl = `http://127.0.0.1:${server.address().port}/api/v1/users/me`;
    for (let index = 0; index < 2; index += 1) {
      const user = await prisma.user.create({ data: {
        email: `profile_${Date.now()}_${index}@example.com`, passwordHash: 'test-only-unused',
      } });
      ids.push(user.id);
      if (index === 0) owner = user; else other = user;
    }
    ({ accessToken: token } = await createTestSession(owner.id));
  });
  afterAll(async () => {
    try { await prisma.user.deleteMany({ where: { id: { in: ids } } }); }
    finally { if (server) await new Promise(resolve => server.close(resolve)); await prisma.$disconnect(); }
  });
  const request = async (body, accessToken = token) => {
    const res = await fetch(baseUrl, { method: 'PATCH', headers: {
      'Content-Type': 'application/json', ...(accessToken ? { Authorization: `Bearer ${accessToken}` } : {}),
    }, body: JSON.stringify(body) });
    return { status: res.status, body: await res.json(), cache: res.headers.get('cache-control') };
  };

  test('additive migration retains legacy rows with nullable names and direct GET envelope', async () => {
    expect(owner.name).toBeNull();
    const res = await fetch(baseUrl, { headers: { Authorization: `Bearer ${token}` } });
    const body = await res.json();
    expect(res.status).toBe(200);
    expect(body.data.id).toBe(owner.id);
    expect(body.data.name).toBe(owner.email.split('@')[0]);
    expect(body.data.user).toBeUndefined();
  });
  test('persists only the authenticated owner name, preserves email and sanitizes output', async () => {
    const result = await request({ name: "  李 O'Neil  👩‍🔬  ", id: other.id, email: 'not@changed.com', passwordHash: 'not-changed' });
    expect(result.status).toBe(200);
    expect(result.cache).toBe('private, no-store');
    expect(result.body.data).toMatchObject({ id: owner.id, email: owner.email, name: "李 O'Neil  👩‍🔬" });
    expect(result.body.data.passwordHash).toBeUndefined();
    expect(result.body.meta.requestId).toBeDefined();
    expect((await prisma.user.findUnique({ where: { id: owner.id } })).name).toBe("李 O'Neil  👩‍🔬");
    expect((await prisma.user.findUnique({ where: { id: other.id } })).name).toBeNull();
    const refreshed = await fetch(baseUrl, { headers: { Authorization: `Bearer ${token}` } });
    expect((await refreshed.json()).data.name).toBe("李 O'Neil  👩‍🔬");
    const again = await request({ name: "李 O'Neil  👩‍🔬" });
    expect(again.body.data.name).toBe(result.body.data.name);
  });
  test.each(['', ' ', 123, null, 'x'.repeat(101)])('invalid name %p leaves saved data intact', async name => {
    const result = await request({ name });
    expect(result.status).toBe(400);
    expect(result.body.error.code).toBe('VALIDATION_ERROR');
    expect((await prisma.user.findUnique({ where: { id: owner.id } })).name).toBe("李 O'Neil  👩‍🔬");
  });
  test('requires authentication', async () => {
    expect((await request({ name: 'Unauthenticated' }, null)).status).toBe(401);
    expect((await request({ name: 'Invalid' }, 'invalid')).status).toBe(401);
  });
  test('a deleted account cannot update its name', async () => {
    const { accessToken } = await createTestSession(other.id);
    await prisma.user.update({ where: { id: other.id }, data: { deletedAt: new Date() } });
    const result = await request({ name: 'Deleted' }, accessToken);
    expect(result.status).toBe(401);
    expect(result.body.error.code).toBe('TOKEN_REVOKED');
    expect((await prisma.user.findUnique({ where: { id: other.id } })).name).toBeNull();
  });
});
