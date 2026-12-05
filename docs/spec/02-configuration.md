# 2. Configuration

JOSENT must adapt to each council, ministry, church or hall owner **without code changes**. Everything below is data: stored in the database, validated against a schema, versioned and audited.

## Principles

1. **Configuration is data.** Each setting group has a JSON Schema. Invalid configuration cannot be saved.
2. **Versioned.** Each change creates a new version, recording who changed it, when, and why (optional comment). Any version can be restored.
3. **Pinned.** A booking keeps the workflow and price version it started with. Later changes never affect requests already in progress.
4. **Safe defaults and templates.** New institutions start from a template ("Council – standard", "Instant booking", "Church") and adjust it.
5. **Simulate before publishing.** Admins can test a workflow or a price rule against a sample request before activating it.
6. **Layered.** Platform defaults → country → institution → hall. The most specific level wins, within limits set by the level above.

## Who can configure what

| Level | Configured by | Examples |
|---|---|---|
| Platform | JOSENT super admin (8.9) | Plans, JOSENT fees, feature flags, aggregators, templates |
| Country | JOSENT super admin | Currency, phone format, operators, taxes, legal texts |
| Institution | Institution admin (7.x settings) | Branding, roles, workflows, payment routing, receipts, notifications |
| Hall | Institution or owner | Pricing, slots, capacity, documents, blackout dates |
| Provider | Provider | Packages, service area, deposit %, availability |

## Institution panel

- **Branding:** name, crest or logo, colours, and the sender name on SMS and WhatsApp where allowed.
- **Modules:** turn on or off halls, public events, reports, the mobile approvals app, and so on.
- **Dashboard:** which widgets appear and in what order (occupancy, revenue, pending requests…).
- **Structure:** departments and sites (e.g. several town halls under one council).
- **Public page:** the institution's halls and events, visible on JOSENT.

## Roles & permissions

- A fixed **catalogue of permissions** (`booking.approve`, `hall.edit`, `payment.view`, `report.export`, `config.workflow.edit`…).
- Institutions build **their own roles** from that catalogue (e.g. "Domain agent", "Head of service", "Mayor", "Finance").
- Permissions can be limited to a scope: all halls, one site, or one hall.
- **Delegation:** a user can delegate their role to another user for a set period (e.g. mayor → deputy mayor during leave). The delegation is logged.
- MFA can be required per role; it is on by default for approvers and admins.

## Approval workflows

A workflow is a list of **steps**. The engine runs any definition, so no council's rules are written in code.

| Setting | Options |
|---|---|
| Trigger | Which requests use it: hall, event type, amount range, date, requester type (person, association, company) |
| Step approver | A role, a named user, or a group. One approval is needed, or all, or N of M |
| Step condition | Run the step only if a condition holds, e.g. `amount > 200 000`, `end_time > 22:00`, `guests > 300` |
| Order | Sequential, or parallel branches that join |
| Deadline (SLA) | Per step, in hours or working days, with a configurable holiday calendar |
| On deadline | Escalate to a role or user, remind, auto-approve, auto-reject, or do nothing |
| Allowed actions | Approve, reject (reason required), ask for more information (the clock pauses), reassign |
| Signature | None, PIN, or OTP |
| Automatic checks | Calendar conflict, documents present, capacity, late hours, requester history. Each can block or only warn |
| Notifications | Who is notified at each step, and on which channel |

Special cases are configurations too:
- **Instant booking:** zero steps.
- **Owner approval only:** one step.
- **Example council circuit (shown in 7.2):** agent → head of service → mayor if the amount is over 200 000 FCFA. This is an example only; each council defines its own rules.

Workflows are also used for other approvals: provider KYC, template publication, public event listings.

## Booking rules (per hall, inherited from the institution)

| Setting | Examples |
|---|---|
| Slots | Full day, half day, evening, custom hours; access and handover times |
| Hold | Whether there is a hold, its duration (e.g. 24–72 h), and what happens when it expires: release, extend once, or escalate |
| Lead time | Minimum notice and maximum advance booking |
| Buffer | Time needed between two bookings (cleaning) |
| Blackout dates | Maintenance, official events |
| Capacity | Seated and standing, with a hard limit or a warning |
| Documents | Required documents per requester type (ID, association statutes, company registration…) |
| Cancellation | Tiers: free until D-30, X% kept after that… |
| Offline bookings | Allowed or not, and who may enter them |

## Pricing (per hall or provider)

- A base price per slot, adjusted by rules: weekday or weekend, season, event type, resident or non-resident, associations and charities (discount or exemption), duration.
- Optional extras: chairs, sound system, cleaning, generator fuel…
- **Deposit:** a percentage or fixed amount, and when it is due (after approval or at request).
- **Balance:** the due date (e.g. D-30), or paid on site.
- **Security deposit:** amount, how it is collected (online, at the counter, by cheque) and how it is returned. This is decided by the owner, because JOSENT does not hold funds.
- **Taxes and fees:** tax lines on receipts, and who pays the JOSENT service fee (payer, owner, or split).

## Payment routing

For each institution, hall owner or provider:

| Setting | Options |
|---|---|
| Payout channel(s) | MoMo merchant, Orange Money merchant, bank account, public treasury account, **cash or counter only** |
| Aggregator | Which integrated aggregator handles their online payments (CinetPay, Kpay…) |
| Routing mode | `split` (the aggregator pays the beneficiary directly), `own_merchant` (payments go to the beneficiary's own aggregator account), or `offline` (JOSENT only records the payment) |
| Accepted methods | MTN MoMo, Orange Money, card, counter |
| Receipts | Template, numbering series (e.g. `DLA1-2027-#####`), official mentions |
| Reconciliation | Export format for the institution's accounting |

Which routing modes work for which aggregator is **still to be confirmed**; see the open questions. The model supports all three, so the answer only switches a setting.

## Notifications

- Templates per event (request received, step approved, hold expiring, payment received…), in French and English.
- Per institution: which events notify whom, on which channels, and at what quiet hours.

## Platform settings (JOSENT Control 8.9)

- Plans and prices: Studio exports, Studio Pro, event packs, provider plans, institution licences.
- JOSENT fees: booking commission %, minimum fee, gift pot fee, payment fees.
- Feature flags, rolled out per percentage, per country or per institution.
- Countries: currency, operators, phone rules, taxes, legal texts. This is how JOSENT expands beyond Cameroon.
- Content: template catalogue, categories, featured items.
