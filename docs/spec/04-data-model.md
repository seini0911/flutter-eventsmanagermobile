# 4. Data model

The main entities only. Every table also has `id` (UUID), `created_at` and `updated_at`. Tenant-owned tables have `tenant_id`.

```mermaid
erDiagram
  USER ||--o{ DEVICE_SESSION : "signs in with"
  USER ||--o{ MEMBERSHIP : "belongs through"
  TENANT ||--o{ MEMBERSHIP : "has members"
  TENANT ||--o{ ROLE : defines
  TENANT ||--o{ CONFIG_VERSION : "is configured by"
  TENANT ||--o{ HALL : owns
  TENANT ||--o| PROVIDER_PROFILE : "may be"
  HALL ||--o{ BOOKING : receives
  HALL ||--o{ CALENDAR_BLOCK : "is blocked by"
  BOOKING ||--o{ APPROVAL_TASK : "is approved through"
  CONFIG_VERSION ||--o{ BOOKING : "is pinned by"
  USER ||--o{ EVENT : organises
  EVENT ||--o{ CO_ORGANISER : "is shared with"
  EVENT ||--o{ GUEST : invites
  USER |o--o{ GUEST : "takes part as"
  CITY ||--o{ EVENT : "lists public"
  GUEST ||--o{ MESSAGE : receives
  EVENT ||--o{ GIFT_CONTRIBUTION : collects
  EVENT |o--o{ BOOKING : "takes place in"
  TEMPLATE ||--o{ DESIGN : "is the base of"
  EVENT |o--o{ DESIGN : uses
  DESIGN ||--o{ EXPORT : produces
  EVENT ||--o{ QUOTE_REQUEST : needs
  QUOTE_REQUEST ||--o{ QUOTE : collects
  PROVIDER_PROFILE ||--o{ QUOTE : sends
  PROVIDER_PROFILE ||--o{ REVIEW : "is rated in"
  PAYOUT_ACCOUNT ||--o{ PAYMENT : receives
  PAYMENT ||--o{ PAYMENT_EVENT : "is tracked by"
  PAYMENT ||--o| RECEIPT : "is proven by"
  EXPORT |o--o| PAYMENT : "is paid by"
```

## Identity and tenants

| Entity | Key fields |
|---|---|
| `user` | phone (unique, E.164), name, language, city, intents (what they are here for), onboarded at, status |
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
| `event` | organiser, type, title, message, parts[] (name, place, start, end), starts at (first part), status (active, cancelled), visibility (private, public), city (required when public), position (optional; else the city centre), capacity (optional) |
| `city` | slug, name, region, country, position (seeded list; distances are computed without PostGIS) |
| `co_organiser` | event, user, rights |
| `guest` | event, user (when they joined a public event themselves), name, phone (optional, unique per event), category, table, places, invite code (unique, 12 random characters), RSVP status, places and note, responded at, checked in at |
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
