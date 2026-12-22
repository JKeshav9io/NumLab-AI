'use strict';

const { spawnSync } = require('node:child_process');

describe('config foundation', () => {
  const originalEnv = process.env;

  beforeEach(() => {
    jest.resetModules();
    const testEnv = {
      ...originalEnv,
      NODE_ENV: 'test',
      PORT: '3000',
      DATABASE_URL: 'postgresql://numlab_user:changeme@localhost:5432/numlab',
      DB_POOL_MAX: '10',
      JWT_SECRET: 'test-secret',
      AI_API_KEY: 'test-key',
      AI_MODEL: 'gpt-4o-mini',
      AI_BASE_URL: 'https://api.openai.com/v1',
      AI_MAX_TOKENS: '700',
      AI_TIMEOUT_MS: '15000',
    };

    delete testEnv.DIRECT_DATABASE_URL;
    process.env = testEnv;
  });

  afterEach(() => {
    process.env = originalEnv;
    jest.resetModules();
  });

  test('loads validated environment config', () => {
    const env = require('../config/env');

    expect(env.NODE_ENV).toBe('test');
    expect(env.PORT).toBe(3000);
    expect(env.DATABASE_URL).toBe('postgresql://numlab_user:changeme@localhost:5432/numlab');
    expect(env.DB_POOL_MAX).toBe(10);
    expect(env.AI_MODEL).toBe('gpt-4o-mini');
    expect(env.AI_BASE_URL).toBe('https://api.openai.com/v1');
    expect(env.AI_MAX_TOKENS).toBe(700);
    expect(env.AI_TIMEOUT_MS).toBe(15000);
  });

  test('loads pino logger', () => {
    const logger = require('../config/logger');

    expect(typeof logger.info).toBe('function');
    expect(typeof logger.error).toBe('function');
  });

  test('loads a deployment-specific database pool size', () => {
    process.env.DB_POOL_MAX = '3';
    expect(require('../config/env').DB_POOL_MAX).toBe(3);
  });

  test('the Prisma CLI connection explicitly requires certificate verification', () => {
    const { prismaDatabaseUrl } = require('../config/databaseUrl');
    const url = new URL(prismaDatabaseUrl(
      'postgresql://dbuser:secret-fixture@db.example.test/db?sslmode=verify-full',
      'DIRECT_DATABASE_URL',
      true,
    ));
    expect(url.searchParams.get('sslmode')).toBe('require');
    expect(url.searchParams.get('sslaccept')).toBe('strict');
  });

  test('the production entry point refuses to start in development mode', () => {
    const result = spawnSync(process.execPath, ['src/server.js', '--production'], {
      env: { ...process.env, NODE_ENV: 'development' }, encoding: 'utf8', timeout: 5000,
    });
    expect(result.status).toBe(1);
    expect(result.stderr).toContain('npm start requires NODE_ENV=production');
  });

  test('accepts an explicit refresh JWT duration', () => {
    process.env.JWT_EXPIRES_IN = '2h';
    expect(require('../config/env').JWT_REFRESH_TTL_SECONDS).toBe(7200);
  });

  test.each(['15', '0s', 'nonsense'])('rejects invalid JWT_EXPIRES_IN %s', (value) => {
    process.env.JWT_EXPIRES_IN = value;
    const exit = jest.spyOn(process, 'exit').mockImplementation(() => {});
    const log = jest.spyOn(console, 'error').mockImplementation(() => {});
    try {
      require('../config/env');
      expect(exit).toHaveBeenCalledWith(1);
      expect(log).toHaveBeenCalledWith(expect.stringContaining('JWT_EXPIRES_IN'));
    } finally {
      exit.mockRestore();
      log.mockRestore();
    }
  });

  test.each([
    ['AI_MAX_TOKENS', '2049'],
    ['AI_TIMEOUT_MS', '30001'],
    ['AI_BASE_URL', 'http://provider.example.test/v1'],
  ])('rejects unsafe AI configuration for %s', (key, value) => {
    const exit = jest.spyOn(process, 'exit').mockImplementation(() => {});
    const log = jest.spyOn(console, 'error').mockImplementation(() => {});
    try {
      process.env[key] = value;
      require('../config/env');
      expect(exit).toHaveBeenCalledWith(1);
      expect(log).toHaveBeenCalledWith(expect.stringContaining(key));
    } finally {
      exit.mockRestore();
      log.mockRestore();
    }
  });

  test('regression: hard-fails process.exit(1) on weak JWT_SECRET in production mode', () => {
    const exitSpy = jest.spyOn(process, 'exit').mockImplementation(() => {});
    const consoleErrorSpy = jest.spyOn(console, 'error').mockImplementation(() => {});

    process.env = {
      ...process.env,
      NODE_ENV: 'production',
      PORT: '3000',
      DATABASE_URL: 'postgresql://localhost:5432/db',
      JWT_SECRET: 'weak-secret-under-32-chars',
      AI_API_KEY: 'test-key',
    };

    require('../config/env');

    expect(exitSpy).toHaveBeenCalledWith(1);
    expect(consoleErrorSpy).toHaveBeenCalledWith(
      expect.stringContaining('JWT_SECRET must be a generated secret of at least 32 bytes')
    );

    exitSpy.mockRestore();
    consoleErrorSpy.mockRestore();
  });

  test('regression: permits strong 32+ char JWT_SECRET in production mode without exiting', () => {
    const exitSpy = jest.spyOn(process, 'exit').mockImplementation(() => {});
    const consoleErrorSpy = jest.spyOn(console, 'error').mockImplementation(() => {});

    process.env = {
      ...process.env,
      NODE_ENV: 'production',
      PORT: '3000',
      DATABASE_URL: 'postgresql://dbuser:secret-fixture@db.example.test/db?sslmode=verify-full',
      JWT_SECRET: 'a-cryptographically-secure-random-secret-with-plenty-of-entropy-over-32-chars',
      AI_API_KEY: 'fixture-provider-credential',
      TRUSTED_PROXY_CIDRS: '127.0.0.1/32',
    };

    const env = require('../config/env');

    expect(exitSpy).not.toHaveBeenCalled();
    expect(env.JWT_SECRET).toBe('a-cryptographically-secure-random-secret-with-plenty-of-entropy-over-32-chars');

    exitSpy.mockRestore();
    consoleErrorSpy.mockRestore();
  });

  test.each([
    ['NODE_ENV', 'prod'],
    ['PORT', '3000oops'],
    ['PORT', '0'],
    ['PORT', '65536'],
    ['BIND_HOST', 'http://127.0.0.1'],
    ['JWT_SECRET', 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'],
    ['JWT_EXPIRES_IN', '31d'],
    ['DATABASE_URL', 'postgresql://user:secret-fixture@db.example.test/db?sslmode=require'],
    ['DIRECT_DATABASE_URL', 'postgresql://user:secret-fixture@db.example.test/db?sslmode=disable'],
    ['NODE_TLS_REJECT_UNAUTHORIZED', '0'],
    ['TRUSTED_PROXY_CIDRS', ''],
    ['AI_API_KEY', 'your-api-key-here'],
    ['AI_BASE_URL', 'http://localhost:8080/v1'],
  ])('fails safely on invalid production %s', (key, value) => {
    Object.assign(process.env, {
      NODE_ENV: 'production',
      PORT: '3000',
      DATABASE_URL: 'postgresql://dbuser:secret-fixture@db.example.test/db?sslmode=verify-full',
      JWT_SECRET: 'fixture_generated_configuration_valid_69a2d1',
      AI_API_KEY: 'fixture-provider-credential',
      TRUSTED_PROXY_CIDRS: '127.0.0.1/32',
      [key]: value,
    });
    const exit = jest.spyOn(process, 'exit').mockImplementation(() => {});
    const log = jest.spyOn(console, 'error').mockImplementation(() => {});
    try {
      require('../config/env');
      expect(exit).toHaveBeenCalledWith(1);
      expect(log).toHaveBeenCalledWith(expect.stringContaining(key));
      if (value.length >= 8) expect(log.mock.calls[0][0]).not.toContain(value);
    } finally {
      exit.mockRestore();
      log.mockRestore();
    }
  });
});

describe('Express app foundation', () => {
  afterAll(async () => {
    try {
      const db = require('../db');
      await db.gracefulShutdown();
    } catch (_err) {
      // Ignore
    }
  });

  test('GET /health returns healthy when database is reachable', async () => {
    process.env.NODE_ENV = 'test';

    const db = require('../db');
    jest.spyOn(db, 'healthCheck').mockResolvedValueOnce({
      status: 'healthy',
      database: 'connected',
    });

    const createApp = require('../app');
    const app = createApp();
    const server = app.listen(0);

    try {
      const { port } = server.address();
      const response = await fetch(`http://127.0.0.1:${port}/health`);
      const body = await response.json();

      expect(response.status).toBe(200);
      expect(body).toEqual({ status: 'healthy', database: 'connected' });
    } finally {
      await new Promise((resolve, reject) => {
        server.close((err) => {
          if (err) reject(err);
          else resolve();
        });
      });
    }
  });

  test('GET /health returns 503 unhealthy when database fails', async () => {
    process.env.NODE_ENV = 'test';

    const db = require('../db');
    const query = jest.spyOn(db.prisma, '$queryRaw').mockRejectedValueOnce(
      new Error('Connection failed at postgresql://fake-user:fake-db-secret@private-db/app')
    );

    const createApp = require('../app');
    const app = createApp();
    const server = app.listen(0);

    try {
      const { port } = server.address();
      const response = await fetch(`http://127.0.0.1:${port}/health`);
      const body = await response.json();

      expect(response.status).toBe(503);
      expect(response.headers.get('cache-control')).toBe('no-store');
      expect(body).toEqual({
        status: 'unhealthy',
        database: 'unavailable',
      });
    } finally {
      query.mockRestore();
      await new Promise((resolve, reject) => {
        server.close((err) => {
          if (err) reject(err);
          else resolve();
        });
      });
    }
  });

  test('POST with payload exceeding 1MB returns 413 PAYLOAD_TOO_LARGE', async () => {
    process.env.NODE_ENV = 'test';

    const createApp = require('../app');
    const app = createApp();
    const server = app.listen(0);

    try {
      const { port } = server.address();
      const largeData = 'x'.repeat(1.2 * 1024 * 1024);
      const response = await fetch(`http://127.0.0.1:${port}/api/v1/solve/root/bisection`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ equation: largeData }),
      });
      const body = await response.json();

      expect(response.status).toBe(413);
      expect(body.success).toBe(false);
      expect(body.error.code).toBe('PAYLOAD_TOO_LARGE');
    } finally {
      await new Promise((resolve, reject) => {
        server.close((err) => {
          if (err) reject(err);
          else resolve();
        });
      });
    }
  });
});

