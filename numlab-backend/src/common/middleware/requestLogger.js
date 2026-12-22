'use strict';

const logger = require('../../config/logger');

module.exports = function requestLogger(req, res, next) {
  const start = Date.now();

  res.on('finish', () => {
    logger.info({
      requestId: req.id,
      method: req.method,
      route: typeof req.route?.path === 'string' ? req.route.path : undefined,
      statusCode: res.statusCode,
      durationMs: Date.now() - start,
    }, 'Request completed');
  });

  next();
};
