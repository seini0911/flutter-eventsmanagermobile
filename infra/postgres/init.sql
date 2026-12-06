-- Runs once, when the Postgres volume is first created.
-- The API connects as josent_app: not a superuser and without BYPASSRLS,
-- so the row-level security policies always apply to it.
CREATE ROLE josent_app LOGIN PASSWORD 'josent_app' NOSUPERUSER NOBYPASSRLS NOCREATEROLE;
CREATE DATABASE josent OWNER josent_app;
-- Test databases are created per test package by the postgres superuser.
