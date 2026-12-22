'use strict';

const { isIP } = require('node:net');

const minute = 60_000;
// Each quota declares its maximum and its window in minutes.
const rates = {
  ingressIp: [300, 1], healthIp: [60, 1],
  loginIp: [30, 15], loginAccountIp: [8, 15], registerIp: [10, 60],
  refreshIp: [90, 15], refreshUser: [30, 15],
  logoutIp: [60, 15], logoutAllUser: [10, 15],
  solveIp: [180, 1], solveGuest: [30, 1], solveUser: [60, 1],
  heavySolveGuest: [6, 1], heavySolveUser: [12, 1], heavySolveGlobal: [60, 1],
  explainIp: [120, 1], explainGuest: [20, 1], explainUser: [30, 1],
  aiGuest: [8, 15], aiUser: [20, 15], aiIp: [60, 15],
  providerMinute: [60, 1], providerDay: [2000, 1440],
  reportIp: [90, 15], reportUser: [10, 15],
  profileRead: [60, 1], profileWrite: [15, 15], historyList: [30, 1], historyDetail: [60, 1],
};
const concurrency = {
  passwordWork: 8, sessionWork: 12, solveWork: 16, healthWork: 2,
  explainWork: 12, explainPerClient: 2,
  reportWork: 3, reportPerUser: 1, historyWork: 12, historyPerUser: 3,
};

function parseTrustedProxies(value = '') {
  if (!value.trim()) return [];
  return value.split(',').map((entry) => {
    const address = entry.trim();
    const [ip, bits, extra] = address.split('/');
    const family = isIP(ip);
    if (!family || ip.includes('%') || extra !== undefined ||
      (bits !== undefined && (!/^[1-9]\d*$/.test(bits) || Number(bits) > (family === 4 ? 32 : 128)))) {
      throw new Error('TRUSTED_PROXY_CIDRS must contain explicit IP addresses or non-default CIDRs');
    }
    return address;
  });
}

function readAbuseConfig(environment) {
  let overrides;
  try {
    overrides = JSON.parse(environment.RATE_LIMIT_OVERRIDES ?? '{}');
    if (!overrides || Array.isArray(overrides) || typeof overrides !== 'object') throw new Error();
    for (const [name, value] of Object.entries(overrides)) {
      if ((!Object.hasOwn(rates, name) && !Object.hasOwn(concurrency, name) && name !== 'maxKeysPerPolicy') ||
        !Number.isSafeInteger(value) || value < 1 || value > 100_000) throw new Error();
    }
  } catch {
    throw new Error('RATE_LIMIT_OVERRIDES must be a JSON object of supported names and integers from 1 to 100000');
  }
  return {
    rates: Object.fromEntries(Object.entries(rates).map(([name, [max, minutes]]) =>
      [name, { max: overrides[name] ?? max, windowMs: minutes * minute }])),
    concurrency: Object.fromEntries(Object.entries(concurrency).map(([name, max]) =>
      [name, overrides[name] ?? max])),
    maxKeysPerPolicy: overrides.maxKeysPerPolicy ?? 4096,
  };
}

module.exports = { readAbuseConfig, parseTrustedProxies };
