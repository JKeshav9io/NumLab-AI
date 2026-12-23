# Database recovery rehearsal

## Disposable PostgreSQL rehearsal

Use Node 22.21, OpenSSL, and PostgreSQL 17 client and server binaries on
`PATH`. Run as a local user who can initialize a temporary cluster. On
Windows, use OpenSSL from Git for Windows and the PostgreSQL `bin` directory.
The rehearsal starts a new loopback-only PostgreSQL instance with independent
credentials and a temporary CA. It accepts no database URL or existing cluster.

The historical comparison is `fab08cc11aa8bf1a4999c1b186d6c60153f89fb0`,
the revision immediately before the last two baseline migrations. Build it
in a temporary directory. The rehearsal runs its Express app on loopback
because its historical launcher binds to all interfaces. The archived source
imports three packages that its manifest omitted. Install the exact versions
below in the temporary copy. This reconstructs a testable historical app
without modifying its source. The original archive cannot start unmodified.

```sh
PRIOR_SHA=fab08cc11aa8bf1a4999c1b186d6c60153f89fb0
prior_dir=$(mktemp -d) || exit 1
git archive --format=tar --output="$prior_dir/prior.tar" "$PRIOR_SHA" numlab-backend || exit 1
tar -xf "$prior_dir/prior.tar" -C "$prior_dir" || exit 1
(
  cd "$prior_dir/numlab-backend" || exit 1
  npm install --save-exact --no-audit @prisma/adapter-pg@7.10.0 bcrypt@6.0.0 compression@1.8.2 &&
    npm exec --offline -- prisma generate --config prisma7.config.ts
) || exit 1
(
  cd numlab-backend || exit 1
  npm ci --include=dev --no-audit && npm exec --offline -- prisma generate
) || exit 1
node numlab-backend/tools/rehearse-recovery.cjs "$prior_dir/numlab-backend"
```

The script checks clean migration and drift, verifies TLS rejection and
acceptance, exercises the history and refresh-session backfills, checks
SQL-only indexes, and compares restored application rows and migration
history with the pre-upgrade state. It verifies the current and historical
API through a loopback HTTPS proxy. On failure, review the retained fixture
diagnostics before removing its generated directory. Fixture timings do not
establish a target recovery time objective.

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
