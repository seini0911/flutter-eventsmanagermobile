# JOSENT · Join, Share & Enjoy Events

Event platform for Cameroon: invitation studio, guests and check-in, council and private halls
with configurable approval chains, providers, Mobile Money payments (JOSENT never holds funds).
The durable specification is in [`docs/spec`](docs/spec/README.md).

| Folder | What | Run alone |
|---|---|---|
| [`backend/`](backend/README.md) | Go API + workers (one binary), PostgreSQL, Redis, River jobs | `go run ./cmd/josent api` |
| [`web/`](web/README.md) | Next.js 16 (guest pages, Studio, back-offices) | `npm run dev` |
| [`mobile/`](mobile/README.md) | Flutter app (Android first, then iOS) | `flutter run` |
| [`api/`](api/openapi.yaml) | OpenAPI 3.1 contract | `npx @redocly/cli lint api/openapi.yaml` |
| [`infra/`](infra/) | Postgres init, backups, dashboards, self-hosted CI runner | |
| [`design/`](design/tokens.json) | Design tokens shared by web and mobile | `node design/generate.mjs` |

## Run everything (Docker)

Requires Docker Desktop only.

```bash
docker compose up -d --build        # postgres, redis, api, worker, web
docker compose ps                   # all should be "healthy"
```

| Service | URL |
|---|---|
| Web | http://localhost:13000 |
| API | http://localhost:18080 (`/healthz`, `/readyz`, `/metrics`, `/v1/...`) |
| Sent SMS in dev (OTP codes) | http://localhost:18080/dev/outbox |
| PostgreSQL / Redis | `localhost:55432` / `localhost:56379` |
| Grafana / Prometheus (`--profile obs`) | http://localhost:13001 / http://localhost:19090 |

Ports are in JOSENT's own range so they don't clash with other local stacks; override them in `.env`
(see `.env.example`). The phone `+237690000001` is a JOSENT Control admin in dev.

Flutter checks and release APKs, in Docker (the SDK comes from Google's official archive):

```bash
docker compose --profile mobile run --rm mobile   # APKs land in mobile/build/docker/
```

End-to-end smoke test of the R0 exit criteria (stack running):

```bash
cd backend && go run ./cmd/smoke -api http://localhost:18080
```

## Design system

Colours, radii, spacing and motion live once in [`design/tokens.json`](design/tokens.json);
`node design/generate.mjs` writes the web's Tailwind theme (`web/src/app/tokens.css`) and Flutter's
`mobile/lib/design/tokens.g.dart` (CI fails if they are stale). Flutter's theme, motion (honours
"reduce motion") and components are in `mobile/lib/design/`; see them all with
`flutter run --dart-define=GALLERY=true`. Fonts (Inter, Plus Jakarta Sans) are bundled as Latin
subsets, so nothing is downloaded at runtime.

## Dashboards

```bash
docker compose --profile obs up -d      # Prometheus + Grafana, provisioned
```

Grafana at http://localhost:13001 opens on **JOSENT · Overview**: services up, traffic, 5xx rate,
p95 latency per route, security events (OTP limits, lockouts, refresh-token reuse, bad webhook
signatures), sign-ins, payments by status, and background jobs by outcome and duration.
The API and worker serve metrics on their internal port 8081, never published.

## Backups

```bash
docker compose --profile ops run --rm backup                           # pg_dump + SHA-256, 14-day retention
docker compose --profile ops run --rm backup /scripts/restore-test.sh  # restore the latest into a scratch DB and verify it
```

The restore test checks the checksum, that every table and its row-level security came back, and
that the audit log's hash chain is intact. CI runs both on every push. Production will rely on the
managed database's daily backups and point-in-time recovery, with this restore test run monthly.

## Deploying (staging, any provider)

[`infra/deploy`](infra/deploy/README.md) runs JOSENT on one Linux server with Docker: Caddy with
automatic HTTPS in front of the web and the API, scheduled backups that each pass a restore test,
and optional dashboards. No cloud provider has to be chosen first.

Until the providers are contracted, the API runs on stand-ins, chosen in its settings:

| Setting | Stand-in | In development | On a staging server |
|---|---|---|---|
| `MESSAGING_PROVIDER=outbox` | SMS/WhatsApp messages kept in Redis | `GET /dev/outbox` | `docker compose exec api /josent outbox +2376…` |
| `PAYMENT_PROVIDERS=sandbox` | simulated MoMo/Orange Money, signed webhooks | `POST /dev/sandbox/payments/{ref}/approve` | `docker compose exec api /josent sandbox-pay SBX-… approve` |

`APP_ENV=prod` refuses to start with a stand-in. The Kpay and SMS/WhatsApp adapters will plug in
behind the same interfaces (`payments.Provider`, `notifications.Sender`).

## CI

[`.github/workflows/ci.yml`](.github/workflows/ci.yml) runs on every push and pull request:
Go (gofmt, vet, golangci-lint, tests with the race detector against real Postgres and Redis,
govulncheck), the OpenAPI contract (lint, generated types up to date), web (npm signatures and
audit, typecheck, lint, build), Flutter (analyze, test), the deployment files (Compose and
Caddyfile), then the whole Docker stack with the smoke test and a backup/restore test. If GitHub-hosted runners are unavailable, see [`infra/ci-runner`](infra/ci-runner/README.md).

## Local tools (without Docker)

Go 1.27, Node 26, Flutter 3.35, golangci-lint 2.15. Backend tests need
`TEST_DATABASE_ADMIN_URL` and `TEST_REDIS_URL` (see [`backend/README.md`](backend/README.md)).
