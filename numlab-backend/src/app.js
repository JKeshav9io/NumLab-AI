'use strict';

const express = require('express');
const helmet = require('helmet');
const env = require('./config/env');
const { createCorsMiddleware } = require('./config/cors');
const { v4: uuidv4 } = require('uuid');
const compression = require('compression');
const errorHandler = require('./common/middleware/errorHandler');
const requestLogger = require('./common/middleware/requestLogger');
const { limitIp, withConcurrency } = require('./common/middleware/rateLimiter');
const explanationsRoutes = require('./modules/explanations/explanations.routes');
const solversRoutes = require('./modules/solvers/solvers.routes');
const authRoutes = require('./modules/auth/auth.routes');
const usersRoutes = require('./modules/users/users.routes');
const { healthCheck } = require('./db');
const reportsRoutes = require('./modules/reports/reports.routes');

function createApp(options = {}) {
  const app = express();
  const production = env.NODE_ENV === 'production';
  const isDraining = options.isDraining ?? (() => false);
  app.set('trust proxy', env.TRUSTED_PROXY_CIDRS.length ? env.TRUSTED_PROXY_CIDRS : false);
  app.locals.trackWork = options.trackWork;

  app.use(helmet(production ? {} : {
    strictTransportSecurity: false,
    contentSecurityPolicy: { directives: { upgradeInsecureRequests: null } },
  }));
  app.use((req, _res, next) => {
    req.id = uuidv4();
    next();
  });
  app.use(requestLogger);
  app.get('/live', (_req, res) => res.set('Cache-Control', 'no-store').json({ status: 'alive' }));
  app.get(['/ready', '/health'], limitIp('healthIp'), withConcurrency('healthWork', async (_req, res) => {
    const health = isDraining() ? null : await healthCheck();
    const draining = isDraining();
    const healthy = !draining && health?.status === 'healthy';
    res.set('Cache-Control', 'no-store').status(healthy ? 200 : 503).json({
      status: draining ? 'draining' : healthy ? 'healthy' : 'unhealthy',
      database: draining ? 'unchecked' : healthy ? 'connected' : 'unavailable',
    });
  }));
  app.use('/api/v1', (req, res, next) => {
    if (isDraining()) {
      return res.set({ 'Cache-Control': 'no-store', Connection: 'close' }).status(503).json({
        success: false, error: { code: 'SERVICE_UNAVAILABLE', message: 'The service is shutting down' },
      });
    }
    // The final trusted hop must overwrite this as a single value.
    if (production && (!req.secure || req.get('X-Forwarded-Proto') !== 'https')) {
      return res.set('Cache-Control', 'no-store').status(403).json({
        success: false, error: { code: 'HTTPS_REQUIRED', message: 'Use the HTTPS API endpoint' },
      });
    }
    return next();
  });
  app.use(createCorsMiddleware(env));
  app.use('/api/v1', (req, res, next) => {
    if (req.headers.authorization || /^\/(auth|users|reports)(\/|$)/.test(req.path)) {
      res.set('Cache-Control', 'private, no-store');
    }
    next();
  });
  app.use('/api/v1', limitIp('ingressIp'));
  app.use('/api/v1/solve', limitIp('solveIp'));
  app.use('/api/v1/explain', limitIp('explainIp'));
  app.use('/api/v1/reports', limitIp('reportIp'));
  app.use(compression());
  app.use('/api/v1', express.json({ limit: '1mb', inflate: !production }));

  // Public numerical solver & explanation routes (rate-limited, no auth required)
  app.use('/api/v1/solve', solversRoutes);
  app.use('/api/v1/explain', explanationsRoutes);

  // Authentication, user, & report routes
  app.use('/api/v1/auth', authRoutes);
  app.use('/api/v1/users', usersRoutes);

  app.use('/api/v1/reports', reportsRoutes(options.reportLimiter));

  app.use(errorHandler);

  return app;
}

module.exports = createApp;

