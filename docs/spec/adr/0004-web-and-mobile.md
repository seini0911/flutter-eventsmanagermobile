# ADR-0004: Next.js for the web, Flutter for mobile

**Status:** accepted · December 2026

## Context
Guests open invitations on cheap phones over 2G/3G, often from WhatsApp. Organisers, owners, providers and approvers need a rich app that works offline. Institutions and JOSENT staff work on desktops.

## Decision
- **Next.js** for everything opened in a browser:
  - **guest pages**, server-rendered with almost no JavaScript;
  - the web Studio;
  - the institution back-office;
  - JOSENT Control.
- **Flutter** (the existing app, keeping BLoC) for the mobile apps on Android first, then iOS.
- Flutter Web is **not** used for guest pages: its first download is too heavy for 2G/3G.
- Both share the design tokens (colours, type, spacing, motion) and API clients generated from the OpenAPI contract.

## Consequences
- Two front-end codebases. Shared design tokens and generated API clients keep them consistent.
- Every guest-facing change is checked against the performance budgets in [Architecture](../03-architecture.md#performance-on-2g3g).
