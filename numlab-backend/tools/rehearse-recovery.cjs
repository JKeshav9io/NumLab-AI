'use strict';

const assert = require('node:assert/strict');
const { execFileSync, spawn } = require('node:child_process');
const { createHash, randomBytes } = require('node:crypto');
const fs = require('node:fs');
const http = require('node:http');
const net = require('node:net');
const https = require('node:https');
const os = require('node:os');
const path = require('node:path');
const { setTimeout: delay } = require('node:timers/promises');

const backend = path.resolve(__dirname, '..');
const historicalSha = 'fab08cc11aa8bf1a4999c1b186d6c60153f89fb0';
const migrations = path.join(backend, 'prisma/migrations');
const migrationNames = (dir) => fs.readdirSync(dir, { withFileTypes: true })
  .filter((entry) => entry.isDirectory()).map((entry) => entry.name).sort();
const host = '127.0.0.1';
const user = 'numlab_fixture';
const origin = 'https://web.example.test';
const identitySql = "SELECT jsonb_build_object('address', host(inet_server_addr()), 'port', inet_server_port(), " +
  "'database', current_database(), 'role', current_user, 'tls', ssl, 'directory', current_setting('data_directory')) AS identity " +
  'FROM pg_stat_ssl WHERE pid = pg_backend_pid()';

function toolEnvironment(source = process.env) {
  return Object.fromEntries(Object.entries(source).filter(([key]) =>
    /^(PATH|SYSTEMROOT|WINDIR|COMSPEC|PATHEXT|HOME|USERPROFILE|APPDATA|LOCALAPPDATA|TEMP|TMP|TMPDIR)$/i.test(key)));
}

function run(program, args, options = {}) {
  return execFileSync(program, args, {
    cwd: backend, env: toolEnvironment(), encoding: 'utf8', timeout: 120000, stdio: ['ignore', 'pipe', 'pipe'], ...options,
  })?.trim() ?? '';
}

function archiveHistoricalSource(execute, directory) {
  assert.equal(execute('git', ['rev-parse', historicalSha + '^{commit}']), historicalSha);
  const archive = path.join(directory, 'historical.tar');
  execute('git', ['archive', '--format=tar', '--output=' + archive, historicalSha, 'numlab-backend'],
    { cwd: path.dirname(backend) });
  const archiveFd = fs.openSync(archive, 'r');
  try {
    assert.equal(execute('git', ['get-tar-commit-id'], { stdio: [archiveFd, 'pipe', 'pipe'] }),
      historicalSha, 'Historical archive source commit does not match');
  } finally {
    fs.closeSync(archiveFd);
  }
  execute('tar', ['-xf', archive, '-C', directory]);
  return path.join(directory, 'numlab-backend');
}

function installHistoricalDependencies(previous) {
  const directory = path.dirname(previous);
  const npm = process.platform === 'win32' ? process.execPath : 'npm';
  const npmCli = process.platform === 'win32' ? [path.join(path.dirname(process.execPath), 'node_modules/npm/bin/npm-cli.js')] : [];
  const env = { ...toolEnvironment(), npm_config_registry: 'https://registry.npmjs.org',
    npm_config_userconfig: path.join(directory, 'empty-user.npmrc'), npm_config_globalconfig: path.join(directory, 'empty-global.npmrc') };
  run(npm, [...npmCli, 'install', '--save-exact', '--no-audit', '--fetch-retries=0',
    '@prisma/adapter-pg@7.10.0', 'bcrypt@6.0.0', 'compression@1.8.2'], { cwd: previous, env, timeout: 300000 });
  run(process.execPath, ['node_modules/prisma/build/index.js', 'generate', '--config', 'prisma7.config.ts'],
    { cwd: previous, env });
}

function fixtureRunning(execute, data) {
  try {
    execute('pg_ctl', ['-D', data, 'status']);
    return true;
  } catch (error) {
    if (error.status !== 3) throw error;
    return false;
  }
}

async function withFixtureServer(execute, data, log, action, pause = delay) {
  let startupConfirmed = false;
  let failure;
  try {
    execute('pg_ctl', ['-D', data, '-l', log, '-w', '-t', '30', 'start'], { stdio: 'ignore' });
    startupConfirmed = true;
    return await action();
  } catch (error) {
    failure = error;
    throw error;
  } finally {
    try {
      let running = fixtureRunning(execute, data);
      // A timed-out detached server can publish its PID after pg_ctl returns.
      for (let attempt = 0; !startupConfirmed && !running && attempt < 10; attempt += 1) {
        await pause(250);
        running = fixtureRunning(execute, data);
      }
      if (running) {
        execute('pg_ctl', ['-D', data, '-w', '-m', 'fast', 'stop']);
        assert.equal(fixtureRunning(execute, data), false, 'Disposable fixture is still running');
      }
    } catch (cleanupError) {
      if (failure) throw new AggregateError([failure, cleanupError], 'Recovery rehearsal and fixture cleanup both failed');
      throw cleanupError;
    }
  }
}

function assertFixtureIdentity(actual, data, port, db) {
  assert.equal(actual.address, host, 'Unexpected database server address');
  assert.equal(actual.port, port, 'Unexpected database server port');
  assert.equal(actual.database, db, 'Unexpected database name');
  assert.equal(actual.role, user, 'Unexpected database role');
  assert.equal(actual.tls, true, 'Fixture database connection must use TLS');
  assert.equal(fs.realpathSync(actual.directory), fs.realpathSync(data), 'Unexpected PostgreSQL data directory');
}

function fixtureConnector(connect, port) {
  return function connectToFixture(...args) {
    const first = Array.isArray(args[0]) ? args[0][0] : args[0];
    const options = typeof first === 'object' && first !== null ? first : { port: first, host: args[1] };
    assert.ok(!options.path && options.host === host && Number(options.port) === port,
      'Historical process may only connect to the disposable PostgreSQL listener');
    return connect.apply(this, args);
  };
}

async function startHistoricalApp() {
  const url = new URL(process.env.DATABASE_URL);
  const db = url.pathname.slice(1);
  const port = Number(process.env.RECOVERY_DB_PORT);
  assert.ok(url.protocol === 'postgresql:' && url.hostname === host && Number(url.port) === port &&
    Number.isInteger(port) && port > 0 && ['upgrade', 'restored'].includes(db), 'Invalid historical fixture URL');
  net.Socket.prototype.connect = fixtureConnector(net.Socket.prototype.connect, port);
  const { Client } = require(path.join(process.cwd(), 'node_modules/pg'));
  const client = new Client({ connectionString: url.href, connectionTimeoutMillis: 5000 });
  try {
    await client.connect();
    const result = await client.query(identitySql);
    assertFixtureIdentity(result.rows[0].identity, process.env.RECOVERY_DATA_DIR, port, db);
  } finally {
    await client.end();
  }
  require(path.join(process.cwd(), 'src/app.js'))().listen(Number(process.env.PORT), host);
}

function assertUpgradePreserved(before, after) {
  // Compare all original columns, including relationship IDs. The only added
  // application column across this boundary is refresh_tokens.session_id.
  const [users, tokens, runs, explanations] = after;
  assert.ok(before.slice(0, 4).every((rows) => rows.length > 0), 'Expected populated pre-upgrade tables');
  const priorTokens = tokens.map(({ session_id, ...columns }) => {
    assert.equal(session_id, columns.id, 'Missing refresh-session backfill');
    return columns;
  });
  assert.deepEqual([users, priorTokens, runs, explanations], before.slice(0, 4),
    'Migrations changed or lost pre-upgrade application rows or relationships');
}

async function verifyRollback(restore, prepare, checks) {
  await restore();
  await prepare();
  const errors = [];
  for (const check of checks) {
    try {
      await check();
    } catch (error) {
      errors.push(error);
    }
  }
  if (errors.length) throw new AggregateError(errors, 'Historical API rollback checks failed after database restore verification');
}

function listen(server) {
  return new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(0, host, () => resolve(server.address().port));
  });
}

async function freePort() {
  const server = http.createServer();
  const port = await listen(server);
  await new Promise((resolve) => server.close(resolve));
  return port;
}

function certificates({ fixture, data }) {
  fs.writeFileSync(path.join(fixture, 'server.ext'), 'subjectAltName=DNS:localhost,IP:127.0.0.1\nextendedKeyUsage=serverAuth\n');
  run('openssl', ['req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-days', '2',
    '-subj', '/CN=NumLab disposable CA', '-keyout', 'ca.key', '-out', 'ca.pem'], { cwd: fixture });
  run('openssl', ['req', '-new', '-newkey', 'rsa:2048', '-nodes', '-subj', '/CN=localhost',
    '-keyout', path.join(data, 'server.key'), '-out', 'server.csr'], { cwd: fixture });
  run('openssl', ['x509', '-req', '-in', 'server.csr', '-CA', 'ca.pem', '-CAkey', 'ca.key', '-CAcreateserial',
    '-days', '2', '-extfile', 'server.ext', '-out', path.join(data, 'server.crt')], { cwd: fixture });
  fs.chmodSync(path.join(data, 'server.key'), 0o600);
}

function request(ca, port, route, { method = 'GET', headers = {}, body } = {}) {
  return new Promise((resolve, reject) => {
    const payload = body === undefined ? undefined : JSON.stringify(body);
    const client = https.request({
      host, port, path: route, method, ca: fs.readFileSync(ca),
      headers: { ...headers, ...(payload ? { 'Content-Type': 'application/json' } : {}) },
    }, (response) => {
      const chunks = [];
      response.on('data', (chunk) => chunks.push(chunk));
      response.on('error', reject);
      response.on('end', () => resolve({ status: response.statusCode, headers: response.headers, body: Buffer.concat(chunks).toString() }));
    });
    client.setTimeout(5000, () => client.destroy(new Error('HTTP rehearsal deadline exceeded')));
    client.on('error', reject);
    client.end(payload);
  });
}

async function smoke({ ca, data, port }, directory, databaseUrl, current) {
  const requestApi = (proxyPort, route, options) => request(ca, proxyPort, route, options);
  const apiPort = await freePort();
  const proxy = https.createServer({
    key: fs.readFileSync(path.join(data, 'server.key')),
    cert: fs.readFileSync(path.join(data, 'server.crt')),
  }, (req, res) => {
    const upstream = http.request({ host, port: apiPort, path: req.url, method: req.method,
      headers: { ...req.headers, 'x-forwarded-proto': 'https', 'x-forwarded-for': host },
    }, (response) => { res.writeHead(response.statusCode, response.headers); response.pipe(res); });
    upstream.on('error', () => { res.writeHead(502); res.end(); });
    req.pipe(upstream);
  });
  const proxyPort = await listen(proxy);
  // The historical server binds to all interfaces. Run its unchanged Express app on loopback.
  const args = current ? ['src/server.js', '--production'] : ['-e',
    'require(process.argv[1]).startHistoricalApp().catch((error) => { console.error(error); process.exitCode = 1; })', __filename];
  const child = spawn(process.execPath, args, { cwd: directory, env: {
    ...toolEnvironment(), NODE_ENV: 'production', DATABASE_URL: databaseUrl, PORT: String(apiPort), BIND_HOST: host,
    RECOVERY_DATA_DIR: data, RECOVERY_DB_PORT: String(port),
    TRUSTED_PROXY_CIDRS: '127.0.0.1/32', CORS_ALLOWED_ORIGINS: origin, JWT_SECRET: randomBytes(32).toString('hex'),
    AI_API_KEY: 'rehearsal-fixture', AI_BASE_URL: 'https://provider.example.test/v1', AI_MODEL: 'fixture',
  }, stdio: ['ignore', 'pipe', 'pipe'], windowsHide: true });
  let logs = '';
  for (const stream of [child.stdout, child.stderr]) stream.on('data', (chunk) => { logs = (logs + chunk).slice(-4000); });
  const ended = new Promise((resolve, reject) => { child.once('exit', resolve); child.once('error', reject); });
  try {
    let status;
    for (let attempt = 0; attempt < 240 && child.exitCode === null; attempt += 1) {
      status = (await requestApi(proxyPort, current ? '/ready' : '/health')).status;
      if (status === 200) break;
      await delay(250);
    }
    assert.equal(status, 200, (current ? 'Current' : 'Historical') + ' API startup: ' + logs);
    if (current) {
      assert.equal((await requestApi(proxyPort, '/live')).status, 200);
      for (const caller of [origin, 'https://denied.example.test']) {
        const response = await requestApi(proxyPort, '/api/v1/auth/login', { method: 'OPTIONS', headers: {
          Origin: caller, 'Access-Control-Request-Method': 'POST', 'Access-Control-Request-Headers': 'content-type',
        } });
        assert.equal(response.headers['access-control-allow-origin'], caller === origin ? origin : undefined);
        if (caller === origin) assert.equal(response.status, 204);
      }
    }
    const credentials = { email: 'rehearsal-' + randomBytes(6).toString('hex') + '@example.com', password: randomBytes(24).toString('hex') };
    const registration = await requestApi(proxyPort, '/api/v1/auth/register', { method: 'POST', body: credentials });
    assert.equal(registration.status, 201, registration.body);
    const login = await requestApi(proxyPort, '/api/v1/auth/login', { method: 'POST', body: credentials });
    assert.equal(login.status, 200, login.body);
    const token = JSON.parse(login.body).data.tokens.accessToken;
    assert.ok(token);
    const headers = { Authorization: 'Bearer ' + token };
    assert.equal((await requestApi(proxyPort, '/api/v1/users/me', { headers })).status, 200);
    const result = await requestApi(proxyPort, '/api/v1/solve/root/bisection', { method: 'POST', headers,
      body: { equation: 'x^2 - 2', lowerBound: 1, upperBound: 2 } });
    assert.equal(result.status, 200, result.body);
    let saved;
    for (let attempt = 0; attempt < 20; attempt += 1) {
      const history = await requestApi(proxyPort, '/api/v1/users/me/history', { headers });
      assert.equal(history.status, 200, history.body);
      saved = JSON.parse(history.body).data.runs[0]?.id;
      if (saved) break;
      await delay(100);
    }
    assert.ok(saved, 'Authenticated solve must appear in history');
    const report = await requestApi(proxyPort, '/api/v1/reports/' + saved, { method: 'POST', headers });
    assert.equal(report.status, 200, report.body.slice(0, 200));
    assert.ok(report.body.startsWith('%PDF'));
  } finally {
    child.kill();
    proxy.closeAllConnections();
    await Promise.all([ended, new Promise((resolve) => proxy.close(resolve))]);
  }
}

function prefix(fixture, currentNames, count) {
  const root = path.join(fixture, 'prefix-' + count);
  const dir = path.join(root, 'migrations');
  fs.mkdirSync(dir, { recursive: true });
  for (const name of ['migration_lock.toml', ...currentNames.slice(0, count)]) {
    fs.cpSync(path.join(migrations, name), path.join(dir, name), { recursive: true });
  }
  const config = path.join(root, 'prisma.config.cjs');
  fs.writeFileSync(config, 'module.exports = { schema: ' + JSON.stringify(path.join(backend, 'prisma/schema.prisma')) +
    ', migrations: { path: ' + JSON.stringify(dir) + ' }, datasource: { url: require(' +
    JSON.stringify(path.join(backend, 'src/config/databaseUrl.js')) +
    ").prismaDatabaseUrl(process.env.DIRECT_DATABASE_URL, 'DIRECT_DATABASE_URL', true) } };\n");
  return config;
}

async function rehearse() {
  const temp = fs.realpathSync(os.tmpdir());
  const fixture = fs.mkdtempSync(path.join(temp, 'numlab-recovery-'));
  const data = path.join(fixture, 'data');
  const ca = path.join(fixture, 'ca.pem');
  const password = randomBytes(24).toString('hex');
  let complete = false;
  try {
    const historicalDirectory = path.join(fixture, 'historical');
    fs.mkdirSync(historicalDirectory);
    const previous = archiveHistoricalSource(run, historicalDirectory);
    const currentNames = migrationNames(migrations);
    const previousNames = migrationNames(path.join(previous, 'prisma/migrations'));
    const backfill = currentNames.indexOf('20261106042001_add_history_summary');
    assert.ok(backfill >= 0 && backfill < previousNames.length && previousNames.length < currentNames.length);
    assert.deepEqual(currentNames.slice(0, previousNames.length), previousNames);
    const pgPort = await freePort();
    const context = { ca, data, port: pgPort };
    const env = toolEnvironment();
    const clientEnv = { ...env, PGHOST: host, PGPORT: String(pgPort), PGUSER: user, PGPASSWORD: password,
      PGSSLMODE: 'verify-full', PGSSLROOTCERT: ca, PGCONNECT_TIMEOUT: '5' };
    const sql = (db, command) => run('psql', ['-XAt', '-v', 'ON_ERROR_STOP=1', '-d', db, '-c', command], { env: clientEnv });
    const assertDatabase = (db) => assertFixtureIdentity(JSON.parse(sql(db, identitySql)), data, pgPort, db);
    const url = (db) => 'postgresql://' + user + ':' + password + '@' + host + ':' + pgPort + '/' + db + '?sslmode=verify-full';
    const runtimeUrl = (db) => url(db) + '&sslrootcert=' + encodeURIComponent(ca);
    const prisma = (db, args, config, trusted = true) => run(process.execPath,
      [path.join(backend, 'node_modules/prisma/build/index.js'), ...args, ...(config ? ['--config', config] : [])],
      { cwd: backend, env: { ...env, NODE_ENV: 'production', PRISMA_HIDE_UPDATE_MESSAGE: '1',
        DATABASE_URL: runtimeUrl(db), DIRECT_DATABASE_URL: url(db) + (trusted ? '&sslcert=' + encodeURIComponent(ca) : '') } });
    const history = (db) => sql(db, 'SELECT migration_name FROM _prisma_migrations WHERE finished_at IS NOT NULL AND rolled_back_at IS NULL ORDER BY migration_name').split(/\r?\n/);
    const snapshot = (db) => JSON.parse(sql(db, 'SELECT jsonb_build_array(' +
      ['users', 'refresh_tokens', 'solver_runs', 'ai_explanations', '_prisma_migrations']
        .map((table) => "(SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY t.id), '[]') FROM " + table + ' t)').join(',') + ')'));
    const passwordFile = path.join(fixture, 'password');
    fs.writeFileSync(passwordFile, password, { mode: 0o600 });
    run('initdb', ['-D', data, '--username=' + user, '--pwfile=' + passwordFile,
      '--auth=scram-sha-256', '--encoding=UTF8', '--locale=C', '--data-checksums']);
    fs.unlinkSync(passwordFile);
    certificates({ fixture, data });
    fs.appendFileSync(path.join(data, 'postgresql.conf'), "\nlisten_addresses = '127.0.0.1'\nport = " + pgPort +
      "\nssl = on\nunix_socket_directories = ''\n");
    fs.writeFileSync(path.join(data, 'pg_hba.conf'), 'hostssl all all 127.0.0.1/32 scram-sha-256\n');
    await withFixtureServer(run, data, path.join(fixture, 'postgres.log'), async () => {
      console.log('Disposable cluster', run('pg_ctl', ['--version']));
      assertDatabase('postgres');
      for (const db of ['fresh', 'upgrade', 'restored']) {
        sql('postgres', 'CREATE DATABASE ' + db);
        assertDatabase(db);
      }
      assert.throws(() => prisma('fresh', ['migrate', 'deploy'], undefined, false), (error) => /P1011/.test(String(error.stderr)));
      prisma('fresh', ['validate']);
      prisma('fresh', ['migrate', 'deploy']);
      prisma('fresh', ['migrate', 'status']);
      prisma('fresh', ['migrate', 'diff', '--from-config-datasource', '--to-schema', 'prisma/schema.prisma', '--exit-code']);
      assert.deepEqual(history('fresh'), currentNames);
      const client = new (require('pg').Client)({ connectionString: runtimeUrl('fresh'), connectionTimeoutMillis: 5000 });
      try {
        await client.connect();
        const result = await client.query('SELECT ssl FROM pg_stat_ssl WHERE pid = pg_backend_pid()');
        assert.equal(result.rows[0].ssl, true);
      } finally {
        await client.end();
      }
      await smoke(context, backend, runtimeUrl('fresh'), true);
      console.log('Fresh migrations, strict TLS rejection and success, health, CORS and API smoke passed');

      prisma('upgrade', ['migrate', 'deploy'], prefix(fixture, currentNames, backfill));
      sql('upgrade', `
        INSERT INTO users (id, email, password_hash, updated_at)
        VALUES ('00000000-0000-4000-8000-000000000001', 'legacy@example.com', 'fixture-only', now());
        INSERT INTO solver_runs (id, user_id, method, input_payload, output_payload)
        VALUES ('00000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000001',
                'bisection', '{"equation":"x^2-2"}', '{"status":"converged"}');
        INSERT INTO refresh_tokens (id, user_id, token_hash, expires_at)
        VALUES ('00000000-0000-4000-8000-000000000003', '00000000-0000-4000-8000-000000000001',
                'fixture-only', now()+interval '1 day');
        INSERT INTO ai_explanations (id, solver_run_id, user_id, prompt_hash, response_text)
        VALUES ('00000000-0000-4000-8000-000000000004', '00000000-0000-4000-8000-000000000002',
                '00000000-0000-4000-8000-000000000001', 'fixture-only', 'Synthetic explanation');
      `);
      const previousConfig = prefix(fixture, currentNames, previousNames.length);
      prisma('upgrade', ['migrate', 'deploy'], previousConfig);
      assert.deepEqual(history('upgrade'), previousNames);
      assert.equal(sql('upgrade', "SELECT summary_payload->>'equation' FROM solver_runs"), 'x^2-2');

      const before = snapshot('upgrade');
      const archive = path.join(fixture, 'pre-upgrade.dump');
      const hash = () => createHash('sha256').update(fs.readFileSync(archive)).digest('hex');
      const backupStart = Date.now();
      run('pg_dump', ['-Fc', '--no-owner', '--no-privileges', '-f', archive, '-d', 'upgrade'], { env: clientEnv });
      const digest = hash();
      const archiveList = run('pg_restore', ['--list', archive]);
      assert.match(archiveList, /TABLE DATA public solver_runs/);
      assert.match(archiveList, /TABLE DATA public _prisma_migrations/);
      console.log('Backup and archive inspection completed in', Date.now() - backupStart, 'ms');

      prisma('upgrade', ['migrate', 'deploy']);
      prisma('upgrade', ['migrate', 'status']);
      assert.deepEqual(history('upgrade'), currentNames);
      assertUpgradePreserved(before, snapshot('upgrade'));
      const indexes = sql('upgrade', "SELECT indexdef FROM pg_indexes WHERE schemaname='public' ORDER BY indexname");
      assert.match(indexes, /CREATE UNIQUE INDEX refresh_tokens_active_session_key .*WHERE \(revoked_at IS NULL\)/);
      assert.match(indexes, /ai_explanations_expired_cache_idx .*WHERE \(\(solver_run_id IS NULL\) AND \(expires_at IS NOT NULL\)\)/);
      assert.match(indexes, /ai_explanations_run_created_id_idx .*solver_run_id, created_at DESC, id DESC/);
      await smoke(context, backend, runtimeUrl('upgrade'), true);

      const restoreStart = Date.now();
      await verifyRollback(() => {
        assert.equal(hash(), digest);
        run('pg_restore', ['--exit-on-error', '--single-transaction', '--no-owner', '--no-privileges',
          '-d', 'restored', archive], { env: clientEnv });
        assert.deepEqual(snapshot('restored'), before, 'Restored rows and migration records must match the backup source');
        assert.deepEqual(history('restored'), previousNames);
        prisma('restored', ['migrate', 'status'], previousConfig);
        assert.equal(sql('restored', "SELECT to_regclass('refresh_tokens_active_session_key') IS NULL"), 't');
        console.log('Independent backup restore verified in', Date.now() - restoreStart, 'ms');
        console.log('Disposable backup SHA-256', digest);
      }, () => installHistoricalDependencies(previous), [
        () => smoke(context, previous, runtimeUrl('upgrade'), false),
        () => smoke(context, previous, runtimeUrl('restored'), false),
      ]);
      console.log('Populated upgrade, indexes, historical API on upgraded schema, and restored API passed');
      console.log('Restore and historical API smoke checks completed in', Date.now() - restoreStart, 'ms');
    });
    complete = true;
  } finally {
    if (complete) {
      assert.equal(path.dirname(fixture), temp);
      fs.rmSync(fixture, { recursive: true, force: true, maxRetries: 8, retryDelay: 300 });
    } else {
      console.error('Fixture diagnostics retained in', fixture);
    }
  }
}

if (require.main === module) {
  assert.equal(process.argv.length, 2, 'The recovery rehearsal prepares its own verified historical artifact');
  rehearse().catch((error) => {
    console.error(error.stderr || error);
    process.exitCode = 1;
  });
}

module.exports = {
  archiveHistoricalSource, assertFixtureIdentity, assertUpgradePreserved,
  fixtureConnector, startHistoricalApp, toolEnvironment, verifyRollback, withFixtureServer,
};
