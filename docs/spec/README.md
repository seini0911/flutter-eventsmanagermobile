# JOSENT: specification

**JOSENT: Join, Share & Enjoy Events.** An event platform for Cameroon, and later for other African countries that use MTN MoMo and Orange Money.

Status: **draft v0.1**, December 2026. Owner: Gamaliel.

## Read in this order

| # | Document | What it answers |
|---|---|---|
| 1 | [Product](01-product.md) | Who uses JOSENT, and what each module does |
| 2 | [Configuration](02-configuration.md) | What councils, owners and JOSENT can configure without code |
| 3 | [Architecture](03-architecture.md) | Stack, system design, payments, performance on 2G/3G, security |
| 4 | [Data model](04-data-model.md) | Main entities and how they relate |
| 5 | [Compliance](05-compliance.md) | Company, data protection and payment rules in Cameroon |
| 6 | [Release plan](06-release-plan.md) | What ships first, and in what order |
| – | [Decisions (ADR)](adr/) | Why we chose what we chose |

The visual reference is the 41-screen prototype: flows 1–8, Stitch project `2198861951575431101`. Screen numbers such as **5.3** in this spec refer to it.

## Principles

1. **No account unless needed.** Guests never sign up. Organisers sign in with phone + OTP only when they need to save, publish or pay.
2. **JOSENT never holds third-party money.** Payments go to the beneficiary, and JOSENT keeps only its own fees. See [ADR-0002](adr/0002-no-fund-custody.md).
3. **Configure, don't hard-code.** Approval steps, payment routing, prices, holds, roles and branding are data, set per institution. See [Configuration](02-configuration.md).
4. **Fast on a cheap phone and a weak network.** Every screen must be usable on 3G and degrade gracefully on 2G.
5. **Secure and auditable by default.** Every sensitive action is logged and attributable.
6. **French and English** everywhere. No other languages for now.

## Open questions (to clarify with councils and payment providers)

These are **not decided**. The design keeps them configurable so that the answers do not change the architecture.

- Can CinetPay or Kpay pay a council or a provider directly (split payment or payout to a third party)?
- Where must council money go: the municipal treasury, a merchant account, or cash at the counter?
- Approval rules for each council: steps, amount thresholds, deadlines, escalation and delegation.
- How long a requested date is held, and what happens when the hold expires.
- Refunds and security deposits: who refunds, how, and within what time.

## Glossary

| Term | Meaning |
|---|---|
| Organiser | A person who creates an event (wedding, funeral, birthday…) |
| Guest | A person invited to an event. Has no account |
| Institution / tenant | An organisation with its own space on JOSENT: council, ministry, church, hall company |
| Hall owner | An individual or institution that rents halls |
| Provider | A service business: caterer, decorator, DJ, photographer… |
| Hold | A temporary reservation of a date while a booking is being approved |
| Workflow | A configurable sequence of approval steps |
| Payout channel | Where a beneficiary receives money: MoMo or Orange Money merchant account, bank, treasury, cash |
| Aggregator | A licensed payment provider that JOSENT integrates with (CinetPay, Kpay…) |
