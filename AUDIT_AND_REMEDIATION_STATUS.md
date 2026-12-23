# NumLab AI audit and remediation status

| Finding | Original severity | Status | Verification | Remaining gap |
|---|---|---|---|---|
| OPS-01 | High | P | Latest local disposable rehearsal exited 0. Upgrade, verified backup, independent restore, both historical API checks and fixture cleanup passed. | Target backup, restore and rollback, actual prior artifact and recovery objectives. |

## OPS-01 recovery evidence

### Latest completed disposable rehearsal

The full rehearsal exited 0 on PostgreSQL 17.10. Fresh migrations and strict
TLS passed, and seeded rows and relationships survived the populated upgrade.
Backup and archive inspection took 1,279 ms. The backup SHA-256 was
`f45dd26461e8bfebc067b366845d4ea6a865d84d91b38759d8fac89ffd17c437`.
The independent restore matched pre-upgrade rows and migration history in
4,089 ms. The historical API passed on the upgraded and restored schemas.
PostgreSQL stopped, and the PID file and temporary files were removed.
Target and production recovery remain unverified.

### Earlier disposable verification

PostgreSQL 17.10 used loopback, SCRAM credentials and an ephemeral CA.
Prisma rejected the untrusted CA with `P1011` and deployed all 11 migrations
over verified TLS with zero drift. The current API passed liveness, readiness,
CORS, registration and login, saved solve, history and PDF checks through a
local HTTPS proxy. The populated path checked the history summary and refresh
session backfills and all three new session and explanation indexes.

Backup and archive inspection took 492 ms. The SHA-256 was
`b0aabcc13c7bd74131cde92cb57baa8393ed408960b383fce85231b3b7429e76`.
The rehearsal verified the digest before restoring into a separate empty
database. All four application table snapshots and Prisma migration rows
matched the pre-upgrade state. Restore through verified historical API
smoke took 8,869 ms for this fixture. The historical API passed on both the
11-migration upgraded and nine-migration restored schema.

The unmodified historical archive at `fab08cc` omitted three runtime
dependencies. The test used unchanged historical application source with
those dependencies supplied only in its temporary copy. The actual deployed
prior artifact, target backups and write reconciliation, proxy, credentials
and production signing remain operator checks.

[Recovery rehearsal and target prerequisites](docs/engineering/RECOVERY.md)
