-- +goose Up
-- Private events (flow 3) and the guest side (flow 4): an event with a
-- programme of parts, its guests, and one personal invitation code per guest.
-- Events belong to the organiser, not to a tenant (they are read through the
-- platform scope and filtered by organiser in the service).

CREATE TABLE event (
    id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    organiser_id uuid NOT NULL REFERENCES app_user (id) ON DELETE CASCADE,
    type         text NOT NULL CHECK (type IN ('wedding', 'dot', 'birthday', 'baptism', 'funeral', 'corporate', 'other')),
    title        text NOT NULL CHECK (char_length(title) BETWEEN 1 AND 120),
    -- a few words from the hosts shown on the invitation
    message      text NOT NULL DEFAULT '' CHECK (char_length(message) <= 1000),
    -- programme: [{name, place, starts_at, ends_at?}], ordered by start
    parts        jsonb NOT NULL DEFAULT '[]' CHECK (jsonb_typeof(parts) = 'array'),
    starts_at    timestamptz,  -- start of the first part, kept for sorting
    status       text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'cancelled')),
    created_at   timestamptz NOT NULL DEFAULT now(),
    updated_at   timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX event_organiser_idx ON event (organiser_id, starts_at);

CREATE TABLE guest (
    id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    event_id      uuid NOT NULL REFERENCES event (id) ON DELETE CASCADE,
    name          text NOT NULL CHECK (char_length(name) BETWEEN 1 AND 120),
    phone         text CHECK (phone ~ '^\+[1-9][0-9]{7,14}$'),
    category      text NOT NULL DEFAULT '' CHECK (char_length(category) <= 40),
    table_label   text NOT NULL DEFAULT '' CHECK (char_length(table_label) <= 40),
    places        int NOT NULL DEFAULT 1 CHECK (places BETWEEN 1 AND 20),
    -- unguessable: the invitation link is the only credential a guest has
    invite_code   text NOT NULL UNIQUE CHECK (invite_code ~ '^[a-z2-9]{12}$'),
    rsvp_status   text NOT NULL DEFAULT 'pending' CHECK (rsvp_status IN ('pending', 'attending', 'declined')),
    rsvp_places   int NOT NULL DEFAULT 0 CHECK (rsvp_places BETWEEN 0 AND places),
    rsvp_note     text NOT NULL DEFAULT '' CHECK (char_length(rsvp_note) <= 300),
    responded_at  timestamptz,
    checked_in_at timestamptz,
    created_at    timestamptz NOT NULL DEFAULT now(),
    updated_at    timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX guest_event_idx ON guest (event_id, name);
CREATE UNIQUE INDEX guest_event_phone_idx ON guest (event_id, phone) WHERE phone IS NOT NULL;

-- +goose Down
DROP TABLE IF EXISTS guest, event;
