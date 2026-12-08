-- +goose Up
-- Profile from onboarding (screen 1.4): city, what the user is here for, and
-- when onboarding was completed (or skipped), so a new device does not ask again.
ALTER TABLE app_user
    ADD COLUMN city         text NOT NULL DEFAULT '' CHECK (char_length(city) <= 80),
    ADD COLUMN intents      text[] NOT NULL DEFAULT '{}'
        CHECK (intents <@ ARRAY['organise', 'rent_hall', 'provide_services', 'institution']::text[]),
    ADD COLUMN onboarded_at timestamptz;

-- +goose Down
ALTER TABLE app_user DROP COLUMN onboarded_at, DROP COLUMN intents, DROP COLUMN city;
