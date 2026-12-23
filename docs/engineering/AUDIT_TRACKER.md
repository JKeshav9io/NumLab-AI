# Audit tracker

Baseline from Phase 1 at `a9be4d7` with local changes. Independently reviewed
on 2026-12-21 against the full local release candidate. Older line references
point to the original snapshot.
B = numlab-backend,
F = numlab-frontend. For brevity b = B/src, f = F/lib, S = b/modules/solvers,
E = b/modules/explanations, W = f/features/solvers/presentation/widgets/result.

Kind D = confirmed defect, R = potential risk, G = verification gap.
Severity C/H/M/L = Critical/High/Medium/Low. Ratings reflect audit priority.
Status U = unresolved, P = partially resolved, I = implemented but unverified,
V = resolved and verified. Update the affected row in place. For P record
remaining work, for I the missing check, for V the passing check and revision
or date. A risk ruled out by evidence may close with the supporting check.

## Security and rate limits

| Finding ID | Original severity | Kind | Current status | Implementation evidence | Verification evidence | Remaining risk |
|---|---|---|---|---|---|---|
| SEC-01 | C | D | P | CI audits the locked npm production tree and Flutter lockfile. Prisma 7.10.1 temporarily overrides mysql2 to 3.25.0 for [GHSA-f763-mv98-7rv9](https://github.com/advisories/GHSA-f763-mv98-7rv9). | The hosted production audit found zero vulnerabilities, and OSV found no issues in 103 Flutter lockfile packages. | Follow up on the previously reported development advisories and remove the override when Prisma pins a patched mysql2 release. |
| SEC-02 | H | D | V | The shared error handler selects safe public 5xx messages. Readiness uses a fixed status envelope. | Backend security and runtime suites passed. Real database outage returned a sanitized protected-route 500 and readiness 503. | Check proxy and observability configuration for separate error disclosures. |
| SEC-03 | M | R | V | Production origins are exact HTTPS origins. The production API checks the trusted forwarding header. | Browser origin policy tests passed for rejection, allowed preflight, and independent auth. | Verify the deployed frontend origin and edge forwarding in staging. |
| SEC-04 | M | R | V | Pino selects fields by type and code. Flutter logging uses method, route category and transport status. | Backend security tests and Flutter logging-interceptor tests passed. | Reverse proxy, host and external log sinks are outside the local checks. Measure always-on DB timing log volume. |
| SEC-05 | M | D | V | Refresh rows use the signed expiry. Rotation rechecks expiry after locking the account. | Auth API tests passed with configured TTL, stored token expiry and expiry during refresh. | Confirm production refresh TTL matches the session policy. |
| SEC-06 | H | D | P | Gradle requires an upload keystore and non-debug alias. The main Android manifest disables cleartext traffic. | The fresh Android bundle built and `jarsigner` verified it. The signer was the disposable audit certificate. The original remediation tested missing signing inputs. | Confirm the real upload certificate, store configuration and device release. |
| SEC-07 | H | D | V | Access JWTs require an active stored session. Refresh and logout serialize on the user row. The partial unique index permits one active row per session. | Auth race and revocation tests passed. The audit catalog confirms the index, and localhost HTTP verified refresh rotation and logout. | Requests admitted before revocation can finish. Offline logout only has immediate local effect. |
| SEC-08 | M | D | V | Registration and password verification enforce bcrypt's 72-byte UTF-8 boundary. | Auth API tests passed for multibyte passwords and excess length. | Legacy credentials that relied on truncation can require recovery. |
| SEC-09 | H | D | V | Authenticated history and report queries use both resource ID and owner ID. Profile operations derive identity from the authenticated user. | History, profile and PDF suites passed. Local HTTP confirmed another account gets 404 for the same run and PDF. | Repeat the ownership smoke test through the deployment proxy. |
| SEC-10 | H | D | P | Flutter tracks the auth generation and credential identity, coalesces refresh, replays once and stores the pair together. | Auth, storage, interceptor and app-flow tests passed in the Flutter suite. | Verify release storage, interleaved refresh and logout in real browser tabs and on a device. |
| SEC-11 | H | D | P | Production config rejects missing settings, requires PostgreSQL TLS, defaults the bind address to loopback and checks trusted HTTPS forwarding. | Local production Node connected over verified TLS and rejected untrusted forwarding. Prisma CLI returned P1011 against the local CA. | Verify CLI trust, migration status and the actual public proxy before rollout. |
| SEC-12 | H | R | V | CI rejects tracked environment and signing files and scans reachable Git history with pinned, redacted Gitleaks. Security is required by the release gate. | On the first verified main SHA the credential-file check passed and Gitleaks found no leaks in 174 reachable commits. The active main ruleset requires the GitHub Actions gate. See [hosted verification](#hosted-verification-on-main). | ? |
| RATE-01 | H | D | V | IP, account and concurrency policies are wired to auth, solving, AI, reports, history and health. | Rate-limit tests passed. A guest fixture returned 429 with Retry-After after its configured allowance. | Tune limits for the target workload and verify the proxy's source IP behavior. |
| RATE-02 | H | R | P | Quota counters, heavy compute admission and provider attempt counters are process-local. | Rate-limit tests and loopback HTTP returned the configured allowances. | Deploy a single process or add verified shared enforcement. Size and test the proxy and provider budget. |
| RATE-03 | M | D | V | The window store bounds keys per policy and expires entries by insertion order. Failed admission does not consume a second quota. | Store expiry, saturation and atomic-admission tests passed. | Check denied admissions and memory under target traffic. |
| RATE-04 | M | D | V | Rate-limit errors include Retry-After. Initial SSE admission failures use the standard HTTP response. | API rate-limit and streaming tests passed for normal and stream-specific rejection. | Confirm the reverse proxy preserves Retry-After and streaming status behavior. |
| AI-01 | H | D | V | The prompt builder projects numerical data, separates it from fixed instructions and caps bytes. Provider transports bound input and require explicit completion. | Prompt, malformed response, oversized body and terminal-event tests passed. | Verify the real provider's completion wire format and data handling before enabling public AI traffic. |
| AI-02 | H | D | V | Both transports have deadlines. Shared tasks cancel when the last caller leaves, retries are restricted, and the circuit permits one recovery probe. | Resilience suites passed. The HTTP provider fixture confirmed coalescing, cache reuse, cancellation and an unavailable provider response. | The external provider and production proxy have no live verification. |

## Performance, reliability and operations

| Finding ID | Original severity | Kind | Current status | Implementation evidence | Verification evidence | Remaining risk |
|---|---|---|---|---|---|---|
| PERF-01 | H | R | P | Expression parsing and evaluation have work caps. ODE and integration steps, matrix order, iterative work and tabular inputs are bounded. | Resource, rate-limit and numerical tests passed. Local HTTP verified 27 valid and 27 invalid solver requests, plus oversized cases. | Measure admitted concurrent work, CPU and tail latency on target infrastructure. |
| PERF-02 | H | R | P | Linear formulas and long numerical traces use bounded construction. Gaussian elimination limits matrix snapshots. | Current profiler produced stable JSON sizes and timing close to the previous optimized run. Numerical and resource tests passed. | Synchronous execution still shares the event loop. Production concurrency and peak memory are unmeasured. |
| PERF-03 | H | D | V | A single provider deadline covers fetch, body consumption and retry backoff. | JSON/SSE stalled body and timeout tests passed. A local HTTP fixture exercised network interruption. | Test real provider deadlines and proxy idle timeouts together. |
| PERF-04 | M | D | P | The report query checks ownership and source bytes in PostgreSQL. PDF generation and delivery enforce page, byte and deadline limits. | Report ownership, bounds and PDF.js layout tests passed. The local HTTP journey downloaded and parsed the PDF. | Concurrent downloads on the target and real save/share behavior remain unverified. |
| PERF-05 | M | R | P | The history query pages over index keys, fetches summaries for the page, and computes the exact total in one statement. | Repository and history API tests passed. Local HTTP and live Flutter exercised pagination; prior deep-page measurements remain recorded. | High offsets and exact totals can still scan many index entries. Measure target data distribution. |
| PERF-06 | M | R | P | History detail supports opt-in explanation pagination. The current Flutter data source sends neither limit nor offset for detail. | History tests verify owner filtering, ordering and legacy and paginated response shapes. | Legacy raw solver results and full explanation lists can still generate large responses. |
| PERF-07 | M | D | V | A scoped in-flight task remains published until provider work and persistence settle. | Coalescing tests passed. Concurrent local HTTP calls shared one provider request and reused the cached response. | Deduplication is process-local. Reassess before adding replicas. |
| PERF-08 | M | R | V | Liveness is independent of PostgreSQL. Readiness and the health alias share a bounded probe. | Production-mode local database stop/restart returned liveness 200 and readiness/health 503, then recovered. | Validate probe routes and thresholds on the actual host. |
| REL-01 | H | R | P | Startup validates PostgreSQL before binding. Liveness and readiness report separate conditions. | Production-mode API started over TLS, refused startup during a real local outage and recovered after restart. | Confirm production credentials, supervisor and first startup against the migrated target. |
| REL-02 | H | R | V | Production configuration requires an explicit provider key, requires HTTPS for the provider URL and skips dotenv loading. | Configuration tests passed. The local production smoke used fixture values and the provider transport was exercised separately. | Verify the real model, credential permissions and usage limits. |
| REL-03 | M | R | P | The Prisma adapter uses a configured pool cap and a connection/acquisition timeout. Protected routes do their session lookup before feature admission. | Database and readiness tests passed; a prior pool-cap fixture checked four concurrent queries with one connection. | Set the target connection budget, inspect queued auth lookups, and verify database query and acquisition deadlines under load. |
| REL-04 | M | G | P | The cleanup worker handles one materialized batch of up to 500 expired rows per table and waits for both token and AI cleanup. | Concurrent cleanup, linked explanation retention and shutdown tests passed. | Monitor backlog and run intervals on target. Solver-run retention is tracked separately. |
| REL-05 | M | R | P | AI tracks shared work through the persistence attempt. Shutdown waits for tracked work and the cleanup worker. | SSE cancellation and runtime drain tests passed. Local production shutdown completed after the outage check. | Exercise slow dependency and shutdown paths with target supervisor timing. |
| REL-06 | M | R | P | Shutdown closes the listener, drains connected requests, force-closes remaining sockets at the deadline and bounds process shutdown. | Runtime tests passed for an admitted connected write and cancelled SSE. The production-mode local process recovered from a database outage. | Only AI tasks are explicitly registered as background work. Verify already disconnected non-AI work and forced shutdown on target. |
| REL-07 | M | R | U | Successful identical solver submissions are separate writes. The API has no replay key. | Concurrent identical local solves returned distinct run IDs, as the current contract permits. | Define retry and idempotency semantics before deduplicating writes or relying on retries across network failures. |
| OPS-01 | H | G | P | The [recovery guide](RECOVERY.md) covers the disposable PostgreSQL rehearsal and target recovery prerequisites. | Latest local disposable rehearsal exited 0. Seeded rows and relationships survived upgrade, SHA-256-verified restore matched pre-upgrade rows and migration history, and the historical API passed on both schemas. PostgreSQL shutdown and cleanup were verified. The historical app required three missing dependencies supplied in its temporary copy. [Recovery evidence](../../AUDIT_AND_REMEDIATION_STATUS.md#ops-01-recovery-evidence). | Verify the real prior artifact and target backup, restore, migration locks, write reconciliation and rollback responsibilities. |
| OPS-02 | H | G | U | Health and structured logs provide signals. The candidate has no verified target alerts, backup or restore evidence. | Local outage smoke checked the API states only. No target alert or restore was run. | Prove paging, backup restore, rollback and incident response on the target. |

## Client, hygiene and verification

| Finding ID | Original severity | Kind | Current status | Implementation evidence | Verification evidence | Remaining risk |
|---|---|---|---|---|---|---|
| FE-01 | M | D | V | The result table reads map rows directly and builds visible rows lazily. | Result widget and workspace tests passed. The earlier row-preparation benchmark isolated the removed copies. | The isolated benchmark does not establish app frame time. |
| FE-02 | M | R | U | The active iteration panel builds cards lazily, then gives the same records to a separate numeric table. | Widget coverage passed. No current frame or rebuild investigation was performed. | Measure redundant processing with long traces before changing the view. |
| FE-03 | M | R | P | Production result screens use SolverIterationPanel. SolverIterationsView has only three legacy test callers. | Source reference search and solver result widget tests passed. | The unused eager renderer remains. Port its coverage to the active path before removal. |
| FE-04 | M | G | P | The web release compiles and tree-shakes fonts. The Android release bundle builds with a fixture signing key. | Fresh release build evidence below records actual artifact sizes. | Measure compressed transfer size, performance and web vitals from the deployed origin. |
| FE-05 | L | R | P | The direct cupertino_icons dependency remains, although app and test code has no CupertinoIcons references. | Source search confirmed no direct references. The web build tree-shakes its font to 1,472 bytes. | Small unused asset and dependency remain. |
| UX-01 | M | R | P | Release builds require an explicit endpoint. Startup validates HTTPS and the versioned API path. Native release disables cleartext. | API constants tests passed. Positive fixture-endpoint builds and release configuration checks are recorded below. | Verify the real endpoint, certificate and signed store build. |
| UX-02 | M | G | P | Flutter maintains separate request deadlines and exposes retryable error states for AI, history and PDF. | Timeout and retry tests passed. Opt-in history tests exercise actual connection refusal and recovery; the provider fixture exercised an SSE disconnect. | Repeat offline and recovery checks against deployed services on browser and phone. |
| UX-03 | M | D | V | Current discovery, result labels and Back behavior are covered by the explanation UI suites. | Previously failing app-flow and result-view tests passed in the full Flutter run. | Real external provider behavior is a separate release check. |
| UX-04 | L | D | V | The web title, description and manifest use NumLab AI product metadata. | HTML inspection, manifest parsing and loaded Chrome release confirm the metadata. | Verify published asset caching and final store listing. |
| UX-05 | L | D | V | The unused dashboard breakpoint was removed. The shell still uses the active navigation breakpoint and width constraints. | Reference search and responsive shell widget tests passed. | Broader device layout coverage remains under UX-06. |
| UX-06 | M | G | P | The expanded workspace tabs use the actual button padding in sizing. The shell supports responsive navigation and text scaling. | The targeted 360 px and 3? text tests passed. Chrome release rendering is recorded below. | Verify assistive technology, native IME, and larger result varieties. |
| UX-07 | H | D | P | Home owns primary destinations in GoRouter. Workspace Back returns to Input while retaining solver values. | Flutter shell tests passed for pop, scroll, overlays, auth and root handling. Chrome covers browser URL history and workspace Back. | Android back gesture verification is pending manual test. |
| HY-01 | M | R | V | Shared ignore rules now cover local planning, assistant settings and personal notes. | git check-ignore matched every required sentinel. No tracked files matched the listed local paths. | Keep future local materials excluded from release commits. |
| HY-02 | M | G | P | Profile acceptance and the browser fixtures are in the working tree but remain untracked. | The Flutter suite picked up local acceptance tests and the browser probe can run locally. Git status confirms the candidate inventory gap. | Include approved release tests and tools in the verified commit. |
| HY-03 | L | R | V | All 19 iOS icon manifest roles have assets; 13 byte hashes reflect reuse across scale roles. | The audit resolved every referenced file and found zero missing assets. | Check actual signing and store asset validation if shipping iOS. |
| HY-04 | L | R | U | The analyzer includes very_good_analysis; flutter_lints remains an unused direct development dependency. | Scoped reference search found no flutter_lints inclusion. Flutter analysis passed with the current configuration. | Remove the unused dependency in a separate change after lockfile and analyzer verification. |
| QA-01 | M | R | V | The candidate CI job invokes Jest without forced exit. The package's local npm test script still forces exit. | 371 tests ran with open-handle detection and exited normally using the CI command. | Use the unforced command for release verification. |
| QA-02 | M | D | V | The shared screenshot-test fixture resolves the Flutter SDK and uses the archive?s exact font filename casing. | Four setups failed on the first hosted Linux run. The corrected fixture passed 82 focused local tests and the full hosted Linux Flutter suite on main. See [hosted verification](#hosted-verification-on-main). | ? |
| QA-03 | M | R | U | The live render test consumes three blocs populated by an earlier test in the same file. | The ordered live suite passed 2/2. With `--plain-name` selecting only the render test, it failed with zero blocs where it expected three. | Independent execution and reordering are unsupported until setup is separated. |
| QA-04 | M | G | P | The release workflow repeats fresh migrations, both default test suites, and both frontend release builds on GitHub-hosted Linux. | On the verified main SHA, 11 migrations applied with zero Prisma drift, 371 backend and 1,695 Flutter tests passed, and fixture web and signed Android builds passed. See [hosted verification](#hosted-verification-on-main). | Verify strict deployment migration and restore, and target release artifacts. |
| DOC-01 | M | D | P | The release guide now describes gates, promotion and rollback. Architecture documents anonymous solver persistence. The About screen version remains hardcoded. | Compared documented commands with the candidate workflow and repeated local verifications. | Confirm operational instructions on target and derive the displayed release version from build metadata. |
| DOC-02 | L | R | V | Reports stream directly from the API. Runtime configuration and examples omit cloud report storage keys. | Configuration reference search and report tests passed. | Check deployed environment templates for stale storage settings. |

## Findings added by the independent audit

| Finding ID | Severity | Kind | Status | Implementation evidence | Verification evidence | Remaining risk |
|---|---|---|---|---|---|---|
| REL-08 | H | R | U | `solvers.service.js` writes full input and output for guest and signed-in solves. `db/cleanup.js` deletes expired tokens and AI cache rows only. `SolverRun` has no retention rule. | Three successful guest requests in the isolated HTTP journey added three unowned solver rows. The architecture explicitly requires the guest insert. | Solve quotas bound request rates, but do not cap storage over time. Define a retention and capacity policy for public traffic, verify cleanup and alerts, and account for the database dependency of guest solves. |
| UX-08 | H | D | U | `AboutNumlabScreen` marks Privacy Policy as a placeholder. Registration is available, but the reviewed app has no discoverable account-deletion request, and `users.routes.js` exposes profile and history operations only. The internal repository operation is soft deletion. | Inspected the app routes, About and account screens, the sign-up flow, and the user API. `profile_sections_test.dart` confirms the legal rows remain placeholders. | Google Play distribution is outside the planned release scope, so its submission requirements do not block this release. The privacy placeholder and lack of an in-app deletion request remain product gaps. Reassess the [Google Play User Data policy](https://support.google.com/googleplay/android-developer/answer/10144311) if distribution plans change. |

## Independent production-readiness audit

**Verdict: NOT READY FOR PRODUCTION.** The audit covered the local candidate,
including its uncommitted changes. The audit changed this tracker only. Of 57
existing findings, 24 are locally resolved, 28 are partial and 5 are open.
The starting counts were 23 resolved, 27 partial and 7 open. Two additional
findings are open above. Local verification cannot close the hosted gate,
production migration trust, deployment, or recovery requirements. Google Play
distribution is outside the planned release scope.

| Verification run | Result |
|---|---|
| `npm audit --omit=dev --audit-level=high` and full npm audit | Production 0, exit 0. Full audit 19 moderate, 0 high or critical, exit 1. No changes made to dependencies. |
| OSV-Scanner, Gitleaks and actionlint | No advisories in 103 Flutter lockfile packages. No leaks across 168 reachable commits or 699 Git-visible candidate files. Workflow static validation passed. |
| `npm run lint`, `prisma validate`, `prisma migrate deploy`, Prisma diff and generate | Lint and schema validation passed. All 11 migrations applied to a fresh PostgreSQL 17.10 database, with zero Prisma drift. Catalog inspection confirmed the active-session unique index and both explanation indexes. |
| `npm exec --offline -- jest --runInBand --detectOpenHandles` | 371 passed, 0 failed, across 34 suites. Exited normally. |
| Standalone local HTTP integration | All 27 persisted solver endpoints and all 27 invalid requests passed. The journey covered registration, expiry with a controlled clock, refresh, logout, profile and history, ownership, concurrency, quota rejection, and PDF download and parsing. The AI provider was a deterministic HTTP fixture for JSON, SSE and interruption. |
| Production-mode Node and strict Prisma CLI | Node connected over verified TLS. A real local database outage verified liveness 200, readiness 503, protected-route safe 500, startup refusal and recovery. Strict Prisma migration status returned `P1011`, exit 1, for the local Windows CA trust path. No deployment-runner trust evidence was available. |
| `flutter pub get --enforce-lockfile`, `flutter analyze --no-pub --fatal-infos`, `flutter test --no-pub --concurrency=2` | Install and analysis passed. 1,695 tests passed, 0 failed and two opt-in tests were skipped in the default run. |
| Opt-in Flutter history tests against the local API and PostgreSQL | Ordered suite 2 passed, 0 failed. The isolated render-only probe failed 1 test due to its dependency on the preceding test. An initial handoff to a timed-out audit API also failed both opt-in cases. The dedicated fixture resolved the connection failure. |
| `flutter build web --release` and Chrome | Fixture-URL build passed, with 37,886,000 total output bytes and 4,287,020 bytes for `main.dart.js`. Missing-URL build failed at the expected assertion. Chrome confirmed Back/Forward, SSE delivery, 360–1920 px plus landscape, and a mocked result, table and graph at 360 px. |
| `flutter build appbundle --release` and `jarsigner -verify` | Passed with a disposable audit signer. Bundle size was 56,413,549 bytes. No Android device or store check ran. |

The existing solver profiler kept the prior bounded payload sizes in the
matched cases. RK4 and Simpson returned 197 rows and 92,343 and 49,720 JSON
bytes respectively. The median event-loop delays were 67.04 ms and 21.92 ms.
Order-32 Jacobi returned 401,408 bytes and measured 68.88 ms median event-loop
delay. These fixture results do not establish target tail latency or capacity.

Before production, require a successful hosted gate for the exact committed
candidate. Rehearse strict-TLS migration, backup restore and rollback against
the target's prior schema. Verify the real proxy, allowlisted frontend origin,
provider and spend controls, connection budget, alerts and load behavior.
Resolve guest-run retention before public rollout. Verify layout, accessibility,
and session behavior in the browsers you plan to support. If distributing Android
directly, verify native gestures, secure storage and PDF save/share on that build.
Android back gesture verification is pending manual test.

## Baseline limits

Phase 1 passed 72 focused Jest tests in nine suites, JavaScript parsing for
115 files and Dart analysis. The sections below record subsequent local
verification. Release builds, devices, production databases and live providers
remain outside those checks. Secret-history and dead-code scans were limited.

## Frontend continuation verification

On December 21, `flutter analyze --no-pub` reported no issues. The final full
Flutter suite passed 1,695 tests with two opt-in live history tests skipped.
All 44 focused shell, workspace and chart tests also passed. The existing
downsampling timing assertion measured 213 ms in the initial run while builds
were running. The assertion passed unchanged in the focused and final runs.

Chrome verified the release Bisection form at 360×800, 390×844, 768×1024,
1024×768, 1440×900, 1920×1080 and 844×390. At 360 px the entire tab bar fits and
the Results label stays on one line. Chrome also rendered a mocked Bisection
result, data table and graph at 360 px from one solve request. The workspace Back
button returned from Graph to Input with the equation still visible. Home and Explore
round-tripped via browser Back and Forward. A guest History URL redirected to
login with the return destination intact. The streaming probe received chunks
before completion using one request.

Web and Android release builds used a test HTTPS endpoint. The Android bundle
was signed with a disposable key. Android gesture verification is pending
manual test. Live service, device and production performance checks remain open.

## Integration and end-to-end verification

December 21, 2026. Tests used Node 22.21.0 and a disposable PostgreSQL 17.10
cluster bound to loopback. The provider fixture answered over local HTTP with
deterministic JSON and SSE. No external AI provider, deployed API or device was
used.

| Command or check | Result |
|---|---|
| `prisma validate`, `prisma migrate deploy`, `prisma migrate diff --from-config-datasource --to-schema prisma/schema.prisma --exit-code` | Schema valid, 11 migrations applied to an empty database, zero schema drift. These CLI checks used the local development connection. |
| `npm.cmd test -- --detectOpenHandles` | Initial run 370 passed and 1 failed. The CORS startup test inherited the legitimate test setting `PORT=0` and exited at production port validation. Its child now receives a valid port and bind address. Final run 371 passed, 0 failed, in 34 suites. CORS assertions were preserved. |
| `node node_modules/jest/bin/jest.js --runInBand --detectOpenHandles` | 371 passed, 0 failed, in 34 suites against TLS PostgreSQL. Jest exited normally without `--forceExit` or open-handle diagnostics. |
| `node --check` on backend `src` JavaScript and CommonJS files | 127 passed, 0 failed. |
| `node <fixture>/journey.cjs <fixture>` | Local HTTP journey against Express and PostgreSQL. Registration, login, issued-token expiry with a controlled clock, refresh rotation, profile, all 27 authenticated solver writes and 27 invalid inputs, boundary and oversized input cases, concurrent saves, paginated history, ownership checks, PDF download parsed with PDF.js, logout and guest 429 passed. |
| Local HTTP provider fixture | JSON generation, one upstream call for concurrent equivalent requests, cache reuse, SSE delta before completion, upstream cancellation on client disconnect, and HTTP 502 after the fixture listener closed passed. |
| `node <fixture>/production-smoke.cjs <fixture>` | Production-mode startup using password authentication and a certificate-verified database connection passed. During a real PostgreSQL stop, `/live` returned 200, `/ready` and `/health` returned 503, and protected access failed closed with a sanitized 500. A separate startup attempt exited nonzero before serving. Readiness and the authenticated profile recovered after restart. |
| `prisma migrate status` with production TLS settings | Failed with P1011. The Windows migration engine did not trust the disposable certificate via the supplied CA path. The Node API verified TLS against the same fixture. Migration-runner trust remains open. |
| `flutter test --no-pub --concurrency=4 --reporter expanded` | 1,695 passed, 0 failed, two opt-in live history tests excluded from the default run. |
| `flutter test --no-pub --dart-define=LIVE_HISTORY=true --dart-define=LIVE_API_URL=<loopback API> test/features/history/history_live_backend_test.dart` | 2 passed, 0 failed, against the real local API and database. Covers history, pagination, detail, empty state, refused connection and recovery. |
| `flutter analyze --no-pub` and `node tool/verify_browser_streaming.cjs` | Analysis clean. Chrome received chunks before completion with one request to the local fixture. |
| `flutter build web --release --no-pub --dart-define=API_BASE_URL=https://example.com/api/v1` and the corresponding `flutter build appbundle` | Both passed. The Android bundle used a disposable certificate. The endpoint was supplied for compilation. |

Production traffic and quotas under load, external provider compatibility,
deployment and restore, platform PDF delivery, and Android gestures remain open.

## CI verification rehearsal

On December 21, actionlint validated the workflow and Bash parsed its run
scripts. The release gate accepted three successful job results and rejected
failure, cancellation and skipped results for each dependency. Gitleaks found
no leaks in 168 existing commits and rejected a synthetic token.

The backend was rehearsed from a clean npm install against a fresh local
PostgreSQL instance with password authentication. The production dependency
audit and ESLint passed. All 11 migrations applied, the Prisma diff reported
zero drift, and all 371 Jest tests in 34 suites passed with open-handle
detection and without forced exit. OSV-Scanner found no issues in the Flutter
lockfile. Flutter enforced its lockfile and passed analysis and 1,695 default
tests. The two opt-in history tests passed separately against the local API
and PostgreSQL. Web and signed Android release builds passed with the fixture
URL, and `jarsigner` verified the bundle.

These were local rehearsals. Hosted verification and the required check are
recorded below. Target deployment, Android store rollout and a target rollback
drill are still open. See [verification, release and rollback](RELEASE.md).

## Hosted verification on main

On December 22, 2026, GitHub Actions passed the release gate for
`9d2bada2a42bd441a090e9254c2b560502fc2bfb` on the
[push run to main](https://github.com/JKeshav9io/NumLab-AI/actions/runs/51001487595).

| Hosted check | Observed result |
|---|---|
| Backend verification | The production npm audit found no vulnerabilities. Lint, Prisma validation, all 11 migrations on fresh UTF-8 PostgreSQL, drift verification, and client generation passed. Jest passed 371 tests across 34 suites and exited normally. |
| Flutter verification | Lockfile enforcement and analysis passed. The default suite passed 1,695 tests with two opt-in live history tests skipped. Web release and a 56.4 MB Android App Bundle built with the fixture endpoint. The disposable bundle signature passed `jarsigner` verification. |
| Flutter dependencies and secret exposure | The tracked-credential check passed. Gitleaks scanned 174 reachable commits and found no leaks. OSV found no issues in all 103 Flutter lockfile packages. |
| Release verification | All three dependency jobs and the final gate passed. GitHub reports the check as `Release verification` from GitHub Actions. |

The [initial pull request run](https://github.com/JKeshav9io/NumLab-AI/actions/runs/50996167941)
failed four Linux font fixture setups and the gate failed. The filename casing
fix passed the [next pull request run](https://github.com/JKeshav9io/NumLab-AI/actions/runs/50998856561)
and the push run above. The [active main ruleset](https://github.com/JKeshav9io/NumLab-AI/rules/30198244)
requires this GitHub Actions check, an up-to-date pull request branch, and
merging through a pull request. Production migration trust, restoration,
and release artifacts are separate deployment checks.

## Explanation and report verification

On 2026-12-20, Prisma generation and all 327 backend tests in 33 suites
passed against disposable PostgreSQL with mocked AI providers. All 18
Flutter Markdown renderer tests and Flutter analysis passed. The wider explanation and report
selection passed 442 tests and failed five explanation UI checks. The same
five failures reproduced with the previous renderer in an isolated copy.
Production provider behavior and concurrent PDF load remain unverified.

## Authentication verification

All 345 backend tests in 33 suites passed against disposable PostgreSQL 17
after applying ten migrations. The full Flutter run during authentication work
passed 1,647, skipped two, and failed 15. All 15 failures reproduced in an
isolated copy with pre-change authentication code. The final focused Flutter
run passed all 208 authentication, networking, and storage tests.

## Database verification

All 351 backend tests in 33 suites passed on PostgreSQL 17 with Jest
open-handle detection enabled. A startup smoke check verified healthy startup,
fail-before-listen when the database was unavailable, and a one-connection
pool cap with four concurrent queries.

Local PostgreSQL 17 fixture with 200,002 solver runs, including 100,002
for one account, and 100,000 explanations. The cleanup fixture included
3,000 expired stateless entries. PostgreSQL plans use warmed median execution
times across five recorded samples. History wall times are local pg client
round trips from twenty paired samples and include the exact count on both paths.

| Query | Before | After | Plan change |
|---|---:|---:|---|
| History, offset 80,000, page size 20 | 49.70 ms | 39.21 ms | Scan page keys with the existing index, then fetch 20 summaries. Combined query hit 2,394 cached blocks versus 13,745 across the prior page and count |
| History, offset 0, page size 20 | 19.77 ms | 20.26 ms | Page and count share one statement. The exact count dominates |
| Expired stateless cache selection, 500 rows | 7.664 ms | 1.228 ms | Ordered partial index, avoiding a sort over 3,000 matches |
| Newest eligible report explanation, 1,000 linked rows | 0.980 ms | 0.067 ms | Ordered index and limit, reducing cached block hits from 93 to 4 |

The additive index migration uses ordinary PostgreSQL index builds, which
temporarily block writes to `ai_explanations` while allowing reads. The partial
cache index is defined in SQL. Prisma reported no schema drift; PostgreSQL
catalog verification covers the physical index predicate. Production
cardinality, pool saturation, and legacy history payload sizes remain unmeasured.

## Runtime and release verification

Earlier full verification: all 371 backend tests in 34 suites passed with
open-handle detection enabled. Review rerun on 2026-12-20 regenerated Prisma
Client and reported 302 passed, 69 failed, 371 total, with 25 of 34 suites
passing. The failures were database integration fixture connectivity errors
because the disposable PostgreSQL server was not listening. This is an
incomplete verification, not evidence that the code passes or regressed.
Production-mode startup used a TLS-verifying connection to disposable
PostgreSQL. Child process checks covered clean termination, uncaught exceptions,
unhandled rejections, missing credentials, and insecure TLS settings.
Runtime integration tests verified active-write drain, SSE cancellation and
liveness during database unavailability. Builds and tests used no live provider.

Dart analysis and 59 focused Flutter tests passed in the earlier runtime pass.
Review reruns of the full Flutter suite and a focused auth/network selection
did not emit test summaries and were interrupted while still running; no new
Flutter count is claimed. Web release and the signed
Android app bundle built with a test HTTPS endpoint. The missing-URL web
build and missing Android signing configuration both failed as expected. The
Android bundle's signature matched the disposable upload certificate.

The API's Node driver accepted the disposable PostgreSQL CA. The Windows Prisma
migration engine rejected the local CA under strict TLS, so production CLI
connectivity still needs verification on the deployment runner with its trusted
CA. Previous disposable migration verification used local development
connections. No production database or proxy was changed.

## Solver profiling

Measured on local Windows with Node 22.21.0 on 2026-12-19. The
[profile runner](../../numlab-backend/tools/profile-solvers.cjs) warms each
fixture twice and reports medians of five runs. The baseline uses the
solver code at `a9be4d7`, which matched the profiled numerical paths before
remediation. Both columns use the same fixture and calculation count.
Heap growth is the observed V8 heap delta from before solving until after
serialization and one timer turn. The timer includes solving plus uncompressed
JSON serialization. It excludes HTTP, PostgreSQL and concurrent requests.

| Workload | Solve ms before → after | Timer delay ms before → after | Heap growth MiB before → after | Result JSON bytes before → after |
|---|---:|---:|---:|---:|
| RK4, 10,000 steps | 176.95 → 60.43 | 261.21 → 62.33 | 17.29 → 8.80 | 4,979,593 → 92,343 |
| Simpson 1/3, 10,000 subintervals | 65.91 → 20.36 | 94.91 → 21.92 | 12.33 → 2.02 | 2,351,979 → 49,720 |
| Jacobi, order 32, 1,000 iterations | 338.32 → 62.71 | 589.47 → 66.38 | 79.21 → 9.61 | 28,041,426 → 401,408 |
| Gaussian elimination, order 32 | 29.48 → 7.03 | 363.83 → 28.88 | 16.00 → 3.21 | 8,240,653 → 633,464 |
| Lagrange differentiation, 100 points | 7.51 → 0.83 | 8.01 → 1.81 | 0.19 → 0.19 | 29,220 → 29,222 |

In the initial baseline the order-32 Jacobi fixture at 10,000 iterations
returned 275,409,670 bytes and delayed the timer by 4,391 ms. The same
request now returns HTTP 400 and reports the allowed 1,000 iterations.
The matched workload in the table uses 1,000 iterations on both versions.
Solver execution remains synchronous. The local timers do not establish
deployment tail latency or peak memory.

Prisma generation and all 309 Jest tests in 33 suites passed with the
nine migrations applied to disposable PostgreSQL 17 on 2026-12-19.

## SEC-01 verification

Fresh npm audit counted 1 critical, 8 high and 23 moderate packages before
remediation. With development dependencies omitted, it counted 1 critical,
7 high and 4 moderate packages. The same checks after npm regenerated
B/package-lock.json found 19 moderate packages overall and zero in production.
Counts include parents flagged through their dependencies.

Verification on Node 22.21 and disposable PostgreSQL 17 passed Prisma schema
validation, deployment of all nine migrations, client generation and all
261 Jest tests in 30 suites. Coverage includes solver APIs, JWT authentication
and rotation, repository persistence, mocked AI streaming and PDF layout.
Remove the Effect override when the targeted Prisma config release is replaced
by a supported release that depends on patched Effect.

| Dependency chain | Before → installed | Advisory IDs and exposure |
|---|---|---|
| Express → body-parser | 2.3.0 → 2.4.0 | GHSA-27r3-jxmh-p828. Public JSON parsing takes compressed inputs |
| Joi | 18.2.9 → 18.3.2 | GHSA-4528-x5fx-h6hg. Fixed in 18.3.1. Auth validators use single-address mode |
| Prisma → @prisma/dev → foreground-child and Jest → jest-changed-files → execa → cross-spawn | 7.0.6 → 7.1.2 | GHSA-ghv9-86vm-4v8m, GHSA-m6qr-m48x-3xhh, GHSA-w3gc-668g-rf8f. All fixed by 7.1.1. Windows tooling invokes subprocesses. The HTTP path has no such call |
| Prisma → @prisma/config → deepmerge-ts | 7.1.5 → 8.0.2 | GHSA-ggr8-5vv4-36mx. Fixed in 8.0.0. Used in CLI configuration |
| Prisma → @prisma/config → effect | 3.20.0 → 3.22.6 | GHSA-7589-6fvf-x4pw. Fixed in 3.22.1. Scoped override for the exact Prisma config release, which still pins 3.20.0. CLI config uses repository input |
| Prisma → mysql2 | 3.15.3 → 3.24.4 | GHSA-3f6p-5ww8-9rcr, GHSA-rgwj-5xj2-c3m3. MySQL CLI dependency. Application uses PostgreSQL |
| PDF layout tests → pdfjs-dist | 5.6.205 → 6.5.438 | GHSA-hq66-cqwq-w95j. Fixed in 6.2.108. Tests parse PDFs generated by this project. Production generation uses PDFKit |
| Prisma → @prisma/dev → @prisma/streams-local → ajv → fast-uri | 3.1.8 → 3.1.9 | GHSA-w74x-v6f9-j3xg, GHSA-xhq7-xmqj-769h, GHSA-wjr9-j795-jxcr, GHSA-333x-w4r6-6crp |
| express-rate-limit → ip-address | 10.7.2 → 10.7.7 | GHSA-rxp7-6hxx-x8q5 |
| Express and body-parser → qs | 6.16.0 → 6.17.2 | GHSA-6pq8-jhm2-2vcw |
| jsonwebtoken and test tooling → semver | 7.8.5 / 6.3.1 → 7.8.6 / 6.3.2 | GHSA-rfgr-cjwv-66j6 |

The remaining direct advisories are in glob 13.0.6 and 10.5.0
(GHSA-3g3m-2fjr-6pw4, GHSA-qxr8-q827-836c, GHSA-c6wh-w8c3-cv3g)
and minimatch 10.2.6 and 9.0.9 (GHSA-g3hv-75wg-m249, GHSA-c859-jr93-m5j4).
Jest and its coverage tooling use glob and minimatch. Nodemon also uses
minimatch. The compatible parent releases still constrain affected major
lines. Glob 15.0.9 and minimatch 11.0.19 clear those ranges. Keep these tools
out of production and use repository-controlled patterns in development
and CI. Recheck when the parents support patched versions.
