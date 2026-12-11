-- +goose Up
-- Public events near you: an organiser may list an event publicly in a city
-- (optionally at the venue's exact position), with an optional capacity, and
-- any signed-in user may join it. Joining makes them a guest of the event.

-- Cities with their centre, to place events and measure distances without a
-- map service. Data, not code: more can be added by a later migration or admin.
CREATE TABLE city (
    slug    text PRIMARY KEY CHECK (slug ~ '^[a-z0-9-]{2,40}$'),
    name    text NOT NULL CHECK (char_length(name) BETWEEN 1 AND 80),
    region  text NOT NULL DEFAULT '' CHECK (char_length(region) <= 80),
    country text NOT NULL DEFAULT 'CM' CHECK (country ~ '^[A-Z]{2}$'),
    lat     double precision NOT NULL CHECK (lat BETWEEN -90 AND 90),
    lng     double precision NOT NULL CHECK (lng BETWEEN -180 AND 180)
);

INSERT INTO city (slug, name, region, lat, lng) VALUES
    ('douala', 'Douala', 'Littoral', 4.0511, 9.7679),
    ('yaounde', 'Yaoundé', 'Centre', 3.8480, 11.5021),
    ('bafoussam', 'Bafoussam', 'Ouest', 5.4781, 10.4176),
    ('bamenda', 'Bamenda', 'Nord-Ouest', 5.9631, 10.1591),
    ('garoua', 'Garoua', 'Nord', 9.3017, 13.3921),
    ('maroua', 'Maroua', 'Extrême-Nord', 10.5910, 14.3159),
    ('ngaoundere', 'Ngaoundéré', 'Adamaoua', 7.3277, 13.5847),
    ('bertoua', 'Bertoua', 'Est', 4.5774, 13.6846),
    ('ebolowa', 'Ebolowa', 'Sud', 2.9000, 11.1500),
    ('kribi', 'Kribi', 'Sud', 2.9395, 9.9100),
    ('sangmelima', 'Sangmélima', 'Sud', 2.9333, 11.9833),
    ('limbe', 'Limbe', 'Sud-Ouest', 4.0186, 9.2043),
    ('buea', 'Buea', 'Sud-Ouest', 4.1527, 9.2410),
    ('kumba', 'Kumba', 'Sud-Ouest', 4.6363, 9.4469),
    ('nkongsamba', 'Nkongsamba', 'Littoral', 4.9547, 9.9404),
    ('edea', 'Edéa', 'Littoral', 3.8000, 10.1333),
    ('dschang', 'Dschang', 'Ouest', 5.4500, 10.0667),
    ('foumban', 'Foumban', 'Ouest', 5.7270, 10.9000),
    ('mbouda', 'Mbouda', 'Ouest', 5.6260, 10.2540),
    ('bafang', 'Bafang', 'Ouest', 5.1500, 10.1833),
    ('kumbo', 'Kumbo', 'Nord-Ouest', 6.2000, 10.6667),
    ('kousseri', 'Kousseri', 'Extrême-Nord', 12.0769, 15.0306),
    ('mbalmayo', 'Mbalmayo', 'Centre', 3.5167, 11.5000),
    ('obala', 'Obala', 'Centre', 4.1667, 11.5333);

ALTER TABLE event
    ADD COLUMN visibility text NOT NULL DEFAULT 'private' CHECK (visibility IN ('private', 'public')),
    ADD COLUMN city       text REFERENCES city (slug),
    -- the venue's position when the organiser gave it; else the city centre is used
    ADD COLUMN lat        double precision CHECK (lat BETWEEN -90 AND 90),
    ADD COLUMN lng        double precision CHECK (lng BETWEEN -180 AND 180),
    ADD COLUMN capacity   int CHECK (capacity BETWEEN 1 AND 100000),
    ADD CONSTRAINT event_public_city CHECK (visibility = 'private' OR city IS NOT NULL),
    ADD CONSTRAINT event_position CHECK ((lat IS NULL) = (lng IS NULL));
CREATE INDEX event_public_idx ON event (starts_at) WHERE visibility = 'public' AND status = 'active';

-- The member behind a guest, when they joined a public event themselves.
ALTER TABLE guest ADD COLUMN user_id uuid REFERENCES app_user (id) ON DELETE SET NULL;
CREATE UNIQUE INDEX guest_event_user_idx ON guest (event_id, user_id) WHERE user_id IS NOT NULL;
CREATE INDEX guest_user_idx ON guest (user_id) WHERE user_id IS NOT NULL;
CREATE INDEX guest_phone_idx ON guest (phone) WHERE phone IS NOT NULL;

-- +goose Down
DROP INDEX IF EXISTS guest_phone_idx, guest_user_idx, guest_event_user_idx;
ALTER TABLE guest DROP COLUMN IF EXISTS user_id;
DROP INDEX IF EXISTS event_public_idx;
ALTER TABLE event DROP CONSTRAINT IF EXISTS event_position, DROP CONSTRAINT IF EXISTS event_public_city,
    DROP COLUMN IF EXISTS capacity, DROP COLUMN IF EXISTS lng, DROP COLUMN IF EXISTS lat,
    DROP COLUMN IF EXISTS city, DROP COLUMN IF EXISTS visibility;
DROP TABLE IF EXISTS city;
