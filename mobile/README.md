# JOSENT mobile (Flutter)

The JOSENT app for organisers, hall owners, providers, approvers and the welcome team (scanner).
State management: BLoC. Spec: `../docs/spec/` (product, configuration, architecture).

## Run locally
Start the stack first (`docker compose up -d` at the repository root). The app finds the API on its own:
`http://10.0.2.2:18080` on the Android emulator, `http://localhost:18080` elsewhere.
```bash
flutter pub get
flutter run                                                  # or --dart-define=API_BASE_URL=https://… for another API
flutter run -d web-server --web-port 13100                   # in a browser; the stack allows this origin (CORS)
```
No SMS is sent locally: read the sign-in code at `http://localhost:18080/dev/outbox`.

Other switches: `--dart-define=GALLERY=true` opens the design-system gallery; `--dart-define=SEMANTICS=true`
turns on the accessibility tree at launch, for browser tests on the web build.

## What is built
Flow 1 of the designs, on the real API: language choice on first launch (1.0), welcome (1.1), phone (1.2),
code by SMS or WhatsApp (1.3), profile (1.4), home (1.5) with the five tabs. Tabs whose module is not built
yet say so. French and English strings are in `lib/l10n/*.arb` (`flutter gen-l10n` regenerates `lib/l10n/gen`).
Transitions and entrance animations are skipped when the system asks for reduced motion.

`lib/api` talks to the API (tokens in secure storage, refreshed and rotated), `lib/app` holds the router (who may
see which page) and transitions, `lib/features` the screens and their BLoC state.

## Checks (same as CI)
```bash
flutter analyze
flutter test
```

## Build in Docker (no local Flutter needed)
From the repository root:
```bash
docker compose --profile mobile run --rm mobile   # analyze + test, then split-per-ABI release APKs in mobile/build/docker/
```
A phone app cannot *run* inside Docker. The container gives every machine and CI the same SDK for analysis, tests and APK builds.
