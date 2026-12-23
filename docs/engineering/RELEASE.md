
# Verification, release and rollback

## GitHub verification

[`Verification`](../../.github/workflows/verification.yml) runs for pull
requests targeting `main`, pushes to `main`, and manual dispatch. It also
handles the `merge_group` event if a merge queue is enabled.
The three jobs run in parallel.

| Job | Required checks |
|---|---|
| Backend verification | Audit production npm dependencies and fail on high or critical advisories. Install the lockfile with `npm ci`, parse and lint the CommonJS sources, validate Prisma, apply every migration to fresh UTF-8 PostgreSQL 17, check schema drift, generate the client, and run the full Jest suite once. The suite covers numerical methods, caches and API integration. |
| Flutter verification | Enforce the committed lockfile, run static analysis and the default Flutter suite, then build the JavaScript web release and the Android App Bundle once each. The Android build uses Java 17 and a disposable signing key. Both builds use a fixture API URL. |
| Flutter dependencies and secret exposure | Audit the Flutter lockfile with OSV-Scanner, deny tracked environment and signing files, and scan the candidate's reachable Git history with Gitleaks. Secret findings are redacted, including for secrets deleted by a later commit. |

The final `Release verification` job succeeds only when all three verification
jobs succeed. A failed, skipped, or cancelled dependency prevents a passing
gate. A cancelled workflow also provides no successful release evidence.

### Required check on main

The repository's [active ruleset](https://github.com/JKeshav9io/NumLab-AI/rules/30198244)
targets `refs/heads/main`, requires a pull request, and blocks force pushes and
deletion of `main`. It requires the exact status check **Release verification**
from **GitHub Actions** and requires the PR branch to be up to date before
merging. Use the check name shown by GitHub for the job. `Verification` is the
workflow name used to find its runs.

Repository administrators manage these settings under **Settings → Rules →
Rulesets**. Review workflow and release policy changes in their PRs. Keep tag
creation and release publishing limited to authorized release maintainers.

The workflow caches npm downloads, the Flutter SDK, pub downloads, and Gradle
dependencies. It cancels superseded runs on a branch or pull request. It runs
with read-only repository access and uses an isolated database and test AI
configuration. CI builds are verification output. Production packaging and
deployment require a release operator.

OSV-Scanner checks the full Flutter lockfile, including development packages.
The [supported lockfile formats](https://google.github.io/osv-scanner/supported-languages-and-lockfiles/)
include `pubspec.lock`.

## Release from a verified commit

1. Select a full commit SHA reachable from the current `origin/main`. Find a
   successful `Verification` push run on `main` or a manual-dispatch run whose
   `headSha` matches it. The `Release verification` job must also have
   succeeded. PR and merge-queue runs verify proposed merges. Use a push or
   manual-dispatch run to approve packaging the selected commit.

   If the commit lacks a successful run, use **Actions → Verification → Run
   workflow** or `gh workflow run verification.yml --repo "$RELEASE_REPO"
   --ref "$RELEASE_REF"`. Select `main` when it points to the exact commit, or
   a branch or tag at that commit that contains the workflow. Wait for the
   gate to succeed and verify the run's actual SHA. Record the full SHA, run
   ID, and run URL.

   ```sh
   RELEASE_REPO=JKeshav9io/NumLab-AI
   git fetch origin --prune || exit 1
   resolved_sha=$(git rev-parse --verify "$RELEASE_SHA^{commit}") || exit 1
   test "$resolved_sha" = "$RELEASE_SHA" || exit 1
   git merge-base --is-ancestor "$RELEASE_SHA" origin/main || exit 1
   gh run list --repo "$RELEASE_REPO" --workflow verification.yml --commit "$RELEASE_SHA" \
     --json databaseId,headSha,event,conclusion,url || exit 1

   # Set VERIFICATION_RUN_ID to the databaseId of the selected run.
   case "$VERIFICATION_RUN_ID" in
     ''|*[!0-9]*) exit 1 ;;
   esac
   verified_sha=$(gh api "repos/$RELEASE_REPO/actions/runs/$VERIFICATION_RUN_ID" \
     --jq 'select(.path == ".github/workflows/verification.yml"
       and .status == "completed" and .conclusion == "success"
       and ((.event == "push" and .head_branch == "main") or .event == "workflow_dispatch"))
       | .head_sha') || exit 1
   test "$verified_sha" = "$RELEASE_SHA" || exit 1
   gate_count=$(gh run view "$VERIFICATION_RUN_ID" --repo "$RELEASE_REPO" --json jobs \
     --jq '[.jobs[] | select(.name == "Release verification" and .conclusion == "success")] | length') || exit 1
   test "$gate_count" = 1 || exit 1
   ```

2. Check out that SHA in a clean release workspace. Confirm access to the last
   verified backend and web artifacts, the last Android release, and a usable
   PostgreSQL backup. Review pending migrations and rehearse their upgrade
   from the currently deployed schema against a restored copy. Confirm the
   release runner trusts the production database CA. If the migration would
   prevent the previous app from running, agree on a compatible rollout or
   explicit recovery plan before applying it.

3. Build the deployable output from that same SHA using Node 22.21.0 and
   Flutter 3.35.3. Supply `API_BASE_URL` as the approved versioned HTTPS URL.
   Inject database URLs, JWT and provider credentials through the runtime's
   secret store. Supply Android key material and signing passwords in the
   trusted release environment through the documented signing variables.
   Keep shell tracing disabled when handling credentials. Record artifact
   checksums, the expected Android upload certificate fingerprint, and the
   deployed configuration version without recording credential values. Package
   the web and Android artifacts with the release profile described below.

   ```sh
   # From numlab-backend
   npm ci --include=dev --no-audit
   npm audit --omit=dev --audit-level=high
   npm exec --offline -- prisma generate
   ```

4. After release approval, use a single authorized migration runner with the
   release configuration and trusted direct database connection. Start the
   backend only after migrations succeed. Verify the external HTTPS API and
   the controlled proxy before publishing the web artifact or promoting the
   Android rollout. Keep the API in the documented single-process topology
   until shared quota enforcement is available.

   Review the first status output before applying migrations. A nonzero status
   can mean the expected release migrations are pending. Investigate failed or
   divergent migration history before continuing. The final status must pass.

   ```sh
   # From numlab-backend on the migration runner
   npm exec --offline -- prisma migrate status
   npm exec --offline -- prisma migrate deploy
   npm exec --offline -- prisma migrate status
   ```

5. Check `/live` and `/ready` through the target infrastructure. Smoke-test
   login, a saved solve, history, PDF delivery, and one AI stream with an
   authorized test account. Confirm CORS from the approved web origin. Watch
   server errors, readiness, database saturation and provider spend during
   rollout. The two opt-in Flutter history tests, live-provider checks, and
   native device checks require a separate environment.

## Verify workflow artifacts

Download artifacts from the run whose full SHA and successful gate you
verified. The backend artifact is a source archive with locked dependencies
and migrations represented by the repository manifests. Install dependencies
and generate the Prisma client on the target platform. The Flutter artifact
contains web and Android outputs built against `https://api.example.com/api/v1`
with a disposable Android signer.

```sh
for target in backend frontend; do
  gh run download "$VERIFICATION_RUN_ID" --repo "$RELEASE_REPO" \
    --name "numlab-$target-fixture-$RELEASE_SHA" --dir "verified-$target" || exit 1
  bash .github/scripts/release-artifacts.sh verify "$target" fixture "$RELEASE_SHA" \
    "verified-$target" || exit 1
done
```

The script uses Bash, GNU tar and coreutils. Frontend packaging also uses
Flutter, JDK signing tools and OpenSSL. Verification checks `BUILD_INFO` and the exact
directory inventory, then recomputes SHA-256 for metadata and each payload. Record the successful run URL and manifest with the release
record. Generate each package in a new output directory.

Frontend packaging extracts the requested commit into a clean temporary
directory, enforces `pubspec.lock`, and builds web and Android once there.
Any existing Flutter output in the release checkout is outside that build.
The fixture profile generates its own disposable signer and uses the fixture
API endpoint. Each fixture run generates a new certificate and signed bundle.

For release packaging, use the authorized runner and export the approved
`API_BASE_URL` and `NUMLAB_ANDROID_RELEASE_CERTIFICATE`. The latter is a path
to the approved public Android upload certificate obtained independently of
the build or bundle. Supply `NUMLAB_ANDROID_STORE_FILE`,
`NUMLAB_ANDROID_STORE_PASSWORD`, `NUMLAB_ANDROID_KEY_ALIAS`, and
`NUMLAB_ANDROID_KEY_PASSWORD` through the release signing environment. The
packager rejects the disposable fixture signer and requires the signed bundle
to match the approved certificate. Use the same independently obtained public
certificate when verifying a release package.

```sh
bash .github/scripts/release-artifacts.sh package backend release "$RELEASE_SHA" "$BACKEND_OUTPUT"
bash .github/scripts/release-artifacts.sh package frontend release "$RELEASE_SHA" "$FRONTEND_OUTPUT"
bash .github/scripts/release-artifacts.sh verify frontend release "$RELEASE_SHA" "$FRONTEND_OUTPUT"
```

## Rollback

1. Pause promotion and remove the affected revision from traffic. Record
   the symptoms, release SHA, applied migrations, and the last known good
   release's SHA, verification run, and artifact checksums.
2. If the database remains compatible, restore the previous verified backend,
   web artifact and matching runtime configuration. Restore the web asset set
   atomically and invalidate affected CDN entries. Pause the Android rollout.
   For installs already upgraded, ship a compatible corrective bundle with a
   higher version code through the store's normal process.
3. If the previous app cannot use the migrated schema, stop writes while
   deciding whether to roll forward or restore the database. Prefer a tested
   forward repair when it can preserve committed data. Restore to a verified
   point only with the database owner's approval and an accounting of writes
   made since that point. Keep migration history and application versions in
   sync. Avoid resetting the production database or editing applied migrations.
4. Recheck readiness, the proxy, authentication, a saved solve, history and
   PDF delivery. Confirm error rates recover before reopening promotion.

See the [backend runtime setup](../../numlab-backend/README.md#production-runtime)
and [frontend signing instructions](../../numlab-frontend/README.md#release-builds)
for configuration details. GitHub documents how to
[require status checks in rulesets](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/available-rules-for-rulesets#require-status-checks-to-pass).
