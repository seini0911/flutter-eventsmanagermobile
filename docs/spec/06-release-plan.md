# 6. Release plan

No fixed dates. Each release ships when it meets its exit criteria, because quality comes before speed. Two tracks run in parallel from the start.

## R0: Foundations (both tracks depend on it)

- Repository layout, CI/CD, staging and production environments, infrastructure as code.
- Identity (phone + OTP), sessions and devices, roles and permissions, tenants and row-level security.
- Configuration service: versioned JSON-Schema settings, layered from platform down to hall.
- Workflow engine (generic, tested on its own).
- Payment adapter interface + one aggregator in sandbox; idempotent webhooks; reconciliation job.
- Notifications (SMS, WhatsApp, push) with templates in French and English.
- Audit log, observability, backups with a restore test.
- Design system implemented in Flutter and Next.js (tokens, components, motion).
- **Exit:** a test user can sign in, a sandbox payment succeeds end to end, and the audit log and dashboards work.

## R1: launch

### Track A: Studio and private events (flows 1–4)

- Studio: template catalogue, mobile and web editors, server rendering, paid exports.
- Events: programme, guest list, personal invitations, scheduled sending, reminders, dashboard.
- Guest pages: invitation, RSVP, offline check-in scanner.
- Public events near you (brought forward from R3): an event can be public, with a city, optionally the venue's position and a number of places. Anyone signed in finds those near the phone's or browser's position (else their city), and joins with 1 to 10 places. "J'y participe" lists the events joined and the invitations sent to the user's number. One account both organises and takes part. Moderation of public listings is still to define.
- Gift pot: **only after** the payout routing for organisers is confirmed with the aggregators.
- JOSENT Control core: overview, users, payments, support, infrastructure, security, KYC, settings, audit (8.x).
- **Exit:**
  - 3G budgets are met on a real low-end Android phone;
  - an external penetration test is passed;
  - 20 real events are run with friendly users.

### Track B: Halls and institutions (flows 5 and 7), pilot with one council

- Institution back-office with full configuration: branding, roles, workflows, booking rules, pricing, payment routing, receipts.
- Hall catalogue, calendar, holds, bookings, offline bookings, mobile approvals.
- Public hall search, booking request and tracking.
- **Starts once** the pilot council has clarified its payment and approval rules. They are entered as configuration, not code.
- **Exit:** the pilot council runs real bookings for 4 weeks with no double booking and every approval traced.

## R2: Marketplace growth

- Service providers (flow 6): verified profiles, quote requests, comparison, deposits, verified reviews.
- Halls owned by individuals and companies; instant booking.
- Designer marketplace with revenue share.
- More aggregators; operators directly if useful.

## R3: Public events and institutions at scale

- Ticketing and artists' broadcasting (public listings arrived in R1).
- Ministry of Tourism use cases: event calendar and listings.
- More councils onboarded from configuration templates.
- Other countries through country settings (currency, operators, taxes, legal texts).

## Definition of done (for every feature)

- Behaviour matches this spec and the prototype; French and English texts are complete.
- Tests are automated (unit tests, plus integration tests for payments, bookings and workflows).
- Permissions and tenant isolation are checked; sensitive actions are audited.
- The feature works on 3G within budget and handles offline and error states.
- Metrics and alerts are in place, and the feature appears in JOSENT Control where relevant.
- User-facing help and support macros are updated.
