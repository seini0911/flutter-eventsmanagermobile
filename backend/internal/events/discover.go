package events

import (
	"context"
	"errors"
	"slices"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/jackc/pgx/v5"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/audit"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/identity"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/db"
)

// City is a place events can be listed in, with its centre.
type City struct {
	Slug   string  `json:"slug"`
	Name   string  `json:"name"`
	Region string  `json:"region"`
	Lat    float64 `json:"lat"`
	Lng    float64 `json:"lng"`
}

// PublicEvent is what anyone sees of a public event: no guest list, no phones.
type PublicEvent struct {
	ID         string     `json:"id"`
	Type       string     `json:"type"`
	Title      string     `json:"title"`
	Message    string     `json:"message"`
	Parts      []Part     `json:"parts"`
	StartsAt   *time.Time `json:"starts_at"`
	Status     string     `json:"status"`
	City       CityRef    `json:"city"`
	Lat        float64    `json:"lat"`
	Lng        float64    `json:"lng"`
	DistanceKm *float64   `json:"distance_km"`
	Host       string     `json:"host"`
	Going      int        `json:"going"`
	Capacity   *int       `json:"capacity"`
	SpotsLeft  *int       `json:"spots_left"`
}

// DiscoverQuery finds public events. With a position (lat/lng, or a city's
// centre) the events within RadiusKm come first, each sorted by date.
type DiscoverQuery struct {
	Lat, Lng *float64
	City     string
	Type     string
	Q        string
	RadiusKm float64
	Limit    int
}

// JoinInput is a member's "I'm coming" to a public event.
type JoinInput struct {
	Places int    `json:"places"`
	Note   string `json:"note"`
}

// Attendance is the member's place at an event.
type Attendance struct {
	InviteCode string `json:"invite_code"`
	RSVPStatus string `json:"rsvp_status"`
	RSVPPlaces int    `json:"rsvp_places"`
}

// Participation is an event the member is a guest of: a public event they
// joined, or a private one they were invited to with their phone number.
type Participation struct {
	InviteCode string `json:"invite_code"`
	RSVPStatus string `json:"rsvp_status"`
	RSVPPlaces int    `json:"rsvp_places"`
	Places     int    `json:"places"`
	Event      struct {
		ID         string     `json:"id"`
		Type       string     `json:"type"`
		Title      string     `json:"title"`
		Parts      []Part     `json:"parts"`
		StartsAt   *time.Time `json:"starts_at"`
		Status     string     `json:"status"`
		Visibility string     `json:"visibility"`
		City       *CityRef   `json:"city"`
		Host       string     `json:"host"`
	} `json:"event"`
}

// Cities lists the cities events can be listed in, by name.
func (s *Service) Cities(ctx context.Context) ([]City, error) {
	out := []City{}
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		rows, err := tx.Query(ctx, `SELECT slug, name, region, lat, lng FROM city ORDER BY name`)
		if err != nil {
			return err
		}
		defer rows.Close()
		for rows.Next() {
			var c City
			if err := rows.Scan(&c.Slug, &c.Name, &c.Region, &c.Lat, &c.Lng); err != nil {
				return err
			}
			out = append(out, c)
		}
		return rows.Err()
	})
	return out, err
}

// The event's position: the venue when given, else its city's centre.
const publicColumns = `e.id, e.type, e.title, e.message, e.parts, e.starts_at, e.status, c.slug, c.name,
	coalesce(e.lat, c.lat), coalesce(e.lng, c.lng), u.name, e.capacity,
	coalesce((SELECT sum(g.rsvp_places) FROM guest g WHERE g.event_id = e.id AND g.rsvp_status = 'attending'), 0)`

const publicFrom = ` FROM event e JOIN city c ON c.slug = e.city JOIN app_user u ON u.id = e.organiser_id `

// Kilometres between the event and ($4, $5), on a sphere: plenty for "near me".
const distanceKm = `(6371 * 2 * asin(sqrt(
	power(sin(radians(coalesce(e.lat, c.lat) - $4) / 2), 2) +
	cos(radians($4)) * cos(radians(coalesce(e.lat, c.lat))) * power(sin(radians(coalesce(e.lng, c.lng) - $5) / 2), 2))))`

func scanPublic(row pgx.Row, withDistance bool) (PublicEvent, error) {
	var e PublicEvent
	dest := []any{&e.ID, &e.Type, &e.Title, &e.Message, &e.Parts, &e.StartsAt, &e.Status, &e.City.Slug, &e.City.Name,
		&e.Lat, &e.Lng, &e.Host, &e.Capacity, &e.Going}
	if withDistance {
		dest = append(dest, &e.DistanceKm)
	}
	if err := row.Scan(dest...); err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return e, ErrNotFound
		}
		return e, err
	}
	if e.Capacity != nil {
		left := max(*e.Capacity-e.Going, 0)
		e.SpotsLeft = &left
	}
	return e, nil
}

// Discover lists public events that have not ended yet.
func (s *Service) Discover(ctx context.Context, q DiscoverQuery) ([]PublicEvent, error) {
	if q.Limit <= 0 || q.Limit > 50 {
		q.Limit = 30
	}
	if q.RadiusKm <= 0 {
		q.RadiusKm = 50
	}
	q.Q = strings.TrimSpace(q.Q)
	if utf8.RuneCountInString(q.Q) > 60 {
		return nil, invalid("search must be at most 60 characters")
	}
	if q.Type != "" && !slices.Contains(Types, q.Type) {
		return nil, invalid("unknown event type")
	}
	if (q.Lat == nil) != (q.Lng == nil) {
		return nil, invalid("give both lat and lng, or neither")
	}
	if q.Lat != nil && (*q.Lat < -90 || *q.Lat > 90 || *q.Lng < -180 || *q.Lng > 180) {
		return nil, invalid("lat or lng out of range")
	}
	out := []PublicEvent{}
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		lat, lng := q.Lat, q.Lng
		if lat == nil && q.City != "" {
			var a, b float64
			err := tx.QueryRow(ctx, `SELECT lat, lng FROM city WHERE slug = $1`, q.City).Scan(&a, &b)
			if errors.Is(err, pgx.ErrNoRows) {
				return invalid("unknown city")
			} else if err != nil {
				return err
			}
			lat, lng = &a, &b
		}
		// $1 type, $2 search, $3 limit; with a position, $4 lat, $5 lng, $6 radius.
		where := `WHERE e.visibility = 'public' AND e.status = 'active'
			AND (e.parts -> -1 ->> 'starts_at')::timestamptz > now() - interval '6 hours'
			AND ($1 = '' OR e.type = $1)
			AND ($2 = '' OR e.title ILIKE '%' || $2 || '%' OR c.name ILIKE '%' || $2 || '%')`
		sql := `SELECT ` + publicColumns + `, NULL::float8` + publicFrom + where + ` ORDER BY e.starts_at, e.id LIMIT $3`
		args := []any{q.Type, likeEscape(q.Q), q.Limit}
		if lat != nil {
			sql = `SELECT ` + publicColumns + `, ` + distanceKm + publicFrom + where +
				` ORDER BY (` + distanceKm + ` > $6), e.starts_at, e.id LIMIT $3`
			args = append(args, *lat, *lng, q.RadiusKm)
		}
		rows, err := tx.Query(ctx, sql, args...)
		if err != nil {
			return err
		}
		defer rows.Close()
		for rows.Next() {
			e, err := scanPublic(rows, true)
			if err != nil {
				return err
			}
			out = append(out, e)
		}
		return rows.Err()
	})
	return out, err
}

// likeEscape makes the user's text match literally inside ILIKE.
func likeEscape(s string) string {
	return strings.NewReplacer(`\`, `\\`, `%`, `\%`, `_`, `\_`).Replace(s)
}

// Public returns one public event. Cancelled ones stay readable, so people
// who joined learn of it; private events are "not found".
func (s *Service) Public(ctx context.Context, id string) (PublicEvent, error) {
	if !uuidRe.MatchString(id) {
		return PublicEvent{}, ErrNotFound
	}
	var e PublicEvent
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		var err error
		e, err = scanPublic(tx.QueryRow(ctx, `SELECT `+publicColumns+publicFrom+
			`WHERE e.id = $1 AND e.visibility = 'public'`, id), false)
		return err
	})
	return e, err
}

// Join makes the member a guest of a public event, or updates their reply.
// If the organiser had already invited their phone number, that invitation
// becomes theirs. Capacity counts confirmed places.
func (s *Service) Join(ctx context.Context, p identity.Principal, id string, in JoinInput, ip string) (Attendance, error) {
	in.Note = strings.TrimSpace(in.Note)
	if in.Places < 1 || in.Places > 10 {
		return Attendance{}, invalid("places must be 1 to 10")
	}
	if utf8.RuneCountInString(in.Note) > 300 {
		return Attendance{}, invalid("the note must be at most 300 characters")
	}
	if !uuidRe.MatchString(id) {
		return Attendance{}, ErrNotFound
	}
	var a Attendance
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		var organiser, status string
		var capacity *int
		// The lock serialises joins, so two people cannot take the last place.
		err := tx.QueryRow(ctx, `SELECT organiser_id, status, capacity FROM event
			WHERE id = $1 AND visibility = 'public' FOR UPDATE`, id).Scan(&organiser, &status, &capacity)
		if errors.Is(err, pgx.ErrNoRows) {
			return ErrNotFound
		} else if err != nil {
			return err
		}
		if status == "cancelled" {
			return ErrClosed
		}
		if organiser == p.UserID {
			return invalid("you organise this event")
		}
		var guestID *string
		var places int
		err = tx.QueryRow(ctx, `SELECT id, places FROM guest WHERE event_id = $1 AND (user_id = $2 OR phone = $3)
			ORDER BY user_id IS NULL LIMIT 1`, id, p.UserID, p.Phone).Scan(&guestID, &places)
		if err != nil && !errors.Is(err, pgx.ErrNoRows) {
			return err
		}
		if capacity != nil {
			var taken int
			if err := tx.QueryRow(ctx, `SELECT coalesce(sum(rsvp_places), 0) FROM guest
				WHERE event_id = $1 AND rsvp_status = 'attending' AND id IS DISTINCT FROM $2`, id, guestID).Scan(&taken); err != nil {
				return err
			}
			if taken+in.Places > *capacity {
				return ErrFull
			}
		}
		if guestID != nil {
			err = tx.QueryRow(ctx, `UPDATE guest SET user_id = $2, places = greatest(places, $3), rsvp_status = 'attending',
					rsvp_places = $3, rsvp_note = $4, responded_at = now(), updated_at = now()
				WHERE id = $1 RETURNING invite_code, rsvp_status, rsvp_places`,
				*guestID, p.UserID, in.Places, in.Note).Scan(&a.InviteCode, &a.RSVPStatus, &a.RSVPPlaces)
		} else {
			var name string
			if err := tx.QueryRow(ctx, `SELECT name FROM app_user WHERE id = $1`, p.UserID).Scan(&name); err != nil {
				return err
			}
			if strings.TrimSpace(name) == "" {
				name = "Participant"
			}
			err = tx.QueryRow(ctx, `INSERT INTO guest (event_id, user_id, name, phone, places, invite_code,
					rsvp_status, rsvp_places, rsvp_note, responded_at)
				VALUES ($1, $2, $3, $4, $5, $6, 'attending', $5, $7, now()) RETURNING invite_code, rsvp_status, rsvp_places`,
				id, p.UserID, name, p.Phone, in.Places, newInviteCode(), in.Note).Scan(&a.InviteCode, &a.RSVPStatus, &a.RSVPPlaces)
		}
		if err != nil {
			return err
		}
		return audit.Append(ctx, tx, audit.Entry{ActorUserID: p.UserID, Action: "event.joined",
			SubjectType: "event", SubjectID: id, Data: map[string]any{"places": in.Places}, IP: ip})
	})
	return a, err
}

// Leave records that the member is no longer coming; the invitation stays,
// so they can change their mind.
func (s *Service) Leave(ctx context.Context, p identity.Principal, id string) (Attendance, error) {
	if !uuidRe.MatchString(id) {
		return Attendance{}, ErrNotFound
	}
	var a Attendance
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		err := tx.QueryRow(ctx, `UPDATE guest g SET rsvp_status = 'declined', rsvp_places = 0, responded_at = now(), updated_at = now()
			FROM event e WHERE e.id = g.event_id AND e.id = $1 AND e.visibility = 'public' AND e.status = 'active'
				AND (g.user_id = $2 OR g.phone = $3)
			RETURNING g.invite_code, g.rsvp_status, g.rsvp_places`, id, p.UserID, p.Phone).Scan(&a.InviteCode, &a.RSVPStatus, &a.RSVPPlaces)
		if errors.Is(err, pgx.ErrNoRows) {
			return ErrNotFound
		}
		return err
	})
	return a, err
}

// Participations lists the events the member is a guest of, upcoming first.
// A private invitation shows up when the organiser used the member's phone
// number: they proved they own it when signing in.
func (s *Service) Participations(ctx context.Context, p identity.Principal) ([]Participation, error) {
	out := []Participation{}
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		rows, err := tx.Query(ctx, `SELECT g.invite_code, g.rsvp_status, g.rsvp_places, g.places,
				e.id, e.type, e.title, e.parts, e.starts_at, e.status, e.visibility, c.slug, c.name, u.name
			FROM guest g JOIN event e ON e.id = g.event_id JOIN app_user u ON u.id = e.organiser_id
				LEFT JOIN city c ON c.slug = e.city
			WHERE (g.user_id = $1 OR g.phone = $2) AND e.organiser_id <> $1
			ORDER BY (e.starts_at < now() - interval '1 day'), CASE WHEN e.starts_at >= now() - interval '1 day' THEN e.starts_at END,
				e.starts_at DESC
			LIMIT 100`, p.UserID, p.Phone)
		if err != nil {
			return err
		}
		defer rows.Close()
		for rows.Next() {
			var x Participation
			ev := &x.Event
			var slug, name *string
			if err := rows.Scan(&x.InviteCode, &x.RSVPStatus, &x.RSVPPlaces, &x.Places,
				&ev.ID, &ev.Type, &ev.Title, &ev.Parts, &ev.StartsAt, &ev.Status, &ev.Visibility, &slug, &name, &ev.Host); err != nil {
				return err
			}
			if slug != nil {
				ev.City = &CityRef{Slug: *slug, Name: *name}
			}
			out = append(out, x)
		}
		return rows.Err()
	})
	return out, err
}
