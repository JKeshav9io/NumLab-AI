'use strict';

jest.mock('../db', () => ({ prisma: {} }));
const { sanitizeUser } = require('../modules/auth/auth.service');
const { validateNameUpdate } = require('../modules/users/users.validator');

describe('Profile name compatibility and validation', () => {
  const user = { id: 'user', email: 'legacy@example.com', passwordHash: 'private' };

  test.each([undefined, null, '', '   '])('legacy name %p falls back without exposing internals', name => {
    const result = sanitizeUser({ ...user, name });
    expect(result.name).toBe('legacy');
    expect(result.passwordHash).toBeUndefined();
    expect(result.email).toBe(user.email);
  });

  test('preserves Unicode, apostrophes and internal spaces', () => {
    const name = "李 O'Neil  👩‍🔬";
    expect(validateNameUpdate({ name: ` ${name} `, email: 'ignored' })).toEqual({ name });
    expect(sanitizeUser({ ...user, name }).name).toBe(name);
  });

  test.each([undefined, null, {}, { name: '' }, { name: '  ' }, { name: 42 }, { name: 'a'.repeat(101) }, { name: '😀'.repeat(51) }])('rejects invalid payload %p', body => {
    expect(() => validateNameUpdate(body)).toThrow(expect.objectContaining({ statusCode: 400, code: 'VALIDATION_ERROR' }));
  });

  test('accepts the shared inclusive UTF-16 limit', () => {
    expect(validateNameUpdate({ name: '😀'.repeat(50) }).name.length).toBe(100);
  });
});
