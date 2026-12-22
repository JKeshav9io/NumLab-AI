'use strict';

const cors = require('cors');

function parseTrustedOrigins(value = '', environment) {
  if (!value.trim()) return [];
  return [...new Set(value.split(',').map((entry) => {
    const origin = entry.trim();
    try {
      if (!/^https?:\/\/[^/?#@\\\s*]+$/i.test(origin)) throw new Error();
      const url = new URL(origin);
      if (environment === 'production' && url.protocol !== 'https:') throw new Error();
      return url.origin;
    } catch {
      throw new Error('CORS_ALLOWED_ORIGINS must contain comma-separated web origins (HTTPS in production)');
    }
  }))];
}

function createCorsMiddleware({ NODE_ENV, CORS_ALLOWED_ORIGINS }) {
  const trusted = new Set(CORS_ALLOWED_ORIGINS);
  const allowLoopback = NODE_ENV === 'development' || NODE_ENV === 'test';
  const middleware = cors({
    origin(origin, callback) {
      const local = allowLoopback && /^https?:\/\/(?:localhost|127\.0\.0\.1|\[::1\])(?::\d+)?$/i.test(origin);
      callback(null, trusted.has(origin) || local);
    },
    methods: ['GET', 'HEAD', 'POST', 'PATCH', 'OPTIONS'],
    allowedHeaders: ['Authorization', 'Content-Type'],
    exposedHeaders: ['Retry-After'],
    credentials: false,
  });

  return (req, res, next) => {
    // Keep cached variants separate even when no CORS headers are granted.
    res.vary('Origin');
    if (!req.headers.origin) return next();
    return middleware(req, res, next);
  };
}

module.exports = { parseTrustedOrigins, createCorsMiddleware };
