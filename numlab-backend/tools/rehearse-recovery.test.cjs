'use strict';

const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const {
  archiveHistoricalSource, assertFixtureIdentity, assertUpgradePreserved,
  fixtureConnector, toolEnvironment, verifyRollback, withFixtureServer,
} = require('./rehearse-recovery.cjs');

const historical = 'fab08cc11aa8bf1a4999c1b186d6c60153f89fb0';
const root = path.resolve(__dirname, '../..');

test('historical input accepts only an archive verified against the documented commit', (t) => {
  const parent = fs.realpathSync(os.tmpdir());
  const dir = fs.mkdtempSync(path.join(parent, 'numlab-recovery-test-'));
  t.after(() => {
    const archive = path.join(dir, 'historical.tar');
    if (fs.existsSync(archive)) fs.unlinkSync(archive);
    fs.rmdirSync(dir);
  });
  function runner(archiveSha) {
    const calls = [];
    return {
      calls,
      run(executable, args, options) {
        calls.push([executable, args[0]]);
        if (args[0] === 'rev-parse') {
          assert.equal(args[1], historical + '^{commit}');
          return historical;
        }
        if (args[0] === 'archive') {
          assert.ok(args.includes(historical));
          fs.writeFileSync(path.join(dir, 'historical.tar'), 'archive fixture');
        }
        if (args[0] === 'get-tar-commit-id') {
          assert.equal(fs.readFileSync(options.stdio[0], 'utf8'), 'archive fixture');
          return archiveSha;
        }
      },
    };
  }

  const wrong = runner('a'.repeat(40));
  assert.throws(() => archiveHistoricalSource(wrong.run, dir), /Historical archive source commit/);
  assert.ok(!wrong.calls.some(([executable]) => executable === 'tar'));
  const match = runner(historical);
  assert.equal(archiveHistoricalSource(match.run, dir), path.join(dir, 'numlab-backend'));
  assert.deepEqual(match.calls.at(-1), ['tar', '-xf']);
});

test('CLI rejects a supplied source directory before preparing a fixture', () => {
  const result = spawnSync(process.execPath,
    [path.join(__dirname, 'rehearse-recovery.cjs'), __dirname], { encoding: 'utf8' });
  assert.equal(result.status, 1);
  assert.match(result.stderr, /prepares its own verified historical artifact/);
});

test('historical process gets only allowed platform variables and only the fixture socket', () => {
  assert.deepEqual(toolEnvironment({
    Path: '/bin', TEMP: '/tmp', DATABASE_URL: 'unexpected', DIRECT_DATABASE_URL: 'unexpected',
    NODE_OPTIONS: 'unexpected', PGHOST: 'unexpected', NPM_TOKEN: 'unexpected', PRISMA_SCHEMA_ENGINE_BINARY: 'unexpected',
    APPLICATION_KEY: 'unexpected',
  }), { Path: '/bin', TEMP: '/tmp' });
  const calls = [];
  const connect = fixtureConnector((...args) => calls.push(args), 54321);
  connect(54321, '127.0.0.1');
  connect([{ host: '127.0.0.1', port: 54321 }]);
  for (const options of [
    { host: '192.0.2.1', port: 54321 }, { host: 'localhost', port: 54321 },
    { host: '127.0.0.1', port: 5432 }, { path: 'other.sock' },
  ]) {
    assert.throws(() => connect(options), /only connect to the disposable/);
  }
  assert.equal(calls.length, 2);
});

test('database identity must match the fixture address, port, data directory, role, and TLS', () => {
  const data = fs.realpathSync(os.tmpdir());
  const row = { address: '127.0.0.1', port: 54321, database: 'upgrade', role: 'numlab_fixture', tls: true, directory: data };
  assert.doesNotThrow(() => assertFixtureIdentity(row, data, 54321, 'upgrade'));
  for (const changed of [{ address: '192.0.2.1' }, { port: 5432 }, { database: 'other' },
    { role: 'other' }, { tls: false }, { directory: root }]) {
    assert.throws(() => assertFixtureIdentity({ ...row, ...changed }, data, 54321, 'upgrade'));
  }
});

test('startup failure detects and stops a late fixture server at the exact data directory', async () => {
  const data = path.join(os.tmpdir(), 'known-fixture', 'data');
  const failure = Object.assign(new Error('pg_ctl startup timeout'), { status: 1 });
  const calls = [];
  let status = 0;
  await assert.rejects(withFixtureServer((program, args) => {
    assert.equal(program, 'pg_ctl');
    assert.deepEqual(args.slice(0, 2), ['-D', data]);
    calls.push(args.at(-1));
    if (args.includes('start')) throw failure;
    if (args.includes('status') && ++status !== 2) throw { status: 3 };
  }, data, 'fixture.log', assert.fail, async () => {}), (error) => error === failure);
  assert.deepEqual(calls, ['start', 'status', 'status', 'stop', 'status']);
});

test('startup failure with no fixture server never issues a stop command', async () => {
  const data = path.join(os.tmpdir(), 'known-fixture', 'data');
  const calls = [];
  await assert.rejects(withFixtureServer((_program, args) => {
    assert.deepEqual(args.slice(0, 2), ['-D', data]);
    calls.push(args.at(-1));
    if (args.includes('start')) throw new Error('startup failed');
    assert.equal(args.at(-1), 'status');
    throw { status: 3 };
  }, data, 'fixture.log', assert.fail, async () => {}), /startup failed/);
  assert.deepEqual(calls, ['start', ...Array(11).fill('status')]);
});

test('upgrade compares seeded rows and relationships independently of migration history', () => {
  const before = [[{ id: 'user' }], [{ id: 'token', user_id: 'user' }], [{ id: 'run', user_id: 'user' }],
    [{ id: 'explanation', solver_run_id: 'run' }], [{ id: 'prior-migration' }]];
  const after = structuredClone(before);
  after[1][0].session_id = 'token';
  after[4].push({ id: 'new-migration' });
  assert.doesNotThrow(() => assertUpgradePreserved(before, after));
  assert.throws(() => assertUpgradePreserved(before, [[], ...after.slice(1)]), /lost pre-upgrade/);
  after[3][0].solver_run_id = 'wrong';
  assert.throws(() => assertUpgradePreserved(before, after), /relationships/);
});

test('database restore verification and both historical API checks are independent of app-only failure', async () => {
  const steps = [];
  const failure = new Error('app-only rollback failed');
  await assert.rejects(verifyRollback(() => steps.push('restore'), () => steps.push('prepare'),
    [() => { steps.push('app-only'); throw failure; }, () => steps.push('restored-app')]),
  (error) => error instanceof AggregateError && error.errors[0] === failure);
  assert.deepEqual(steps, ['restore', 'prepare', 'app-only', 'restored-app']);
});

test('recovery guide separates the disposable rehearsal from target recovery prerequisites', () => {
  const guide = fs.readFileSync(path.join(root, 'docs/engineering/RECOVERY.md'), 'utf8');
  const [rehearsal, target] = guide.split(/^## Target recovery prerequisites\s*$/m);
  assert.ok(target, 'Missing target recovery prerequisites');
  assert.match(rehearsal, /^## Disposable PostgreSQL rehearsal$/m);
  assert.match(rehearsal, /^node numlab-backend\/tools\/rehearse-recovery\.cjs$/m);
  assert.match(target, /Hash the archive/);
  assert.match(target, /restoring into a separate empty\s+database/);
  assert.match(target, /app-only rollback/);
  assert.match(target, /reconcile later writes/);
});

test('historical dependency preparation can fail after independent restore verification', async () => {
  const steps = [];
  const failure = new Error('historical dependencies unavailable');
  await assert.rejects(verifyRollback(() => steps.push('restore'), () => {
    steps.push('prepare');
    throw failure;
  }, [assert.fail]), (error) => error === failure);
  assert.deepEqual(steps, ['restore', 'prepare']);
});
