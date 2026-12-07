#!/bin/sh
# Runs once, when the Postgres volume is first created (same roles as
# infra/postgres/init.sql, with the application password from APP_DB_PASSWORD).
# The API connects as josent_app: not a superuser and without BYPASSRLS, so
# row-level security always applies to it.
set -eu
: "${APP_DB_PASSWORD:?APP_DB_PASSWORD is required}"
psql -v ON_ERROR_STOP=1 --no-psqlrc -U "$POSTGRES_USER" -d postgres -v pw="$APP_DB_PASSWORD" <<'SQL'
CREATE ROLE josent_app LOGIN PASSWORD :'pw' NOSUPERUSER NOBYPASSRLS NOCREATEROLE;
CREATE DATABASE josent OWNER josent_app;
SQL
