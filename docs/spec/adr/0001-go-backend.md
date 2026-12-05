# ADR-0001: Go for the backend

**Status:** accepted · December 2026

## Context
The backend needs to be reliable, secure and easy to maintain for years by a small team that will grow. Its workload is mostly APIs, background jobs, webhooks and calls to rendering tools. Rust and Go were both considered.

## Decision
Use **Go**, structured as a **modular monolith** with an API process and a worker process.

## Why not Rust
Rust offers stronger memory and type guarantees and lower resource use. Those gains matter little for an I/O-bound API, where most time is spent waiting on the database and on payment providers. Rust also costs more:
- fewer developers to hire in Cameroon and the region;
- slower development and onboarding;
- longer compile times.

Go is already memory-safe, has a mature ecosystem for this work (PostgreSQL drivers, job queues, OpenTelemetry, payment SDKs), and builds small, fast binaries.

## Consequences
- Use strict linting and static checks (`golangci-lint`, `go vet`) and a clear layout per module.
- Rust remains an option for an isolated, CPU-heavy component later (e.g. rendering) if profiling shows a need.
