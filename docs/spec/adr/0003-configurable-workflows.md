# ADR-0003: Approvals and institution rules as configuration

**Status:** accepted · December 2026

## Context
Each council, ministry or church has its own approval steps, thresholds, deadlines, payment routing and receipts, and these rules change over time. They are not yet known in detail.

## Decision
Build a **generic workflow engine** and a **versioned configuration service**. Institutions describe their rules as data, validated by JSON Schema, using the institution panel. No institution's rules are written in code. Requests in progress keep the version they started with.

## Consequences
- More upfront work (engine, schemas, editor, simulation), but onboarding a new institution becomes configuration rather than development.
- The engine needs extensive automated tests (conditions, parallel steps, deadlines, escalation, delegation).
- Templates ("Council – standard", "Instant booking") keep setup simple for most institutions.
