# 3. Architecture

## Stack

| Part | Choice | Why |
|---|---|---|
| Backend | **Go**, as a modular monolith | Simple, fast, easy to hire for, excellent for APIs and workers ([ADR-0001](adr/0001-go-backend.md)) |
| Database | **PostgreSQL** (primary + read replica) | Transactions, constraints that prevent double booking, row-level security for tenants |
| Cache, rate limits | **Redis** | OTP and login throttling, sessions, hot reads |
| Jobs and queues | **River** (Postgres-backed queue); NATS only if load requires it | One fewer system to run; jobs commit in the same transaction as the data |
| Files | S3-compatible object storage + CDN | Designs, exports, photos, documents |
| Rendering | Go workers + headless Chromium (PNG/PDF) + FFmpeg (MP4) | The same output on every device |
| Web | **Next.js** (TypeScript) | Guest pages (server-rendered and light), web Studio, institution back-office, JOSENT Control ([ADR-0004](adr/0004-web-and-mobile.md)) |
| Mobile | **Flutter** with BLoC, go_router (animated transitions), FR/EN with gen-l10n, tokens in secure storage, approximate location (geolocator) for events near you | Organisers, owners, providers, approvers, scanner. Android first, then iOS |
| API contract | REST + JSON, described in **OpenAPI** | TypeScript types are generated from it; the Dart client is written by hand for now |
| Infra | Docker for every app (Compose locally and on servers), Caddy for HTTPS, GitHub Actions CI (self-hosted runner as fallback); Terraform once the cloud is chosen | Reproducible environments: dev, staging, prod |
| Hosting | Provider-neutral until chosen: one Linux server with Docker (`infra/deploy`). Target: a cloud region in Africa (e.g. Cape Town or Johannesburg), CDN with African points of presence | Latency, and data protection rules ([Compliance](05-compliance.md)) |

## System view

```mermaid
flowchart LR
  subgraph Clients
    M[Flutter app]
    W[Next.js web<br/>guest pages · Studio · back-office · Control]
  end
  CDN[CDN + WAF] --> W
  M --> API
  W --> API
  subgraph Backend[Go modular monolith]
    API[HTTP API] --> MOD[Modules]
    MOD --> JOBS[Job queue]
  end
  JOBS --> R[Render workers]
  JOBS --> N[Notifications<br/>SMS · WhatsApp · push]
  MOD --> PG[(PostgreSQL)]
  MOD --> RD[(Redis)]
  R --> S3[(Object storage)]
  MOD <--> PAY[Payment adapters<br/>CinetPay · Kpay · …]
  PAY <-->|webhooks| AGG[Aggregators]
```

### Backend modules

Each module has its own package and tables, and talks to others only through their public interfaces or events. This keeps the monolith easy to split later if needed.

`identity` · `tenants` (institutions + configuration) · `workflow` (approval engine) · `studio` · `render` · `events` · `guests` (invitations, RSVP, check-in) · `halls` (catalogue, calendar, bookings) · `providers` (profiles, quotes) · `payments` · `notifications` · `files` · `audit` · `analytics` · `admin`

### Repository layout
```
/backend   Go: one binary (cmd/josent: api, worker, migrate), internal/<module>, migrations
/web       Next.js
/mobile    Flutter
/api       OpenAPI contract (web types are generated from it)
/infra     Postgres init, server deployment, backups, dashboards, CI runner; Terraform later
compose.yaml   the whole stack locally: docker compose up -d --build
```

## Payments (no custody)

- A **provider adapter** interface (`CreatePayment`, `GetStatus`, `Refund`, `VerifyWebhook`, `Payout` if supported) has one implementation per aggregator. Adding an aggregator does not touch the business code.
- Every payment is a **state machine**: `created → pending → succeeded | failed | expired → (refunded)`.
- **Idempotency:** each payment and webhook carries a unique key, so a repeated callback never charges or credits twice.
- Webhook signatures are verified. Final status is always confirmed by asking the aggregator again.
- **Routing** follows the beneficiary's configuration (`split`, `own_merchant` or `offline`; see [Configuration](02-configuration.md#payment-routing)). JOSENT receives only its own fees ([ADR-0002](adr/0002-no-fund-custody.md)).
- **Daily reconciliation** compares JOSENT records with aggregator reports. Mismatches create alerts (8.3).
- The pending-payment experience (2.4) shows a clear status, a "check again" button and support access. It never asks the user to pay twice.

## Booking integrity

- Holds and bookings live in one table with a `tstzrange` period. A PostgreSQL **exclusion constraint** (`hall_id WITH =, period WITH &&`, active statuses only) makes double booking impossible, even under concurrent requests.
- Hold expiry, step deadlines and escalations run as scheduled jobs. They are idempotent and safe to retry.
- The workflow and price versions are copied onto the booking at creation (pinning).

## Multi-tenancy

- Every tenant-owned row carries `tenant_id`. **Row-level security** in PostgreSQL ensures a council can never read another council's data, even if the code has a bug.
- Configuration is stored per tenant as versioned JSON documents and validated with JSON Schema.

## Performance on 2G/3G

| Budget | Target |
|---|---|
| Guest invitation page, first load | ≤ 150 KB transferred, usable in < 3 s on 3G; text and RSVP work before images load |
| Guest page JavaScript | ≤ 70 KB compressed; works without JavaScript for reading and RSVP |
| Images | AVIF/WebP, responsive sizes, lazy-loaded, blurred placeholders |
| Android app download | ≤ 20 MB (split per CPU architecture; large features loaded on demand) |
| App cold start | < 2 s on a mid-range Android phone |
| API | Compressed (gzip/brotli), paginated, field selection, ETags; p95 < 300 ms on the server |
| Sync | Offline queue on mobile, delta sync, retry with backoff |

Other rules:
- Animations use the GPU and are disabled when the system's "reduce motion" setting is on or on low-end devices.
- Fonts are subset and self-hosted.
- No heavy SDKs in the guest path.
- Invitations fall back to SMS with a short link when WhatsApp isn't available.

## Security

- **Authentication:** OTP with rate limits per phone, device and IP, plus progressive lock-out and bot detection. Staff and admins use MFA.
- **Authorisation:** role-based permissions scoped per tenant (see [Roles](02-configuration.md#roles--permissions)), checked in the API and in the database (RLS).
- **Data:** TLS everywhere; encryption at rest; secrets in a managed vault; personal data kept to the minimum, and phone numbers masked in admin views.
- **Audit log:** an append-only, hash-chained record of all sensitive actions (approvals, configuration, payments, admin access).
- **Edge:** WAF and DDoS protection at the CDN; signed URLs for private files.
- **Process:** dependency scanning, code review, OWASP ASVS level 2 as the target, and an external penetration test before launch.
- **Backups:** daily full backup plus point-in-time recovery; a restore is tested every month.

## Observability and operations

- OpenTelemetry for traces, metrics and logs, with dashboards feeding JOSENT Control (8.6).
- Service-level objectives: 99.9% availability; p95 latency targets per endpoint; alerts when they slip.
- Deploys use canary releases with automatic rollback. Database migrations are backward-compatible.
- A disaster-recovery region is kept warm for the database; the restore procedure is written down and rehearsed.
