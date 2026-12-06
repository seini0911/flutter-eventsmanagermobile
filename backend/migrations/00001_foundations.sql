-- +goose Up
-- R0 foundations: identity, tenants, roles, configuration, payments, audit.
-- Tenant isolation: tables holding tenant data have FORCE ROW LEVEL SECURITY.
-- A transaction sees rows only after setting app.tenant_id (one tenant) or
-- app.scope = 'platform' (cross-tenant, used by identity and JOSENT Control).
-- With neither set, nothing is visible: forgetting a filter fails closed.

CREATE EXTENSION IF NOT EXISTS btree_gist;  -- needed later for booking exclusion constraints

CREATE TABLE app_user (
    id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    phone             text NOT NULL UNIQUE CHECK (phone ~ '^\+[1-9][0-9]{7,14}$'),
    name              text NOT NULL DEFAULT '',
    language          text NOT NULL DEFAULT 'fr' CHECK (language IN ('fr', 'en')),
    status            text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'suspended')),
    is_platform_admin boolean NOT NULL DEFAULT false,
    created_at        timestamptz NOT NULL DEFAULT now(),
    updated_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE device_session (
    id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id            uuid NOT NULL REFERENCES app_user (id) ON DELETE CASCADE,
    device_name        text NOT NULL DEFAULT '',
    refresh_token_hash bytea NOT NULL UNIQUE,
    -- the token replaced by the last rotation; seeing it again means theft
    previous_refresh_hash bytea,
    expires_at         timestamptz NOT NULL,
    last_seen_at       timestamptz NOT NULL DEFAULT now(),
    revoked_at         timestamptz,
    created_at         timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX device_session_prev_idx ON device_session (previous_refresh_hash);
CREATE INDEX device_session_user_idx ON device_session (user_id) WHERE revoked_at IS NULL;

CREATE TABLE tenant (
    id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    type         text NOT NULL CHECK (type IN ('council', 'ministry', 'church', 'company', 'provider', 'individual_owner')),
    name         text NOT NULL CHECK (length(name) BETWEEN 2 AND 200),
    country      text NOT NULL DEFAULT 'CM' CHECK (country ~ '^[A-Z]{2}$'),
    status       text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'active', 'suspended')),
    verification jsonb NOT NULL DEFAULT '{}'::jsonb,
    created_at   timestamptz NOT NULL DEFAULT now(),
    updated_at   timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE role (
    id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id   uuid NOT NULL REFERENCES tenant (id) ON DELETE CASCADE,
    name        text NOT NULL,
    permissions text[] NOT NULL DEFAULT '{}',
    created_at  timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, name)
);

CREATE TABLE membership (
    id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id  uuid NOT NULL REFERENCES tenant (id) ON DELETE CASCADE,
    user_id    uuid NOT NULL REFERENCES app_user (id) ON DELETE CASCADE,
    role_id    uuid NOT NULL REFERENCES role (id) ON DELETE CASCADE,
    -- scope narrows the role, e.g. {"all": true} or {"sites": ["..."], "halls": ["..."]}
    scope      jsonb NOT NULL DEFAULT '{"all": true}'::jsonb,
    valid_from timestamptz NOT NULL DEFAULT now(),
    valid_to   timestamptz,  -- set for delegations
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, user_id, role_id),
    CHECK (valid_to IS NULL OR valid_to > valid_from)
);
CREATE INDEX membership_user_idx ON membership (user_id);

CREATE TABLE config_version (
    id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id  uuid NOT NULL REFERENCES tenant (id) ON DELETE CASCADE,
    grp        text NOT NULL,  -- branding | booking | payment | workflow | notifications ...
    -- '' = the institution level; 'hall:<id>' = one hall (overrides the institution)
    scope      text NOT NULL DEFAULT '' CHECK (scope = '' OR scope ~ '^hall:[0-9a-f-]{36}$'),
    version    integer NOT NULL CHECK (version > 0),
    document   jsonb NOT NULL,
    author_id  uuid REFERENCES app_user (id),
    comment    text NOT NULL DEFAULT '',
    active     boolean NOT NULL DEFAULT false,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, grp, scope, version)
);
CREATE UNIQUE INDEX config_version_one_active ON config_version (tenant_id, grp, scope) WHERE active;

-- Payments: JOSENT never holds third-party funds (ADR-0002). A payment
-- records what an aggregator collected and for whom.
CREATE TABLE payment (
    id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    payer_user_id   uuid NOT NULL REFERENCES app_user (id),
    beneficiary_tenant_id uuid REFERENCES tenant (id),  -- NULL = JOSENT's own fees
    purpose         text NOT NULL CHECK (purpose IN ('export', 'plan', 'deposit', 'balance', 'gift', 'quote')),
    amount          bigint NOT NULL CHECK (amount > 0),  -- in the currency's smallest unit (XAF has none)
    currency        text NOT NULL DEFAULT 'XAF' CHECK (currency ~ '^[A-Z]{3}$'),
    provider        text NOT NULL,
    method          text NOT NULL,  -- mtn_momo | orange_money | card ...
    payer_phone     text NOT NULL,
    routing         text NOT NULL DEFAULT 'platform' CHECK (routing IN ('platform', 'split', 'own_merchant', 'offline')),
    status          text NOT NULL DEFAULT 'created' CHECK (status IN ('created', 'pending', 'succeeded', 'failed', 'expired', 'refunded')),
    provider_ref    text,
    failure_reason  text NOT NULL DEFAULT '',
    idempotency_key text NOT NULL CHECK (length(idempotency_key) BETWEEN 8 AND 200),
    expires_at      timestamptz NOT NULL,
    created_at      timestamptz NOT NULL DEFAULT now(),
    updated_at      timestamptz NOT NULL DEFAULT now(),
    UNIQUE (payer_user_id, idempotency_key),
    UNIQUE (provider, provider_ref)
);
CREATE INDEX payment_pending_idx ON payment (expires_at) WHERE status IN ('created', 'pending');

CREATE TABLE payment_event (
    id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    payment_id        uuid NOT NULL REFERENCES payment (id),
    provider          text NOT NULL,
    provider_event_id text NOT NULL,
    status            text NOT NULL,
    payload           jsonb NOT NULL,
    received_at       timestamptz NOT NULL DEFAULT now(),
    UNIQUE (provider, provider_event_id)  -- a repeated webhook is stored once
);

-- Append-only, hash-chained audit log. Each row's hash covers the previous
-- row's hash, so any edit or deletion breaks the chain and is detectable.
CREATE TABLE audit_log (
    seq           bigserial PRIMARY KEY,
    tenant_id     uuid REFERENCES tenant (id),
    actor_user_id uuid REFERENCES app_user (id),
    action        text NOT NULL,
    subject_type  text NOT NULL DEFAULT '',
    subject_id    text NOT NULL DEFAULT '',
    data          jsonb NOT NULL DEFAULT '{}'::jsonb,
    ip            text NOT NULL DEFAULT '',
    created_at    timestamptz NOT NULL,
    prev_hash     bytea NOT NULL,
    hash          bytea NOT NULL UNIQUE
);
CREATE INDEX audit_log_tenant_idx ON audit_log (tenant_id, seq);

-- +goose StatementBegin
CREATE FUNCTION audit_log_immutable() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'audit_log is append-only';
END;
$$;
-- +goose StatementEnd
CREATE TRIGGER audit_log_no_update BEFORE UPDATE OR DELETE ON audit_log
    FOR EACH ROW EXECUTE FUNCTION audit_log_immutable();

-- The text that each audit hash covers. Computed in SQL from the stored values,
-- so writing and verifying always agree (jsonb and uuid text forms are canonical;
-- the time is rendered in UTC regardless of the session time zone).
-- +goose StatementBegin
CREATE FUNCTION audit_payload(a audit_log) RETURNS bytea LANGUAGE sql IMMUTABLE AS $$
    SELECT convert_to(jsonb_build_array(
        a.seq, a.tenant_id, a.actor_user_id, a.action, a.subject_type, a.subject_id, a.data, a.ip,
        to_char(a.created_at AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"')
    )::text, 'UTF8')
$$;
-- +goose StatementEnd

-- Row-level security on tenant-owned tables.
-- +goose StatementBegin
DO $$
DECLARE t text;
BEGIN
    FOREACH t IN ARRAY ARRAY['role', 'membership', 'config_version'] LOOP
        EXECUTE format('ALTER TABLE %I ENABLE ROW LEVEL SECURITY', t);
        EXECUTE format('ALTER TABLE %I FORCE ROW LEVEL SECURITY', t);
        EXECUTE format($p$CREATE POLICY tenant_isolation ON %I
            USING (current_setting('app.scope', true) = 'platform'
                   OR tenant_id = nullif(current_setting('app.tenant_id', true), '')::uuid)
            WITH CHECK (current_setting('app.scope', true) = 'platform'
                   OR tenant_id = nullif(current_setting('app.tenant_id', true), '')::uuid)$p$, t);
    END LOOP;
END;
$$;
-- +goose StatementEnd

-- +goose Down
DROP TABLE IF EXISTS audit_log, payment_event, payment, config_version, membership, role, tenant, device_session, app_user CASCADE;
DROP FUNCTION IF EXISTS audit_log_immutable(), audit_payload(audit_log);
