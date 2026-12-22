'use strict';

function validateDatabaseUrl(value, key, production) {
  try {
    const url = new URL(value);
    if (!['postgres:', 'postgresql:'].includes(url.protocol) || !url.hostname ||
      url.pathname.length < 2 || url.hash || value.trim() !== value) throw new Error();
    if (!production) return value;

    const password = decodeURIComponent(url.password);
    if (!url.username || !password ||
      /^(?:password|changeme|your-password)$/i.test(password) ||
      url.hostname.endsWith('ep-sample-123456.us-east-2.aws.neon.tech') ||
      url.searchParams.getAll('sslmode').join(',') !== 'verify-full' ||
      ['ssl', 'sslaccept', 'host', 'hostaddr', 'user', 'password', 'dbname'].some((key) => url.searchParams.has(key))) {
      throw new Error();
    }
    return value;
  } catch {
    const tls = production ? ' with credentials and sslmode=verify-full in production' : '';
    throw new Error(`${key} must be a PostgreSQL URL with a host and database name${tls}`);
  }
}

function prismaDatabaseUrl(value, key, production) {
  const validated = validateDatabaseUrl(value, key, production);
  if (!production) return validated;

  // The migration engine uses its own TLS flags, independent of node-postgres.
  const url = new URL(validated);
  url.searchParams.set('sslmode', 'require');
  url.searchParams.set('sslaccept', 'strict');
  return url.href;
}

module.exports = { validateDatabaseUrl, prismaDatabaseUrl };
