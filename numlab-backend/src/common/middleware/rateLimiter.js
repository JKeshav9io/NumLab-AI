'use strict';

const { isIP } = require('node:net');
const { ipKeyGenerator } = require('express-rate-limit');
const env = require('../../config/env');
const { AppError, errorCodes } = require('../errors');
const asyncHandler = require('../utils/asyncHandler');

function rateLimited(retryAfterSeconds) {
  return new AppError('Too many requests. Please retry later.', 429,
    errorCodes.RATE_LIMIT_EXCEEDED, { retryAfterSeconds });
}

/**
 * First-hit windows with a fixed lifetime per policy. Map insertion order
 * matches expiry order. A rejected admission never increments another bucket.
 */
function createWindowStore(policies, maxKeys, now = () => performance.now()) {
  const buckets = new Map(Object.entries(policies).map(([name, policy]) =>
    [name, { ...policy, entries: new Map() }]));

  function prune(entries, time) {
    for (const [key, counter] of entries) {
      if (counter.until > time) break;
      entries.delete(key);
    }
  }

  function consume(scopes) {
    const time = now();
    let retryAt = time;
    const pending = scopes.map(([name, key]) => {
      const { max, windowMs, entries } = buckets.get(name);
      prune(entries, time);
      const counter = entries.get(key);
      if (counter ? counter.used >= max : entries.size >= maxKeys) {
        retryAt = Math.max(retryAt, counter?.until ?? entries.values().next().value.until);
      }
      return { entries, key, counter, windowMs };
    });
    if (retryAt > time) throw rateLimited(Math.ceil((retryAt - time) / 1000));
    for (const { entries, key, counter, windowMs } of pending) {
      if (counter) counter.used += 1;
      else entries.set(key, { used: 1, until: time + windowMs });
    }
  }

  return {
    consume,
    sweep() {
      const time = now();
      for (const { entries } of buckets.values()) prune(entries, time);
    },
    clear() {
      for (const { entries } of buckets.values()) entries.clear();
    },
  };
}

const { rates, concurrency, maxKeysPerPolicy } = env.abuse;
const store = createWindowStore(rates, maxKeysPerPolicy);
setInterval(store.sweep, 60_000).unref();

function clientIpKey(ip) {
  return typeof ip === 'string' && isIP(ip) ? ipKeyGenerator(ip, 56) : 'unknown';
}
const ipOf = (req) => clientIpKey(req.ip);
const actorOf = (req) => req.user ? 'user:' + req.user.id : 'ip:' + ipOf(req);

function limit(scopes) {
  return (req, _res, next) => {
    if (req.method !== 'OPTIONS') store.consume(scopes(req));
    next();
  };
}

const limitIp = (name) => limit((req) => [[name, ipOf(req)]]);
const limitUser = (name) => limit((req) => [[name, req.user.id]]);
const limitActor = (user, guest) => limit((req) =>
  [req.user ? [user, req.user.id] : [guest, ipOf(req)]]);

const active = new Map();
function withConcurrency(name, handler, perClient) {
  return asyncHandler(async (req, res) => {
    const scopes = [[name, 'all']];
    if (perClient) scopes.push([perClient, actorOf(req)]);
    const keys = scopes.map(([policy, key]) => [policy, policy + ':' + key]);
    if (keys.some(([policy, key]) => (active.get(key) ?? 0) >= concurrency[policy])) {
      throw rateLimited(1);
    }
    for (const [, key] of keys) active.set(key, (active.get(key) ?? 0) + 1);
    try {
      return await handler(req, res);
    } finally {
      for (const [, key] of keys) {
        const remaining = active.get(key) - 1;
        if (remaining) active.set(key, remaining);
        else active.delete(key);
      }
    }
  });
}

function createReportLimiter({ limit: max = rates.reportUser.max } = {}) {
  if (max === rates.reportUser.max) return limitUser('reportUser');
  const reportStore = createWindowStore({ reportUser: { ...rates.reportUser, max } }, maxKeysPerPolicy);
  return (req, _res, next) => {
    reportStore.consume([['reportUser', req.user.id]]);
    next();
  };
}

function checkLoginQuota(req, email) {
  // A targeted account quota is scoped to the source network to avoid a
  // remote attacker locking the account out from unrelated networks.
  store.consume([['loginAccountIp', ipOf(req) + '|' + email.slice(0, 255)]]);
}

function checkRefreshQuota(userId) {
  store.consume([['refreshUser', userId]]);
}

function checkHeavySolveQuota(ip, userId) {
  store.consume([['heavySolveGlobal', 'all'],
    userId ? ['heavySolveUser', userId] : ['heavySolveGuest', clientIpKey(ip)]]);
}

function checkAiCallQuota(ip, userId) {
  const ipKey = clientIpKey(ip);
  store.consume([['aiIp', ipKey], userId ? ['aiUser', userId] : ['aiGuest', ipKey]]);
}

function checkProviderAttemptQuota() {
  store.consume([['providerMinute', 'all'], ['providerDay', 'all']]);
}

module.exports = {
  createWindowStore, createReportLimiter, limitIp, limitUser, limitActor,
  withConcurrency, checkLoginQuota, checkRefreshQuota, checkAiCallQuota,
  checkHeavySolveQuota, checkProviderAttemptQuota, resetRateLimits: store.clear,
  AI_CALL_LIMIT_MAX: rates.aiGuest.max,
};
