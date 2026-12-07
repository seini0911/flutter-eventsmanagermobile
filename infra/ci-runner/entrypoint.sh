#!/usr/bin/env bash
# Registers the runner on first start (needs RUNNER_TOKEN), then runs it.
# The registration is kept in the "runner-home" volume, so later starts need no token.
set -euo pipefail
cd /home/runner
if [ ! -f .runner ]; then
  : "${RUNNER_TOKEN:?first start: set RUNNER_TOKEN (see infra/ci-runner/README.md)}"
  ./config.sh --unattended --replace \
    --url "https://github.com/${RUNNER_REPO:?set RUNNER_REPO}" --token "$RUNNER_TOKEN" \
    --name "${RUNNER_NAME:-josent-docker}" --labels "self-hosted,linux,josent" \
    --work "${RUNNER_WORKDIR:?set RUNNER_WORKDIR}"
else
  # Keep the saved registration's work folder in step with RUNNER_WORKDIR.
  jq --arg w "${RUNNER_WORKDIR:?set RUNNER_WORKDIR}" '.workFolder = $w' .runner > .runner.new && mv .runner.new .runner
fi
exec ./run.sh
