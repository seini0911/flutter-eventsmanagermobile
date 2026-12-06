# JOSENT mobile (Flutter)

The JOSENT app for organisers, hall owners, providers, approvers and the welcome team (scanner).
State management: BLoC. Spec: `../docs/spec/` (product, configuration, architecture).

## Run locally
```bash
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:18080   # Android emulator → API on the host
```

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
