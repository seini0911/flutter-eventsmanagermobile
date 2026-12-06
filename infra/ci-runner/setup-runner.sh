#!/usr/bin/env bash
# Installs a GitHub Actions self-hosted runner for this repository.
# Run it inside WSL2 Ubuntu (Docker Desktop → Settings → Resources → WSL
# integration → enable Ubuntu) or on any Linux machine with Docker.
#
#   ./setup-runner.sh <owner/repo> <registration-token>
#
# Get the token with:  gh api -X POST repos/<owner/repo>/actions/runners/registration-token --jq .token
# (or GitHub → Settings → Actions → Runners → New self-hosted runner).
# Then set the repository variable CI_RUNS_ON to ["self-hosted","linux","josent"].
set -euo pipefail

REPO="${1:?usage: setup-runner.sh <owner/repo> <token>}"
TOKEN="${2:?usage: setup-runner.sh <owner/repo> <token>}"
# Official release from github.com/actions/runner; the SHA-256 is the one published in the release notes.
VERSION="2.338.2"
SHA256="baebf204307bac6193480852732f0aba2ae97b6c5597c244f4d5558390147c40"
DIR="${RUNNER_DIR:-$HOME/actions-runner-josent}"

command -v docker >/dev/null || { echo "Docker is required (enable Docker Desktop's WSL integration)."; exit 1; }
for tool in curl tar git unzip xz jq; do
  command -v "$tool" >/dev/null || { sudo apt-get update && sudo apt-get install -y curl tar git unzip xz-utils jq; break; }
done

mkdir -p "$DIR" && cd "$DIR"
ARCHIVE="actions-runner-linux-x64-${VERSION}.tar.gz"
curl -fsSLo "$ARCHIVE" "https://github.com/actions/runner/releases/download/v${VERSION}/${ARCHIVE}"
echo "${SHA256}  ${ARCHIVE}" | sha256sum -c -
tar xzf "$ARCHIVE" && rm "$ARCHIVE"
sudo ./bin/installdependencies.sh

./config.sh --unattended --replace \
  --url "https://github.com/${REPO}" --token "$TOKEN" \
  --name "josent-$(hostname)" --labels "self-hosted,linux,josent" --work _work

# Run as a service so it survives restarts (systemd must be enabled in WSL: /etc/wsl.conf [boot] systemd=true).
if pidof systemd >/dev/null; then
  sudo ./svc.sh install "$USER" && sudo ./svc.sh start
else
  echo "systemd is off: start the runner with  $DIR/run.sh"
fi
