# 4. Data model

The main entities only. Every table also has `id` (UUID), `created_at` and `updated_at`. Tenant-owned tables have `tenant_id`.

```mermaid
erDiagram
  USER ||--o{ MEMBERSHIP : has
  TENANT ||--o{ MEMBERSHIP : has
  TENANT ||--o{ CONFIG_VERSION : configures
  TENANT ||--o{ HALL : owns
  HALL ||--o{ BOOKING : receives
  BOOKING ||--o{ APPROVAL_TASK : needs
  WORKFLOW_VERSION ||--o{ BOOKING : pinned_by
  USER ||--o{ EVENT : organises
  EVENT ||--o{ GUEST : invites
  EVENT ||--o{ DESIGN : uses
  DESIGN ||--o{ EXPORT : produces
  PROVIDER ||--o{ QUOTE : sends
  QUOTE_REQUEST ||--o{ QUOTE : collects
  PAYMENT }o--|| PAYOUT_ACCOUNT : pays_to
```

## Identity and tenants

| Entity | Key fields |
|---|---|
| `user` | phone (unique, E.164), name, language, status |
| `device_session` | user, device, refresh token hash, last seen, revoked |
| `tenant` | type (council, ministry, church, company, provider, individual_owner), name, country, status, verification |
| `membership` | user, tenant, roles, scope (all, site, hall), valid from/to (for delegation) |
| `role` | tenant, name, permissions[] (from the fixed catalogue) |
| `config_version` | tenant, group (branding, booking, pricing, payment, notifications…), version, JSON document, author, comment, active |

## Studio

| Entity | Key fields |
|---|---|
| `template` | designer, occasion, language, scene JSON, price tier, status (draft, in review, published) |
| `design` | owner, template, event (optional), scene JSON, version |
| `export` | design, format (png, mp4, pdf, jpg_preview), status, file, payment |

## Events and guests

| Entity | Key fields |
|---|---|
| `event` | organiser, type, title, parts[] (name, place, start, end), visibility, status |
| `co_organiser` | event, user, rights |
| `guest` | event, name, phone, category, table, places, invite code (unique), RSVP status, checked in at |
| `message` | event, guest, channel, template, status, sent/delivered/read timestamps |
| `gift_contribution` | event, contributor (name, masked phone), amount, payment, public or not |

## Halls and bookings

| Entity | Key fields |
|---|---|
| `hall` | tenant, name, location (geo), capacity (seated, standing), amenities[], photos[], status |
| `booking` | hall, requester, event (optional), period (`tstzrange`), slot, status, source (online or offline), workflow version, price snapshot, hold expires at |
| `approval_task` | booking (or another subject), step, assignee (role or user), due at, decision, comment, signed with, decided by/at |
| `calendar_block` | hall, period, reason (maintenance, official, other) |
| `document` | owner (user or tenant), type, file, verified by/at |

A database constraint prevents two active `booking` rows for the same hall with overlapping periods. Active means held, in approval, approved, deposit paid or booked.

## Providers

| Entity | Key fields |
|---|---|
| `provider_profile` | tenant, categories[], service area, packages[], verification, rating |
| `quote_request` | organiser, event, category, details, budget range, deadline |
| `quote` | request, provider, lines[], total, deposit, valid until, status |
| `review` | author, subject (hall or provider), linked booking, rating, text, status |

## Payments

| Entity | Key fields |
|---|---|
| `payout_account` | beneficiary (tenant or user), channel (momo, om, bank, treasury, cash), details (encrypted), verified |
| `payment` | purpose (export, plan, deposit, balance, gift, quote deposit), payer, beneficiary, amount, JOSENT fee, routing mode, aggregator, external reference, idempotency key, status |
| `payment_event` | payment, raw webhook or status change, received at (append-only) |
| `reconciliation_run` | date, aggregator, matched, mismatched, resolved |
| `receipt` | payment, number (per tenant series), PDF file |

## Platform

| Entity | Key fields |
|---|---|
| `audit_log` | actor, action, subject, before/after (where safe), IP, previous hash, hash |
| `feature_flag` | key, rules (percentage, country, tenant) |
| `ticket` | user, channel, subject, priority, status, assignee, cluster (top-problem group) |
| `security_event` | type, source IP, target, action taken, severity |
