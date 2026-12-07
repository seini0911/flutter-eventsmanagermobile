# JOSENT backend (Go)

One binary, `josent`, with several roles: `api`, `worker`, `migrate`, `healthcheck`, and the
operator commands `outbox` and `sandbox-pay` for a staging server.
A modular monolith: each module owns its package and tables (spec: `../docs/spec/03-architecture.md`).

| Package | What it does |
|---|---|
| `internal/identity` | Phone + OTP sign-in (brute-force limits), device sessions, rotating refresh tokens |
| `internal/tenants` | Institutions, roles built from a fixed permission catalogue, members, delegations |
| `internal/tenantconfig` | Versioned, JSON-Schema-validated settings, layered platform → institution → hall |
| `internal/workflow` | Generic approval engine (pure, no I/O): steps, conditions, parallel branches, N-of-M, deadlines, escalation |
| `internal/payments` | Aggregator adapters (sandbox today), payment state machine, idempotency, webhooks, reconciliation |
| `internal/notifications` | FR/EN message templates, senders, the send job |
| `internal/audit` | Append-only, hash-chained audit log |
| `internal/platform/*` | Config, database (RLS-scoped transactions), Redis, HTTP conventions, metrics, test helpers |

**Tenant isolation.** Tenant tables use PostgreSQL row-level security (forced). Every query runs in
`db.InTenant` (one tenant) or `db.InPlatform` (cross-tenant). Without one, nothing is visible.

## Run
From the repository root: `docker compose up -d --build` → API on http://localhost:18080.
In development, sent messages (OTP codes) are at http://localhost:18080/dev/outbox.

Providers are chosen by settings: `MESSAGING_PROVIDER` (`outbox`) and `PAYMENT_PROVIDERS`
(`sandbox`). Both are stand-ins until real accounts exist; `config.Load` refuses them when
`APP_ENV=prod`. A new adapter implements `notifications.Sender` or `payments.Provider`, is
registered in `config` (name, not a stand-in) and wired in `app.New`.

## Test
```bash
docker compose up -d postgres redis                      # from the repository root
export TEST_DATABASE_ADMIN_URL=postgres://postgres:postgres@localhost:55432/postgres?sslmode=disable
export TEST_REDIS_URL=redis://localhost:56379/0
go test ./...                                            # each package gets its own temporary database
golangci-lint run ./...
go run ./cmd/smoke -api http://localhost:18080           # end-to-end R0 checks against the running stack
```
