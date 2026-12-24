# NumLab AI Backend

NumLab AI Backend is a Node.js/Express 5 API for numerical computing and education. It provides 27 deterministic solvers, JWT authentication, saved calculation history, AI explanations, and downloadable PDF reports.

---

## Features

- **27 Numerical Solvers**: Pure, deterministic mathematical computation engines across 6 domains:
  - **Root-Finding**: Bisection, Newton-Raphson, Secant, Regula Falsi.
  - **Linear Algebra**: Gaussian Elimination, Jacobi, Gauss-Seidel.
  - **Interpolation**: Lagrange, Newton Divided Difference, Newton Forward/Backward, Central Difference (Stirling/Bessel/Everett), Natural Cubic Spline, Quadratic.
  - **Ordinary Differential Equations (ODE)**: Euler, Heun (Improved Euler), 4th-Order Runge-Kutta (RK4), Milne Predictor-Corrector.
  - **Numerical Integration**: Trapezoidal Rule, Simpson's 1/3 Rule, Simpson's 3/8 Rule, Gauss-Legendre Quadrature.
  - **Numerical Differentiation**: Forward Difference, Backward Difference, Central Difference, Lagrange Differentiation, Function-Based Finite Difference.
- **Authentication & Security**:
  - Dual-token JWT authentication (short-lived 15m access token, stateful 7d refresh token).
  - Single-use refresh tokens with random token IDs and transactional revocation/replacement.
  - Native `bcrypt` password hashing (cost factor 12) and anti-enumeration generic login responses.
- **Solve History & Persistence**:
  - Optional authentication on all solver endpoints: anonymous solving remains 100% public while authenticated runs are persisted in PostgreSQL.
  - Solver responses await database persistence; authenticated responses include the saved run ID and creation time.
  - Paginated calculation history retrieval (`/api/v1/users/me/history`) and single run lookup with user ownership enforcement.
- **AI Pedagogical Explanations**:
  - Explains already-computed numerical results step by step without hallucinating math calculations.
  - Deterministic canonical SHA-256 prompt hashing and PostgreSQL response caching with TTL.
  - In-memory circuit breaker (fast-fails in <1ms during provider outages) and exponential backoff retries for transient errors.
  - Tiered cost-budget rate limiting and prompt injection defenses.
- **PDF Lab Report Generation**:
  - On-demand binary PDF generation (`pdfkit`) with structured problem inputs, convergence summaries, iteration tables, and AI explanations.
  - 2D vector coordinate plotting for ODE trajectories, interpolation polynomials, and integration areas without heavy external browser dependencies.
- **Performance & Reliability**:
  - Gzip payload compression for responses exceeding 1 KB (~75–98% bandwidth reduction).
  - Multi-tier rate limiting (`express-rate-limit`) preventing brute force and API abuse.
  - Structured request logging with `pino` and unique request ID tracing.
  - PostgreSQL connection pool tuning for serverless transaction poolers (Neon).

---

## Tech Stack

- **Runtime & Framework**: Node.js, Express 5
- **Database & ORM**: PostgreSQL (Neon Serverless), Prisma 7 ORM (`@prisma/client`, `@prisma/adapter-pg`, `pg`)
- **Authentication & Security**: `jsonwebtoken`, `bcrypt`, `helmet`, `cors`, `express-rate-limit`
- **Math & Computing**: `mathjs`
- **Validation**: `joi`
- **Reporting**: `pdfkit`
- **Performance & Logging**: `compression`, `pino`, `pino-pretty`
- **Testing**: `jest`

---

## Project Structure

```text
numlab-backend/
├── prisma/
│   ├── schema.prisma              # Data models (User, SolverRun, AiExplanation, RefreshToken)
│   └── migrations/                # Database migrations
├── src/
│   ├── server.js                  # Entry point, DB healthcheck, graceful shutdown
│   ├── app.js                     # Express app factory, middleware, route mounting
│   ├── config/                    # Environment variable validation & Pino logger
│   ├── common/                    # Shared errors, middleware (auth, rate limits), utilities
│   ├── db/
│   │   ├── index.js               # Prisma client singleton & connection pooling
│   │   └── repositories/          # User, SolverRun, AiExplanation, RefreshToken repositories
│   ├── modules/
│   │   ├── auth/                  # Authentication routes, controllers, password & token logic
│   │   ├── users/                 # User profile & paginated history routes/controllers
│   │   ├── solvers/               # 27 numerical solvers, validators, and orchestration
│   │   │   ├── rootFinding/
│   │   │   ├── linearAlgebra/
│   │   │   ├── interpolation/
│   │   │   ├── ode/
│   │   │   ├── integration/
│   │   │   └── differentiation/
│   │   ├── explanations/          # AI explanation service, prompt builder, circuit breaker
│   │   └── reports/               # PDF report generation, vector layout template, streaming
│   └── tests/                     # Jest unit and integration tests
├── .env.example                   # Environment variable template
└── package.json
```

---

## Getting Started

### 1. Prerequisites
- Node.js 22.21.0, matching the release verification workflow.
- PostgreSQL database (e.g. [Neon](https://neon.tech))

### 2. Clone & Install
```bash
git clone https://github.com/JKeshav9io/NumLab-AI.git
cd NumLab-AI/numlab-backend
npm ci
```

### 3. Configure Environment Variables
Copy `.env.example` to `.env`:
```bash
cp .env.example .env
```
*(On Windows Command Prompt: `copy .env.example .env`)*

Fill in the required placeholders in the local configuration before starting the API:
- `DATABASE_URL`: PostgreSQL connection string. Production requires credentials and `sslmode=verify-full`.
- `DIRECT_DATABASE_URL`: Optional direct connection for Prisma CLI commands,
  including migrations. The API uses `DATABASE_URL`.
- `DB_POOL_MAX`: Maximum connections per API process. Defaults to `10`.
  Size it against the deployment's aggregate budget for API processes, maintenance,
  migration clients, and other database users.
- `JWT_SECRET`: An independently generated secret of at least 32 bytes for signing access and refresh JWTs.
- `JWT_EXPIRES_IN`: Refresh lifetime, default `7d` and at most 30 days in production. Access JWTs last up to 15 minutes.
- `AI_API_KEY`: API key for OpenAI or OpenAI-compatible LLM provider.
- `AI_MODEL`: Model identifier (e.g. `gpt-4o-mini`, `deepseek-chat`).
- `AI_BASE_URL`: HTTPS API base URL. Development and test can use HTTP loopback providers.
- `AI_MAX_TOKENS`: Completion-token limit, default 700 and maximum 2,048.
- `AI_TIMEOUT_MS`: Total provider deadline including response reads and retry backoff, default 15,000 ms and maximum 30,000 ms.

### 4. Database Setup & Migrations
Generate the Prisma Client and apply migrations to a local development database:
```bash
npx prisma generate --config ./prisma7.config.ts
npm run db:migrate
```

#### Production migrations

From `numlab-backend`, have the authorized migration runner inject the intended
production `DATABASE_URL` through its secret store. Use a PostgreSQL URL with
credentials and `sslmode=verify-full`, and a trusted database certificate that
matches the hostname. Put the host, optional port, and database name in the URL
itself. Prisma maps this TLS setting to the migration engine's strict certificate
verification. Follow the [release guide](../docs/engineering/RELEASE.md) for the
deployment checks.

Set production mode before invoking Prisma so it reads the process environment.
These commands select `DATABASE_URL` by clearing `DIRECT_DATABASE_URL`, which
would otherwise take precedence. If your deployment requires a direct migration
connection, inject the intended direct endpoint as `DATABASE_URL` in this
migration shell.

**Bash**

```bash
export NODE_ENV=production
unset DIRECT_DATABASE_URL
```

**PowerShell**

```powershell
$env:NODE_ENV = 'production'
Remove-Item Env:DIRECT_DATABASE_URL -ErrorAction SilentlyContinue
```

In the same shell, validate the environment and display only the selected mode,
host, port, database, and TLS mode. This check does not connect to PostgreSQL.

```text
node -e "try {
  const { NODE_ENV, DATABASE_URL, DIRECT_DATABASE_URL } = process.env;
  if (NODE_ENV === 'production' && DIRECT_DATABASE_URL === undefined) {
    const { validateDatabaseUrl } = require('./src/config/databaseUrl');
    const url = new URL(validateDatabaseUrl(DATABASE_URL, 'DATABASE_URL', true));
    if (url.searchParams.has('port') || url.searchParams.has('database')) throw Error();
    console.log(NODE_ENV, url.hostname, url.port || '5432', url.pathname.slice(1), 'sslmode=verify-full');
  } else {
    throw Error();
  }
} catch {
  console.error('Check NODE_ENV, DATABASE_URL and DIRECT_DATABASE_URL before migrating.');
  process.exitCode = 1;
}"
```

Compare the output with the approved production target. After it matches, apply
the committed migrations before starting the API.

```text
npm exec --offline -- prisma migrate deploy --config ./prisma7.config.ts
```

### 5. Run the Application
- **Development (with hot reload)**:
  ```bash
  npm run dev
  ```

### Production runtime

Inject `NODE_ENV=production`, `PORT`, `DATABASE_URL`, `JWT_SECRET`,
`AI_API_KEY` and `TRUSTED_PROXY_CIDRS`, then run `npm start`. Production
startup reads settings from the process environment and verifies PostgreSQL
before listening. A hosted PostgreSQL certificate must match the hostname in
the connection URL. The AI provider connection is checked on use.

Terminate HTTPS at a reverse proxy. By default the production listener binds
to `127.0.0.1`. Set `BIND_HOST` to a reachable private interface for a
separate proxy and restrict listener access to the proxy. Trust only its
controlled addresses. The edge and final trusted hop must maintain sanitized
forwarding headers, including a single `X-Forwarded-Proto: https`. Redirect
public HTTP at the edge, and turn off SSE response buffering. The API rejects
unverified HTTPS forwarding. [Express proxy configuration](https://expressjs.com/en/guide/behind-proxies.html)

Use `/live` for process liveness and `/ready` for PostgreSQL readiness.
`/health` remains an alias for readiness. Route probes privately. Production
accepts up to 1 MiB of uncompressed JSON. Node allows 10 seconds to receive
headers, 30 seconds to receive the request, and 5 seconds of keep-alive idle
time. AI and PDF delivery have their own deadlines.

On SIGTERM or SIGINT, the listener stops accepting connections and readiness
fails. Active requests can finish within `SHUTDOWN_GRACE_MS` (default 40 seconds).
After that, the server closes remaining connections, cancels stream work,
and allows up to five more seconds for cleanup and pool disconnect. Configure
the supervisor's stop timeout beyond that budget. A fatal process error exits
nonzero. Restart via the supervisor.

The API generates and streams PDFs. Follow the [release guide](../docs/engineering/RELEASE.md)
for the exact-SHA verification and deployment procedure.

---

## Testing

Jest runs the unit and integration tests under `src/`. `npm test` generates
Prisma Client first and runs Jest in band. The integration tests write and
delete data, so use a disposable PostgreSQL database with the project's
migrations already applied. Keep your development database out of this test run.

Open a separate shell in `numlab-backend` with the local backend configuration
available. Enter the disposable database URL at the hidden prompt. The process
environment takes precedence over `.env`. Both database variables are set to
the disposable target so Prisma's `pretest` hook and the API use the same URL.

**Bash**

```bash
unset DATABASE_URL DIRECT_DATABASE_URL
read -r -s -p 'Disposable test database URL ' DATABASE_URL
printf '\n'
export NODE_ENV=test DATABASE_URL DIRECT_DATABASE_URL="$DATABASE_URL"
```

**PowerShell**

```powershell
$env:NODE_ENV = 'test'
$env:DATABASE_URL = [System.Net.NetworkCredential]::new('', (Read-Host 'Disposable test database URL' -AsSecureString)).Password
$env:DIRECT_DATABASE_URL = $env:DATABASE_URL
```

In the same shell, verify the mode and the PostgreSQL host, port, and database
selected by the driver. The check does not connect or print credentials.

```text
node -e "try {
  const { NODE_ENV, DATABASE_URL, DIRECT_DATABASE_URL } = process.env;
  if (NODE_ENV === 'test' && DATABASE_URL && DIRECT_DATABASE_URL === DATABASE_URL) {
    const { validateDatabaseUrl } = require('./src/config/databaseUrl');
    const { Client } = require('pg');
    const client = new Client({ connectionString: validateDatabaseUrl(DATABASE_URL, 'DATABASE_URL', false) });
    console.log(NODE_ENV, client.host, client.port, client.database);
  } else {
    throw Error();
  }
} catch {
  console.error('Check that both database variables select the disposable test database.');
  process.exitCode = 1;
}"
```

Run `npm test` only after the displayed target matches the disposable database
you prepared. Close the test shell when finished.

---

## API Overview

Application routes are mounted under `/api/v1`. Health probes use `/live`,
`/ready` and `/health`.

Set `CORS_ALLOWED_ORIGINS` to a comma-separated list of Flutter web origins,
for example `https://app.example.com,https://preview.example.com`. Use HTTPS
in production and omit paths and trailing slashes. An empty production list
grants no cross-origin browser access. Development and test allow loopback web
origins on dynamic ports. Add LAN web origins explicitly. Same-origin requests,
native requests without `Origin`, and bearer-token authentication continue to
use the normal API rules. Cross-origin cookies are disabled.

Use `RATE_LIMIT_OVERRIDES` to override the documented
[quota and concurrency defaults](src/config/abuse.js). Limits are local to
each API process and reset on restart.

### 1. Health Check
- `GET /live` — Process liveness.
- `GET /ready` or `GET /health` — Database-backed readiness.

### 2. Authentication (`/api/v1/auth`)
- `POST /api/v1/auth/register` — Register a new student account (`email`, `password`)
- `POST /api/v1/auth/login` — Authenticate and receive JWT access & refresh tokens
- `POST /api/v1/auth/refresh` — Single-use refresh token rotation
- `POST /api/v1/auth/logout` — Revoke one session and its access tokens
- `POST /api/v1/auth/logout-all` — Revoke all active sessions for authenticated user (Protected)

### 3. Users & Solve History (`/api/v1/users`)
- `GET /api/v1/users/me` — Get authenticated user profile (Protected)
- `GET /api/v1/users/me/history` — Paginated history of past solver runs (`limit`, `offset`) (Protected)
- `GET /api/v1/users/me/history/:runId` — Get single solver run by UUID with ownership verification (Protected)

### 4. Numerical Solvers (`/api/v1/solve`)
All 27 solver endpoints are **public** (no login required), with **optional authentication** (attaches run to user history if Bearer token is provided).

- **Root-Finding**:
  - `POST /api/v1/solve/root/bisection`
  - `POST /api/v1/solve/root/newton`
  - `POST /api/v1/solve/root/secant`
  - `POST /api/v1/solve/root/regula-falsi`
- **Linear Algebra**:
  - `POST /api/v1/solve/linear/gauss-elimination`
  - `POST /api/v1/solve/linear/jacobi`
  - `POST /api/v1/solve/linear/gauss-seidel`
- **Interpolation**:
  - `POST /api/v1/solve/interpolation/lagrange`
  - `POST /api/v1/solve/interpolation/newton-divided-difference`
  - `POST /api/v1/solve/interpolation/newton-forward`
  - `POST /api/v1/solve/interpolation/newton-backward`
  - `POST /api/v1/solve/interpolation/central-difference`
  - `POST /api/v1/solve/interpolation/natural-cubic-spline`
  - `POST /api/v1/solve/interpolation/quadratic`
- **Ordinary Differential Equations (ODE)**:
  - `POST /api/v1/solve/ode/euler`
  - `POST /api/v1/solve/ode/heun`
  - `POST /api/v1/solve/ode/rk4`
  - `POST /api/v1/solve/ode/milne`
- **Numerical Integration**:
  - `POST /api/v1/solve/integration/trapezoidal`
  - `POST /api/v1/solve/integration/simpson-13`
  - `POST /api/v1/solve/integration/simpson-38`
  - `POST /api/v1/solve/integration/gauss-legendre`
- **Numerical Differentiation**:
  - `POST /api/v1/solve/differentiation/forward`
  - `POST /api/v1/solve/differentiation/backward`
  - `POST /api/v1/solve/differentiation/central`
  - `POST /api/v1/solve/differentiation/lagrange`
  - `POST /api/v1/solve/differentiation/function-finite-difference`

### 5. AI Pedagogical Explanations (`/api/v1/explain`)
- `POST /api/v1/explain` — Generates or returns cached step-by-step explanations for solver results (`focus`: `summary` | `steps` | `warnings` | `lab-report`).

### 6. PDF Lab Reports (`/api/v1/reports`)
- `POST /api/v1/reports/:runId` — Generates and streams a downloadable binary PDF report with vector charts (Protected).

---

## Response Envelope Standard

### Success (`200 OK` / `201 Created`):
```json
{
  "success": true,
  "data": { ... },
  "meta": {
    "requestId": "uuid",
    "timestamp": "2026-09-26T20:00:00.000Z"
  }
}
```

### Error (`4xx` / `5xx`):
```json
{
  "success": false,
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "Validation failed",
    "details": { ... }
  }
}
```

---

## License

ISC
