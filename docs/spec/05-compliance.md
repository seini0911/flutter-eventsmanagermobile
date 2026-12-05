# 5. Compliance (Cameroon)

> This is a working checklist, not legal advice. Each point must be **confirmed with a Cameroonian lawyer and accountant** before launch, and the texts checked in their official versions.

## Company

| Step | Notes |
|---|---|
| Legal form | SARL or SAS under OHADA uniform acts. SAS is more flexible for bringing in investors |
| Registration | Through the **CFCE** (Centre de Formalités de Création d'Entreprises): RCCM entry and taxpayer number (**NIU**) |
| Tax | Tax regime by turnover; VAT on JOSENT fees and subscriptions; receipts and invoices that meet DGI requirements |
| Social | CNPS registration when the first employee is hired |
| Brand | Register the **JOSENT** trademark and logo with **OAPI** (covers OAPI member states); register `josent.cm` and the main domains |
| Contracts | Terms of service and privacy policy for users; agreements with institutions (licence, data processing, service levels); agreements with aggregators |

## Personal data: Law No. 2024/017 of 23 December 2024

Cameroon's first general data protection law. It creates a data protection authority and gives an 18-month transition period. Its implementing decrees and the authority's set-up must be followed as they are published.

What JOSENT builds in from day one:

| Obligation | How JOSENT meets it |
|---|---|
| Lawful basis and consent | Clear consent at sign-up, and for marketing separately. Guests see a short notice on the invitation page |
| Purpose and minimisation | Collect only what each feature needs (e.g. guests: name and phone only) |
| Rights of individuals | Access, correction, deletion and objection, from the app and through support, within the legal time limit |
| Security | Encryption, access control, audit log, MFA for staff (see [Architecture § Security](03-architecture.md#security)) |
| Breach notification | Incident procedure, including notifying the authority and the affected users within the legal time limit |
| Prior formalities | Declarations or authorisations with the authority, once it is operational |
| Cross-border transfers | Need the authority's approval: choose hosting accordingly and list the subprocessors (cloud, SMS, WhatsApp) |
| Minors and sensitive data | Avoid by design; prior authorisation where unavoidable |
| Retention | A retention period per data type (e.g. guest lists deleted N months after the event, configurable) |
| Processors | Contracts with each subprocessor; institutions sign a data processing agreement with JOSENT |

## Payments: CEMAC Regulation No. 04/18/CEMAC/UMAC/COBAC

- Payment services are reserved for licensed institutions (banks, payment institutions, e-money issuers), supervised by BEAC/COBAC.
- **JOSENT's position:** JOSENT does not receive, hold or transfer third-party funds. Licensed aggregators (CinetPay, Kpay…) and operators (MTN, Orange) process every payment, and JOSENT is only the technical platform and receives its own fees. This is the reason for the no-custody rule ([ADR-0002](adr/0002-no-fund-custody.md)).
- **To confirm with counsel and the aggregators:** that the routing modes used (`split`, `own_merchant`) keep JOSENT outside the licensing scope. Also the KYC duties for beneficiaries (owners, providers, councils), and the anti-money-laundering obligations that apply through the aggregator.

## Other texts to check

- Law No. 2010/012 on cybersecurity and cybercrime (ANTIC), and Law No. 2010/021 on electronic commerce: online contracts, consumer information, e-signatures.
- Law No. 2011/012 on consumer protection: prices, cancellations, refunds.
- Rules on SMS and WhatsApp messaging: sender IDs, opt-out, and the operators' anti-spam rules.
- Public finance rules for councils (whether revenue must go to the treasury, and the official receipt format). This depends on the councils; see the open questions.
- Intellectual property: designer templates and user-uploaded photos, with a takedown process (8.8).
