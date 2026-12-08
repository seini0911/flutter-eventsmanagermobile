# 1. Product

## Users and roles

| Role | Account? | Main surfaces |
|---|---|---|
| Guest | No. Opens a personal link | Light web page (4.x) |
| Organiser | Phone + OTP | Mobile app, web editor (1.x, 2.x, 3.x) |
| Designer | Phone + OTP | Web Studio (2.5): publishes templates and earns a revenue share |
| Hall owner (individual or company) | Phone + OTP + verification | Mobile app, web back-office |
| Provider | Phone + OTP + verification | Mobile app: profile, quotes, calendar |
| Institution staff (agent, head of service, mayor, finance, admin) | Invited by their institution, with MFA | Web back-office (7.x), mobile approvals (7.3) |
| Welcome team | Event access code, no account | Scanner (4.4), works offline |
| JOSENT staff (support, ops, finance, security, owner) | Invited, with MFA | JOSENT Control (8.x) |

One person can hold several roles; an organiser can also be a provider, for example. Permissions are given per role and per institution. See [Configuration § Roles](02-configuration.md#roles--permissions).

## Modules

### M1. Identity and onboarding (1.0–1.5)
- First launch: the user chooses French or English (1.0). It can be changed any time in Profile; the account keeps it for SMS and WhatsApp messages.
- Sign in with phone number + OTP by SMS or WhatsApp. No password.
- OTP: 6 digits, valid 5 min, 5 attempts, resend after 60 s. Rate-limited per phone, per device and per IP.
- Sessions: a short-lived access token and a refresh token bound to the device. The user can see and revoke their devices.
- The profile holds a name, an optional photo, a city and what the user is here for (organise, rent out a hall, offer services, institution). All optional; the step can be skipped and is not asked again. Other data is asked for only when a feature needs it.

### M2. Studio: design and export (2.1–2.5)
- Templates by occasion and culture (wax, toghu, ndop…), in French and English.
- Editors on mobile and web share one document format (JSON scene: pages, layers, text, images, animations).
- Exports, rendered on the server so every device gets the same result:

| Export | Format | Default price (configurable) |
|---|---|---|
| Preview | JPG, watermarked | Free |
| HD image | PNG | 500 FCFA |
| Animated status | MP4, 15 s | 1 000 FCFA |
| Print | PDF with bleed and crop marks | 1 500 FCFA |

- Pay-per-export or Studio Pro subscription. Third-party designers' templates earn a share (default 70/30, configurable).
- Autosave works offline on mobile and syncs when back online.

### M3. Private events (3.1–3.4)
- An event has a programme with several parts (dot, civil, religious, reception…), each with its own place and time.
- Guest list: import from contacts or a file. Tables, places, categories, plus-ones.
- **Personal invitations:** one unique link and QR code per guest, sent by WhatsApp, SMS or link. Sending can be scheduled. Reminders are configurable.
- Dashboard: RSVP rate, check-ins, gift pot total, messages.
- Co-organisers can be invited with limited rights.

### M4. Guest experience (4.1–4.4)
- Invitation page (`josent.cm/i/<code>`): no app and no account. Built for 3G; see [performance budgets](03-architecture.md#performance-on-2g3g).
- RSVP: attending or not, number of people, dietary notes.
- **Gift pot (cagnotte):** contributions are paid to the organiser's payout channel, and JOSENT never holds them. The organiser chooses whether gift amounts are public.
- **Check-in:** the welcome team scans QR codes with the app. It works offline, syncs when online and detects duplicates. Codes are signed, so they cannot be forged.

### M5. Halls marketplace and booking (5.1–5.5)
- Search by city, date, capacity, budget and amenities. Only halls **available on the date** are shown.
- A hall belongs to an owner (individual, company or institution). Each owner sets pricing, booking rules and the approval workflow; see [Configuration](02-configuration.md).
- **Booking lifecycle:**

```
REQUESTED → (HELD) → IN_APPROVAL → APPROVED → DEPOSIT_PAID → BOOKED → COMPLETED
                 ↘ REJECTED / EXPIRED / CANCELLED (at any step before COMPLETED)
```

- **No double booking:** a date range can have only one active hold or booking per hall. The database enforces this, not just the code (see [Architecture](03-architecture.md#booking-integrity)).
- Instant booking is simply a workflow with zero approval steps.
- Owners record **offline bookings** (made at the counter) in the same calendar (7.4).
- Receipts follow the owner's receipt template and numbering.

### M6. Service providers (6.1–6.4)
- Verified profile: packages, portfolio, service area, availability calendar and verified reviews.
- **Quote request:** one request goes to up to N providers (default 5), pre-filled from the event. Providers answer within a configurable time.
- Quotes are compared side by side. Accepting a quote triggers the deposit, paid to the provider's payout channel.
- Reviews can be left only after a completed booking ("verified review").

### M7. Institutions back-office (7.1–7.4)
- Each institution has its own space: branding, users, roles, halls, workflows, payment settings and reports.
- Approval inbox with deadlines; automatic checks (calendar conflict, ID document, capacity, late-hour rules); a decision of approve, reject or ask for more information; comments; signature by PIN.
- Mobile approval for senior staff (7.3).
- Calendar of all halls, with holds, bookings, maintenance blocks and offline bookings.
- Reports: occupancy, revenue, approval delays. They can be exported to CSV or PDF.

### M8. JOSENT Control: super admin (8.1–8.10)
- Overview: users, events, payment volume, JOSENT revenue, map, live alerts.
- Users and usage: DAU/MAU, funnels, retention, feature adoption, devices and network.
- Payments: transactions, aggregator health, daily reconciliation (no custody).
- Revenue: by stream, MRR, take rate, forecast.
- Feedback and support: tickets (WhatsApp, in-app, e-mail), NPS, top problems grouped automatically.
- Infrastructure: service health, latency, errors, database, queues, backups, deploys.
- Security: brute force, bots, fraud signals, blocked IPs, admin anomalies.
- Verification and moderation: KYC queue, template review, reports, disputes.
- Institutions and settings: onboarding, configuration templates, pricing, feature flags.
- Admin team and audit log: roles, MFA, tamper-evident log.

## Notifications
- Channels: push, SMS and WhatsApp (Business API), plus e-mail for staff.
- Every message is a template in French and English, editable per institution where relevant.
- Delivery is retried, falls back to another channel (WhatsApp → SMS) and is tracked.

## Cross-cutting requirements

| Area | Requirement |
|---|---|
| Languages | French and English. The user picks one; it defaults to the phone's language |
| Accessibility | Contrast AA, scalable text, screen-reader labels on key actions |
| Design | One design system ("JOSENT Celebration": violet `#7B4FD6`, gold `#F5A524`, green `#1FB58F`, Plus Jakarta Sans + Inter), shared by Flutter and web |
| Motion | Smooth, purposeful animations (≤ 300 ms, 60 fps). Reduced when the system's "reduce motion" setting is on or on low-end devices |
| Offline | Mobile drafts, guest lists and the scanner work offline |
| Availability | 99.9% monthly for the API and guest pages |
