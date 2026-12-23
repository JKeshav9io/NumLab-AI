# Database recovery rehearsal

## Disposable PostgreSQL rehearsal

Use Node 22.21, npm, Git, tar, OpenSSL, and PostgreSQL 17 client and server
binaries on PATH. Run as a local user who can initialize a temporary
cluster. On Windows, use OpenSSL from Git for Windows and the PostgreSQL
bin directory.

The rehearsal accepts no source directory, database URL, or existing cluster.
It creates a loopback-only PostgreSQL fixture with generated credentials and
a temporary CA. Before writes it checks the connected server's address,
port, role, database, TLS state, and data directory against the fixture.

It extracts `fab08cc11aa8bf1a4999c1b186d6c60153f89fb0`, the revision before
the last two baseline migrations, from a Git archive with a verified commit
ID. It installs the historical dependencies in the temporary tree, adding
the exact versions of three dependencies omitted by the old manifest. The
historical process receives a controlled environment and its PostgreSQL
connection is restricted to the disposable listener. Source downloads and
dependency installation may require npm registry access.

```sh
(cd numlab-backend && npm ci --include=dev --no-audit && npm exec --offline -- prisma generate) || exit 1
node numlab-backend/tools/rehearse-recovery.cjs
```

Run the tests without starting PostgreSQL with
`node --test numlab-backend/tools/rehearse-recovery.test.cjs`.

The rehearsal checks fresh migrations and drift, TLS acceptance and
rejection, the history and refresh-session backfills, SQL-only indexes,
and preservation of seeded rows and relationships through upgrade. It
verifies the archive digest and independently restores the pre-upgrade
rows and migration history before exercising the historical API. Startup
failure checks the exact fixture server and stops it if it started. On
failure, inspect retained local diagnostics before removing the generated
directory. Fixture timings do not establish a target recovery time objective.

## Target recovery prerequisites

- The release operator records the approved SHA, run, artifact hashes, endpoint,
  configuration version, and prior release. Verify `NODE_ENV=production`,
  `TRUSTED_PROXY_CIDRS`, `CORS_ALLOWED_ORIGINS`, and the public health probes.
  Confirm the topology and runtime database pool budget.
- The database owner confirms the deployed migration history, database version,
  backup access, write volume and acceptable recovery point and recovery time.
  Use `sslmode=verify-full` in both runtime and direct migration URLs. A
  private CA can require `sslrootcert` for node-postgres and `sslcert` for
  Prisma Migrate. Confirm both against the deployment runner before rollout.
- Hash the archive and store the digest with the backup metadata. Inspect the
  archive with `pg_restore --list`. Rehearse restoring into a separate empty
  database with `pg_restore --single-transaction --exit-on-error` where
  capacity permits. Check roles, ownership, grants, extensions and managed
  backup retention separately. The fixture restore skips ownership and grants.
  [PostgreSQL dump documentation](https://www.postgresql.org/docs/17/app-pgdump.html) ·
  [PostgreSQL restore documentation](https://www.postgresql.org/docs/17/app-pgrestore.html)
- Review the pending SQL and locking behavior with representative data volumes.
  History summary and refresh-session migrations rewrite existing rows. An
  ordinary index build can block writes, and a new unique constraint can fail
  on existing duplicates. Compare migration history and SQL-only index
  definitions before and after a single-runner rehearsal.
- The incident lead coordinates traffic and write suspension with the release
  operator and database owner. Test the previous application with the newer
  schema before approving an app-only rollback. If a database restore is
  required, record the recovery point and reconcile later writes before
  switching traffic to the separately verified recovery target.
