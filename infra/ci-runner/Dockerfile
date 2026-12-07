# Self-hosted GitHub Actions runner for JOSENT, run as a container on Docker Desktop.
# Base: the official runner image (github.com/actions/runner), pinned.
# Adds what the CI jobs need: Docker Compose/Buildx (Docker's apt repository),
# gcc for `go test -race`, xz/zip for Flutter.
FROM ghcr.io/actions/actions-runner:2.338.2
USER root
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl gnupg \
    && install -m 0755 -d /etc/apt/keyrings \
    && curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc \
    && echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu noble stable" > /etc/apt/sources.list.d/docker.list \
    && apt-get update && apt-get install -y --no-install-recommends \
       docker-compose-plugin docker-buildx-plugin build-essential xz-utils zip wget \
    && rm -rf /var/lib/apt/lists/*
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh
# Runs as root to use the Docker socket of Docker Desktop (the container is the sandbox).
ENV RUNNER_ALLOW_RUNASROOT=1
WORKDIR /home/runner
ENTRYPOINT ["/entrypoint.sh"]
