# syntax=docker/dockerfile:1
# JOSENT mobile toolchain, built only from official sources:
#   Flutter release archive (Google, SHA-256 checked) + Android command-line tools (Google, SHA-1 checked).
# A phone app cannot run in Docker; this image analyses, tests and builds the APK
# identically on every machine and in CI.
#
#   docker build --target ci .                       analyze + test
#   docker compose --profile mobile run --rm mobile  build release APKs into mobile/build/docker/

FROM debian:trixie-slim AS sdk
ARG FLUTTER_VERSION=3.35.4
ARG FLUTTER_SHA256=151c75539aa1c01b874954d7b6e0006a622a3f12c76fd7f1fcafad27e6a2d68a
ARG ANDROID_TOOLS=commandlinetools-linux-17093898_latest.zip
ARG ANDROID_TOOLS_SHA1=004febf4fc1c08a429c3a8bb9811ce5b48c69652
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates curl git unzip xz-utils zip openjdk-21-jdk-headless \
    && rm -rf /var/lib/apt/lists/*
ENV FLUTTER_HOME=/opt/flutter ANDROID_HOME=/opt/android-sdk PUB_CACHE=/opt/pub-cache \
    FLUTTER_SUPPRESS_ANALYTICS=true CI=true
ENV PATH=$FLUTTER_HOME/bin:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH
RUN curl -fsSLo /tmp/flutter.tar.xz https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz \
    && echo "${FLUTTER_SHA256}  /tmp/flutter.tar.xz" | sha256sum -c - \
    && tar -xJf /tmp/flutter.tar.xz -C /opt && rm /tmp/flutter.tar.xz \
    && git config --global --add safe.directory /opt/flutter \
    && flutter config --no-analytics --no-cli-animations >/dev/null && dart --disable-analytics
RUN curl -fsSLo /tmp/tools.zip https://dl.google.com/android/repository/${ANDROID_TOOLS} \
    && echo "${ANDROID_TOOLS_SHA1}  /tmp/tools.zip" | sha1sum -c - \
    && mkdir -p $ANDROID_HOME/cmdline-tools && unzip -q /tmp/tools.zip -d /tmp/t \
    && mv /tmp/t/cmdline-tools $ANDROID_HOME/cmdline-tools/latest && rm -rf /tmp/tools.zip /tmp/t \
    && yes | sdkmanager --licenses >/dev/null && sdkmanager "platform-tools" >/dev/null \
    && flutter precache --android >/dev/null

# Dependencies (re-run only when pubspec changes)
FROM sdk AS deps
WORKDIR /app
COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get --enforce-lockfile

# Same checks as CI: no errors or warnings allowed (style infos are reported)
FROM deps AS ci
COPY . .
RUN flutter analyze --no-fatal-infos && flutter test

# Release APKs, one per CPU architecture (smaller downloads on 2G/3G).
FROM ci AS apk
RUN --mount=type=cache,target=/root/.gradle \
    flutter build apk --release --split-per-abi
CMD ["sh", "-c", "mkdir -p /out && cp build/app/outputs/flutter-apk/*.apk /out/ && ls -lh /out"]
