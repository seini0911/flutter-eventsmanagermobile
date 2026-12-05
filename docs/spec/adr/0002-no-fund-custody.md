# ADR-0002: JOSENT never holds third-party funds

**Status:** accepted · December 2026

## Context
Users pay councils, hall owners, providers and organisers (gift pots) through JOSENT. Holding that money would make JOSENT a payment institution under CEMAC rules: a licence, capital requirements and supervision. It would also create a risk of fraud and loss.

## Decision
Third-party money always goes **from the payer to the beneficiary** through a licensed aggregator or operator. JOSENT only:
- starts and tracks payments,
- receives **its own fees** (exports, plans, commissions),
- records offline payments that the beneficiary declares.

Each beneficiary's routing mode is configurable: `split`, `own_merchant` or `offline`.

## Consequences
- Refunds and security deposits are handled by the beneficiary. JOSENT records them, provides the tools and enforces the stated policy, but does not move the money.
- Which routing modes each aggregator supports must be confirmed (see the open questions). The model does not change whatever the answer.
- Reconciliation compares JOSENT records with aggregator reports every day.
