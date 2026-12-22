'use strict';

const { isIP } = require('node:net');
const { parseTrustedOrigins } = require('./cors');
const { readAbuseConfig, parseTrustedProxies } = require('./abuse');
const { validateDatabaseUrl } = require('./databaseUrl');

if (process.env.NODE_ENV !== 'production') {
  require('dotenv').config({ quiet: true });
}

function required(key) {
  const value = process.env[key];
  if (!value?.trim()) throw new Error(`Missing required environment variable: ${key}`);
  return value;
}

function integer(key, fallback, min, max) {
  const raw = process.env[key] ?? fallback;
  const value = Number(raw);
  if (!/^\d+$/.test(raw) || !Number.isSafeInteger(value) || value < min || value > max) {
    throw new Error(`${key} must be an integer from ${min} to ${max}`);
  }
  return value;
}

function refreshExpirySeconds(production) {
  const raw = process.env.JWT_EXPIRES_IN ?? '7d';
  const match = /^(\d+)\s*(s|m|h|d|w)$/i.exec(raw.trim());
  const units = { s: 1, m: 60, h: 3600, d: 86400, w: 604800 };
  const seconds = match ? Number(match[1]) * units[match[2].toLowerCase()] : 0;
  const max = production ? 30 * 86400 : 2147483647;
  if (!Number.isSafeInteger(seconds) || seconds < 1 || seconds > max) {
    throw new Error('JWT_EXPIRES_IN must be positive and include a unit (s, m, h, d, or w). Production maximum is 30 days');
  }
  return seconds;
}

function providerUrl(production) {
  try {
    const provider = new URL(process.env.AI_BASE_URL ?? 'https://api.openai.com/v1');
    const localDevelopment = !production && provider.protocol === 'http:' &&
      ['localhost', '127.0.0.1', '[::1]'].includes(provider.hostname);
    if ((provider.protocol !== 'https:' && !localDevelopment) ||
      provider.username || provider.password || provider.search || provider.hash) throw new Error();
    return provider.href.replace(/\/$/, '');
  } catch {
    throw new Error('AI_BASE_URL must be an HTTPS base URL without credentials, query or fragment. Local HTTP is available in development and test');
  }
}

function readConfig() {
  const mode = required('NODE_ENV');
  if (!['development', 'test', 'production'].includes(mode)) {
    throw new Error('NODE_ENV must be development, test, or production');
  }
  const production = mode === 'production';
  const port = integer('PORT', undefined, mode === 'test' ? 0 : 1, 65535);
  const bindHost = process.env.BIND_HOST ?? (production ? '127.0.0.1' : '0.0.0.0');
  if (!isIP(bindHost)) throw new Error('BIND_HOST must be an IPv4 or IPv6 address');
  const jwtSecret = required('JWT_SECRET');
  const weakJwt = jwtSecret !== jwtSecret.trim() || Buffer.byteLength(jwtSecret) < 32 ||
    /^(?:change[-_ ]?(?:me|this)|your[-_ ]|example|test[-_ ]|dev[-_ ])/i.test(jwtSecret) ||
    new Set(jwtSecret).size < 8;
  if (production && weakJwt) {
    throw new Error('JWT_SECRET must be a generated secret of at least 32 bytes in production');
  }
  if (mode === 'development' && weakJwt) {
    console.warn('[config] Use a generated JWT_SECRET of at least 32 bytes in production');
  }
  if (production && process.env.NODE_TLS_REJECT_UNAUTHORIZED === '0') {
    throw new Error('NODE_TLS_REJECT_UNAUTHORIZED must not disable certificate verification');
  }

  const origins = parseTrustedOrigins(process.env.CORS_ALLOWED_ORIGINS, mode);
  const proxies = parseTrustedProxies(process.env.TRUSTED_PROXY_CIDRS);
  if (production && !proxies.length) {
    throw new Error('TRUSTED_PROXY_CIDRS must identify the TLS-terminating proxy in production');
  }
  const databaseUrl = validateDatabaseUrl(required('DATABASE_URL'), 'DATABASE_URL', production);
  if (process.env.DIRECT_DATABASE_URL !== undefined) {
    validateDatabaseUrl(process.env.DIRECT_DATABASE_URL, 'DIRECT_DATABASE_URL', production);
  }

  const aiKey = required('AI_API_KEY');
  const model = process.env.AI_MODEL ?? 'gpt-4o-mini';
  if (aiKey !== aiKey.trim() || /[\r\n]/.test(aiKey) ||
      (production && /^(?:your[-_ ]|test[-_ ]|change[-_ ]|example)/i.test(aiKey))) {
    throw new Error('AI_API_KEY must contain a configured provider credential');
  }
  if (!model.trim() || /[\r\n]/.test(model)) throw new Error('AI_MODEL must contain a model name');

  return {
    NODE_ENV: mode,
    PORT: port,
    BIND_HOST: bindHost,
    SHUTDOWN_GRACE_MS: integer('SHUTDOWN_GRACE_MS', '40000', 1000, 120000),
    CORS_ALLOWED_ORIGINS: origins,
    TRUSTED_PROXY_CIDRS: proxies,
    abuse: readAbuseConfig(process.env),
    DATABASE_URL: databaseUrl,
    DB_POOL_MAX: integer('DB_POOL_MAX', '10', 1, 2147483647),
    JWT_SECRET: jwtSecret,
    JWT_REFRESH_TTL_SECONDS: refreshExpirySeconds(production),
    AI_API_KEY: aiKey,
    AI_MODEL: model,
    AI_BASE_URL: providerUrl(production),
    AI_MAX_TOKENS: integer('AI_MAX_TOKENS', '700', 1, 2048),
    AI_TIMEOUT_MS: integer('AI_TIMEOUT_MS', '15000', 1, 30000),
  };
}

try {
  module.exports = readConfig();
} catch (error) {
  console.error(`[config] ${error.message}`);
  process.exit(1);
}
