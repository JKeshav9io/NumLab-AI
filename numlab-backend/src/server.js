'use strict';

if (require.main === module && process.argv.includes('--production') &&
    process.env.NODE_ENV !== 'production') {
  console.error('[config] npm start requires NODE_ENV=production. Use npm run dev for local development.');
  process.exit(1);
}

const { once } = require('node:events');
const { createServer } = require('node:http');
const env = require('./config/env');
const logger = require('./config/logger');
const createApp = require('./app');
const { healthCheck, gracefulShutdown } = require('./db');
const { startDatabaseCleanup } = require('./db/cleanup');

async function startServer() {
  if ((await healthCheck()).status !== 'healthy') {
    throw new Error('PostgreSQL startup check failed');
  }

  const active = new Set();
  let draining = false;
  let forced = false;
  let stopping;
  const app = createApp({
    isDraining: () => draining,
    trackWork(work) {
      active.add(work);
      const settled = () => active.delete(work);
      work.then(settled, settled);
    },
  });
  const server = createServer({
    maxHeaderSize: 16 * 1024,
    headersTimeout: 10000,
    requestTimeout: 30000,
    keepAliveTimeout: 5000,
    connectionsCheckingInterval: 1000,
  }, app);
  server.prependListener('request', (_req, res) => {
    res.once('finish', () => {
      if (draining) setImmediate(() => server.closeIdleConnections());
    });
  });
  server.listen(env.PORT, env.BIND_HOST);
  await once(server, 'listening');
  logger.info('NumLab API is listening');
  const stopDatabaseCleanup = startDatabaseCleanup();

  function forceConnectionsClosed() {
    if (forced) return;
    forced = true;
    logger.warn('Closing connections before request drain completed');
    // Socket close aborts the explanation and report pipelines.
    server.closeAllConnections();
  }

  function shutdown({ immediate = false } = {}) {
    if (!stopping) {
      draining = true;
      const cleanupStopped = stopDatabaseCleanup();
      const closed = new Promise((resolve, reject) => {
        server.close((error) => error ? reject(error) : resolve());
      });
      const forceTimer = setTimeout(forceConnectionsClosed, env.SHUTDOWN_GRACE_MS);
      stopping = (async () => {
        try {
          await closed;
          while (active.size) await Promise.allSettled([...active]);
          await cleanupStopped;
        } finally {
          clearTimeout(forceTimer);
          await gracefulShutdown();
        }
        return forced;
      })();
    }
    if (immediate) forceConnectionsClosed();
    return stopping;
  }

  return { server, app, shutdown };
}

if (require.main === module) {
  let runtime;
  let stopping;
  let fatal = false;
  const startup = startServer().then((running) => {
    runtime = running;
    running.server.on('error', (error) => stop('HTTP server failed', true, error));
    return running;
  });

  function stop(message, failed = false, error) {
    if (failed) {
      fatal = true;
      process.exitCode = 1;
      logger.error({ err: error }, message);
    } else if (!stopping) {
      logger.info(message);
    }
    if (stopping) {
      if (fatal) runtime?.shutdown({ immediate: true });
      return;
    }

    const deadline = setTimeout(() => {
      logger.error('Shutdown deadline exceeded');
      process.exit(1);
    }, env.SHUTDOWN_GRACE_MS + 5000);

    stopping = startup.then(async (running) => {
      if (await running.shutdown({ immediate: fatal })) process.exitCode = 1;
    }, gracefulShutdown).catch((shutdownError) => {
      process.exitCode = 1;
      logger.error({ err: shutdownError }, 'Shutdown failed');
    }).finally(() => clearTimeout(deadline));
  }

  process.on('SIGINT', () => stop('SIGINT received'));
  process.on('SIGTERM', () => stop('SIGTERM received'));
  process.on('uncaughtException', (error) => stop('Uncaught exception', true, error));
  process.on('unhandledRejection', (error) => stop('Unhandled rejection', true, error));
  startup.catch((error) => stop('Startup failed before the API could serve requests', true, error));
}

module.exports = { startServer };
