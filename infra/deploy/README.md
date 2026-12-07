# Deploying JOSENT on one server

A provider-neutral deployment: one Linux server, Docker, and this folder. It works
on any VPS or on a machine in a local data centre, so no cloud provider has to be
chosen first. Moving to managed services later (database, object storage) changes
the settings in `.env`, not the application.

```
Internet ──443──▶ Caddy ──▶ web  (WEB_DOMAIN: the site)
                        └─▶ api  (API_DOMAIN: mobile app, aggregator webhooks)
                 internal only: postgres, redis, worker, backup, prometheus/grafana
```

Only Caddy listens publicly (80 and 443). It obtains and renews HTTPS certificates
from Let's Encrypt, adds HSTS and compression, and overwrites any `X-Forwarded-For`
a client sends, so per-IP rate limits see the real address.

## Server

- Ubuntu 24.04 LTS or Debian 13, 2 vCPU, 4 GB RAM, 40 GB SSD is enough for staging.
- Docker Engine with the compose plugin (`https://docs.docker.com/engine/install/`).
- Firewall: allow 22 (SSH, keys only), 80 and 443; nothing else.
- DNS: A (and AAAA) records for `WEB_DOMAIN` and `API_DOMAIN` pointing to the server.

## First deployment

```sh
git clone https://github.com/seini0911/flutter-eventsmanagermobile.git josent
cd josent/infra/deploy
cp .env.example .env && chmod 600 .env
# fill .env: domains, ACME_EMAIL, and each secret from `openssl rand -hex 32`
docker compose up -d --build --wait
```

Check: `https://WEB_DOMAIN` shows the site, `https://API_DOMAIN/readyz` answers
`{"checks":{"database":"ok","redis":"ok"},"status":"OK",...}`, and `docker compose ps` lists every service as healthy.

## Updating

```sh
git pull && docker compose up -d --build --wait
```

The API applies database migrations when it starts; the worker waits for it.

## Stand-in providers (staging)

Until the real providers are contracted, staging runs on stand-ins. Production
(`APP_ENV=prod`) refuses to start with them.

| What | Stand-in | Operator command on the server |
|---|---|---|
| SMS / WhatsApp | `MESSAGING_PROVIDER=outbox`: messages stay on the server | `docker compose exec api /josent outbox +2376XXXXXXXX` prints that phone's messages, such as a sign-in code |
| MoMo / Orange Money | `PAYMENT_PROVIDERS=sandbox`: simulated payments | `docker compose exec api /josent sandbox-pay SBX-… approve` (or `decline`) settles a payment and sends the signed webhook |

These commands work only with shell access to the server; the HTTP routes that do
the same exist only in development.

## Backups

The `backup` service dumps the database every `BACKUP_INTERVAL` seconds (default
daily), keeps `BACKUP_RETENTION_DAYS` (default 14), and restores each dump into a
scratch database to prove it (schema, row-level security, audit hash chain). The
service turns unhealthy in `docker compose ps` when no backup has passed within two
intervals.

A backup on the same disk is not enough. Set `BACKUP_HOST_DIR=/srv/josent/backups`
and copy that folder elsewhere every day, for example with `rclone` to object storage
or `rsync` to another machine.

## Dashboards

```sh
GRAFANA_ADMIN_PASSWORD=… docker compose --profile obs up -d   # or set it in .env
ssh -L 3000:127.0.0.1:3000 user@server                          # then http://localhost:3000
```

## Test locally

`*.localhost` names get certificates from Caddy's own CA, so the whole stack runs
on a workstation: set `WEB_DOMAIN=localhost`, `API_DOMAIN=api.localhost`,
`HTTP_PORT=28880`, `HTTPS_PORT=28443` in a test env file, then
`docker compose --env-file <file> up -d --build --wait` and open
`https://localhost:28443` (accept the local certificate).
