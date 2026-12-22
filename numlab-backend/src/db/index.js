'use strict';

const { PrismaClient } = require('@prisma/client');
const { PrismaPg } = require('@prisma/adapter-pg');
const env = require('../config/env');
const logger = require('../config/logger');

// Neon connection pooling considerations:
// Neon's pooled endpoint uses PgBouncer in transaction pooling mode.
// We configure connection pool bounds to avoid exhausting Neon session limits.
const adapter = new PrismaPg({
  connectionString: env.DATABASE_URL,
  max: env.DB_POOL_MAX,
  idleTimeoutMillis: 30000,
  connectionTimeoutMillis: 5000,
}, {
  onPoolError: (err) => logger.warn({ code: err.code }, 'Idle PostgreSQL connection failed'),
});

// Repository and health handlers report failures through the structured logger.
const prisma = new PrismaClient({ adapter });
const unhealthy = { status: 'unhealthy', database: 'unavailable' };
let healthProbe;

/**
 * Performs a lightweight health check query against PostgreSQL.
 * @returns {Promise<{ status: string, database: string }>}
 */
async function healthCheck() {
  if (!healthProbe) {
    healthProbe = Promise.resolve().then(() => prisma.$queryRaw`SELECT 1`)
      .then(() => ({ status: 'healthy', database: 'connected' }))
      .catch((error) => {
        logger.error({ err: error }, 'Database health check query failed');
        return unhealthy;
      })
      .finally(() => { healthProbe = undefined; });
  }
  // Share the same probe until it settles, even if callers already timed out.
  let timeout;
  return Promise.race([
    healthProbe,
    new Promise((resolve) => {
      timeout = setTimeout(() => resolve(unhealthy), 5000);
    }),
  ]).finally(() => clearTimeout(timeout));
}

/**
 * Closes the Prisma database connection pool cleanly.
 * @returns {Promise<void>}
 */
async function gracefulShutdown() {
  try {
    logger.info('Disconnecting Prisma database client...');
    await prisma.$disconnect();
    logger.info('Prisma database client disconnected cleanly');
  } catch (error) {
    logger.error({ err: error }, 'Error while disconnecting database client');
    throw error;
  }
}

module.exports = {
  prisma,
  healthCheck,
  gracefulShutdown,
  get cleanupExpiredRecords() {
    return require('./cleanup').cleanupExpiredRecords;
  },
};
