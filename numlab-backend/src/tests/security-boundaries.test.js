'use strict';

const { execFileSync, spawnSync } = require('node:child_process');
const { once } = require('node:events');
const { gzipSync } = require('node:zlib');
const express = require('express');
const { parseTrustedOrigins } = require('../config/cors');
const env = require('../config/env');
const { AppError, errorCodes } = require('../common/errors');
const errorHandler = require('../common/middleware/errorHandler');
const logger = require('../config/logger');

async function withServer(app, exercise) {
  const server = app.listen(0, '127.0.0.1');
  await once(server, 'listening');
  try {
    await exercise(`http://127.0.0.1:${server.address().port}`);
  } finally {
    await new Promise((resolve, reject) => server.close((err) => err ? reject(err) : resolve()));
  }
}

const marker = 'synthetic-secret-marker';

describe('public failure responses', () => {
  test('separates server diagnostics from safe messages while retaining validation details', async () => {
    const app = express();
    app.get('/db', () => {
      throw new AppError(marker, 503, errorCodes.DATABASE_ERROR, { nested: { connection: marker } });
    });
    app.get('/provider', () => {
      throw new AppError(marker, 502, errorCodes.AI_SERVICE_ERROR, { status: 500, timeoutMs: 15000, secret: marker });
    });
    app.get('/unexpected', () => { throw new Error(marker); });
    app.get('/validation', () => {
      throw new AppError('Validation failed', 400, errorCodes.VALIDATION_ERROR, {
        fields: [{ field: 'email', message: 'Enter a valid email address' }],
      });
    });
    app.use(errorHandler);
    await withServer(app, async (url) => {
      for (const [path, status, code, details] of [
        ['/db', 503, errorCodes.DATABASE_ERROR, undefined],
        ['/provider', 502, errorCodes.AI_SERVICE_ERROR, { timeoutMs: 15000 }],
        ['/unexpected', 500, errorCodes.INTERNAL_ERROR, undefined],
        ['/validation', 400, errorCodes.VALIDATION_ERROR, {
          fields: [{ field: 'email', message: 'Enter a valid email address' }],
        }],
      ]) {
        const response = await fetch(url + path);
        expect(response.status).toBe(status);
        const body = await response.json();
        expect(body.error.code).toBe(code);
        expect(body.error.details).toEqual(details);
        expect(JSON.stringify(body)).not.toContain(marker);
      }
    });
  });
});

describe('browser origin policy', () => {
  const createApp = require('../app');
  const original = { ...env };
  afterEach(() => Object.assign(env, original));

  test.each(['*', 'null', 'http://web.example', 'https://web.example/', 'https://web.example?q=x',
    'https://web.example#', 'https://user@web.example', 'https://*.web.example', 'https://web.example,'])(
    'rejects invalid production configuration %s',
    (origin) => expect(() => parseTrustedOrigins(origin, 'production')).toThrow('CORS_ALLOWED_ORIGINS')
  );

  test('invalid production config fails startup without printing the configured value', () => {
    const result = spawnSync(process.execPath, ['-e', "require('./src/config/env')"], {
      env: { ...process.env, NODE_ENV: 'production', PORT: '3000', BIND_HOST: '127.0.0.1',
        JWT_SECRET: 'synthetic-production-test-secret-123456',
        CORS_ALLOWED_ORIGINS: `https://${marker}@web.example` },
      encoding: 'utf8',
    });
    expect(result.status).toBe(1);
    expect(result.stderr).toContain('CORS_ALLOWED_ORIGINS');
    expect(result.stderr).not.toContain(marker);
  });

  test('production allows configured HTTPS preflight and enforces auth independently', async () => {
    env.NODE_ENV = 'production';
    env.TRUSTED_PROXY_CIDRS = ['127.0.0.1/32'];
    const origin = 'https://web.example';
    env.CORS_ALLOWED_ORIGINS = parseTrustedOrigins(origin, 'production');
    await withServer(createApp(), async (url) => {
      const path = url + '/api/v1/users/me';
      const preflight = await fetch(path, {
        method: 'OPTIONS',
        headers: {
          Origin: origin,
          'X-Forwarded-Proto': 'https',
          'Access-Control-Request-Method': 'PATCH',
          'Access-Control-Request-Headers': 'authorization, content-type',
        },
      });
      expect(preflight.status).toBe(204);
      expect(preflight.headers.get('access-control-allow-origin')).toBe(origin);
      expect(preflight.headers.get('access-control-allow-methods')).toContain('PATCH');
      expect(preflight.headers.get('access-control-allow-headers').toLowerCase()).toContain('authorization');
      expect(preflight.headers.get('access-control-allow-credentials')).toBeNull();
      for (const candidate of [origin, 'https://web.example.evil.test', 'http://localhost:5173', 'null', undefined]) {
        const response = await fetch(path, {
          headers: { ...(candidate && { Origin: candidate }), 'X-Forwarded-Proto': 'https' },
        });
        expect(response.status).toBe(401);
        expect(response.headers.get('vary')).toContain('Origin');
        expect(response.headers.get('access-control-allow-origin')).toBe(candidate === origin ? origin : null);
      }
    });
  });

  test('development supports Flutter loopback ports and configured LAN origins', async () => {
    env.NODE_ENV = 'development';
    env.CORS_ALLOWED_ORIGINS = parseTrustedOrigins('http://192.168.1.20:8080', 'development');
    await withServer(createApp(), async (url) => {
      for (const origin of ['http://localhost:54921', 'http://127.0.0.1:5173', 'http://[::1]:8080', 'http://192.168.1.20:8080']) {
        const response = await fetch(url + '/api/v1/users/me', { headers: { Origin: origin } });
        expect(response.headers.get('access-control-allow-origin')).toBe(origin);
      }
      const denied = await fetch(url + '/api/v1/users/me', {
        method: 'OPTIONS',
        headers: { Origin: 'http://localhost.example', 'Access-Control-Request-Method': 'PATCH' },
      });
      expect(denied.headers.get('access-control-allow-origin')).toBeNull();
    });
  });

  test('an empty production allowlist grants no cross-origin access', async () => {
    env.NODE_ENV = 'production';
    env.TRUSTED_PROXY_CIDRS = ['127.0.0.1/32'];
    env.CORS_ALLOWED_ORIGINS = parseTrustedOrigins('', 'production');
    await withServer(createApp(), async (url) => {
      const response = await fetch(url + '/api/v1/users/me', {
        headers: { Origin: 'https://web.example', 'X-Forwarded-Proto': 'https' },
      });
      expect(response.status).toBe(401);
      expect(response.headers.get('access-control-allow-origin')).toBeNull();
    });
  });

  test('production rejects spoofed or ambiguous forwarding and preserves security headers', async () => {
    env.NODE_ENV = 'production';
    const check = async (proxies, forwarded, expected) => {
      env.TRUSTED_PROXY_CIDRS = proxies;
      await withServer(createApp(), async (url) => {
        const response = await fetch(url + '/api/v1/users/me', { headers: { 'X-Forwarded-Proto': forwarded } });
        expect(response.status).toBe(expected);
        expect(response.headers.get('strict-transport-security')).toContain('max-age=');
        expect(response.headers.get('x-content-type-options')).toBe('nosniff');
        expect(response.headers.get('x-powered-by')).toBeNull();
        await response.json();
      });
    };
    await check(['192.0.2.1/32'], 'https', 403);
    await check(['127.0.0.1/32'], 'https, http', 403);
    await check(['127.0.0.1/32'], 'http', 403);
    await check(['127.0.0.1/32'], 'https', 401);
  });

  test('production rejects compressed JSON before entering route handlers', async () => {
    env.NODE_ENV = 'production';
    env.TRUSTED_PROXY_CIDRS = ['127.0.0.1/32'];
    await withServer(createApp(), async (url) => {
      const response = await fetch(url + '/api/v1/auth/login', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'Content-Encoding': 'gzip',
          'X-Forwarded-Proto': 'https',
        },
        body: gzipSync('{}'),
      });
      expect(response.status).toBe(415);
      expect((await response.json()).error.code).toBe('UNSUPPORTED_MEDIA_TYPE');
    });
  });
});

describe('logging boundaries', () => {
  test('production Pino omits credentials, nested data and exception text', () => {
    const output = execFileSync(process.execPath, ['-e', `
      const logger = require('./src/config/logger');
      const marker = '${marker}';
      const err = Object.assign(new Error('postgresql://user:' + marker + '@internal/db'), {
        code: 'ECONNREFUSED',
        cause: new Error(marker),
      });
      logger.error({
        err, requestId: 'test-request', statusCode: 503,
        password: marker, body: { refreshToken: marker, jwt: marker },
        headers: { authorization: marker, cookie: marker, 'x-api-key': marker },
        details: { databaseUrl: marker }, url: '/?token=' + marker,
      }, 'Database check failed');
    `], { env: { ...process.env, NODE_ENV: 'production' }, encoding: 'utf8' });
    expect(output).not.toContain(marker);
    expect(JSON.parse(output)).toMatchObject({
      msg: 'Database check failed',
      requestId: 'test-request',
      statusCode: 503,
      err: { name: 'Error', code: 'ECONNREFUSED' },
    });
  });

  test('request logs use registered route patterns and omit malformed request content', async () => {
    const app = require('../app')();
    const log = jest.spyOn(logger, 'info').mockImplementation(() => {});
    try {
      await withServer(app, async (url) => {
        await fetch(`${url}/api/v1/users/me/history/${marker}?password=${marker}`);
        const response = await fetch(`${url}/api/v1/auth/login?token=${marker}`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: `{"password":"${marker}"`,
        });
        expect(response.status).toBe(400);
        expect((await response.json()).error.code).toBe(errorCodes.INVALID_JSON);
      });
      const requests = log.mock.calls.map(([fields]) => fields);
      expect(requests).toEqual(expect.arrayContaining([
        expect.objectContaining({ route: '/me/history/:runId', statusCode: 401 }),
        expect.objectContaining({ method: 'POST', statusCode: 400 }),
      ]));
      expect(JSON.stringify(requests)).not.toContain(marker);
    } finally {
      log.mockRestore();
    }
  });
});
