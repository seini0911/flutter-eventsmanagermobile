// Package events holds private events (flow 3) and the guest side (flow 4):
// the programme, the guest list, one personal invitation per guest, and RSVP.
//
// An event belongs to its organiser. Every organiser call filters by the
// caller, so another user's event is simply "not found". Guests have no
// account: their invitation code is their only credential, so it is random
// and long enough not to be guessed.
package events

import (
	"context"
	"crypto/rand"
	"errors"
	"fmt"
	"regexp"
	"slices"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/audit"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/identity"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/db"
)

var (
	ErrNotFound = errors.New("not found")
	ErrConflict = errors.New("a guest with this phone is already invited")
	ErrClosed   = errors.New("this event is cancelled")
	ErrFull     = errors.New("this event is full")
)

// InvalidError explains which field is wrong.
type InvalidError struct{ Msg string }

func (e *InvalidError) Error() string { return e.Msg }

func invalid(format string, a ...any) error { return &InvalidError{Msg: fmt.Sprintf(format, a...)} }

// Types are the kinds of private event (screen 3.1).
var Types = []string{"wedding", "dot", "birthday", "baptism", "funeral", "corporate", "other"}

// Part is one moment of the programme, e.g. the dot, the civil wedding, the reception.
type Part struct {
	Name     string     `json:"name"`
	Place    string     `json:"place"`
	StartsAt time.Time  `json:"starts_at"`
	EndsAt   *time.Time `json:"ends_at,omitempty"`
}

// Stats summarise the replies for the dashboard (screen 3.4).
type Stats struct {
	Guests          int `json:"guests"`
	Places          int `json:"places"`
	Attending       int `json:"attending"`
	AttendingPlaces int `json:"attending_places"`
	Declined        int `json:"declined"`
	Pending         int `json:"pending"`
	CheckedIn       int `json:"checked_in"`
}

// CityRef names the city a public event is listed in.
type CityRef struct {
	Slug string `json:"slug"`
	Name string `json:"name"`
}

type Event struct {
	ID         string     `json:"id"`
	Type       string     `json:"type"`
	Title      string     `json:"title"`
	Message    string     `json:"message"`
	Parts      []Part     `json:"parts"`
	StartsAt   *time.Time `json:"starts_at"`
	Status     string     `json:"status"`
	Visibility string     `json:"visibility"`
	City       *CityRef   `json:"city"`
	Lat        *float64   `json:"lat"`
	Lng        *float64   `json:"lng"`
	Capacity   *int       `json:"capacity"`
	Stats      Stats      `json:"stats"`
	CreatedAt  time.Time  `json:"created_at"`
}

// EventInput creates or replaces an event's details. A public event is
// listed in its city for anyone to find and join; a private one is seen only
// by the guests the organiser invites.
type EventInput struct {
	Type       string   `json:"type"`
	Title      string   `json:"title"`
	Message    string   `json:"message"`
	Parts      []Part   `json:"parts"`
	Visibility string   `json:"visibility"`
	City       string   `json:"city"`
	Lat        *float64 `json:"lat"`
	Lng        *float64 `json:"lng"`
	Capacity   *int     `json:"capacity"`
}

type Guest struct {
	ID          string     `json:"id"`
	Name        string     `json:"name"`
	Phone       *string    `json:"phone"`
	Category    string     `json:"category"`
	Table       string     `json:"table"`
	Places      int        `json:"places"`
	InviteCode  string     `json:"invite_code"`
	RSVPStatus  string     `json:"rsvp_status"`
	RSVPPlaces  int        `json:"rsvp_places"`
	RSVPNote    string     `json:"rsvp_note"`
	RespondedAt *time.Time `json:"responded_at"`
	CheckedInAt *time.Time `json:"checked_in_at"`
}

type GuestInput struct {
	Name     string `json:"name"`
	Phone    string `json:"phone"`
	Category string `json:"category"`
	Table    string `json:"table"`
	Places   int    `json:"places"`
}

// Invitation is what a guest sees on their personal page: no phone numbers,
// no other guests.
type Invitation struct {
	Event struct {
		Type    string `json:"type"`
		Title   string `json:"title"`
		Message string `json:"message"`
		Parts   []Part `json:"parts"`
		Status  string `json:"status"`
		Host    string `json:"host"`
	} `json:"event"`
	Guest struct {
		Name       string `json:"name"`
		Places     int    `json:"places"`
		Table      string `json:"table"`
		RSVPStatus string `json:"rsvp_status"`
		RSVPPlaces int    `json:"rsvp_places"`
		RSVPNote   string `json:"rsvp_note"`
	} `json:"guest"`
}

// RSVPInput is a guest's reply (screen 4.2).
type RSVPInput struct {
	Status string `json:"status"` // attending | declined
	Places int    `json:"places"`
	Note   string `json:"note"`
}

type Service struct {
	DB *pgxpool.Pool
}

var uuidRe = regexp.MustCompile(`^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$`)

// ---- events -----------------------------------------------------------------

func (in *EventInput) clean() error {
	in.Title, in.Message = strings.TrimSpace(in.Title), strings.TrimSpace(in.Message)
	if !slices.Contains(Types, in.Type) {
		return invalid("type must be one of %s", strings.Join(Types, ", "))
	}
	if n := utf8.RuneCountInString(in.Title); n < 1 || n > 120 {
		return invalid("title must be 1 to 120 characters")
	}
	if utf8.RuneCountInString(in.Message) > 1000 {
		return invalid("message must be at most 1000 characters")
	}
	if in.Visibility == "" {
		in.Visibility = "private"
	}
	if in.Visibility != "private" && in.Visibility != "public" {
		return invalid("visibility must be private or public")
	}
	in.City = strings.TrimSpace(in.City)
	if in.Visibility == "public" && in.City == "" {
		return invalid("a public event needs a city")
	}
	if (in.Lat == nil) != (in.Lng == nil) {
		return invalid("give both lat and lng, or neither")
	}
	if in.Lat != nil && (*in.Lat < -90 || *in.Lat > 90 || *in.Lng < -180 || *in.Lng > 180) {
		return invalid("lat or lng out of range")
	}
	if in.Capacity != nil && (*in.Capacity < 1 || *in.Capacity > 100000) {
		return invalid("capacity must be 1 to 100000")
	}
	if len(in.Parts) == 0 || len(in.Parts) > 10 {
		return invalid("the programme needs 1 to 10 parts")
	}
	for i := range in.Parts {
		p := &in.Parts[i]
		p.Name, p.Place = strings.TrimSpace(p.Name), strings.TrimSpace(p.Place)
		if n := utf8.RuneCountInString(p.Name); n < 1 || n > 60 {
			return invalid("each part needs a name of 1 to 60 characters")
		}
		if utf8.RuneCountInString(p.Place) > 120 {
			return invalid("a place must be at most 120 characters")
		}
		if p.StartsAt.IsZero() {
			return invalid("each part needs a start time")
		}
		if p.EndsAt != nil && !p.EndsAt.After(p.StartsAt) {
			return invalid("a part must end after it starts")
		}
	}
	slices.SortStableFunc(in.Parts, func(a, b Part) int { return a.StartsAt.Compare(b.StartsAt) })
	return nil
}

const eventColumns = `e.id, e.type, e.title, e.message, e.parts, e.starts_at, e.status, e.created_at,
	e.visibility, c.slug, c.name, e.lat, e.lng, e.capacity,
	count(g.id), coalesce(sum(g.places), 0),
	count(g.id) FILTER (WHERE g.rsvp_status = 'attending'),
	coalesce(sum(g.rsvp_places) FILTER (WHERE g.rsvp_status = 'attending'), 0),
	count(g.id) FILTER (WHERE g.rsvp_status = 'declined'),
	count(g.id) FILTER (WHERE g.rsvp_status = 'pending'),
	count(g.id) FILTER (WHERE g.checked_in_at IS NOT NULL)`

func scanEvent(row pgx.Row) (Event, error) {
	var e Event
	s := &e.Stats
	var slug, name *string
	err := row.Scan(&e.ID, &e.Type, &e.Title, &e.Message, &e.Parts, &e.StartsAt, &e.Status, &e.CreatedAt,
		&e.Visibility, &slug, &name, &e.Lat, &e.Lng, &e.Capacity,
		&s.Guests, &s.Places, &s.Attending, &s.AttendingPlaces, &s.Declined, &s.Pending, &s.CheckedIn)
	if errors.Is(err, pgx.ErrNoRows) {
		return e, ErrNotFound
	}
	if slug != nil {
		e.City = &CityRef{Slug: *slug, Name: *name}
	}
	return e, err
}

// eventFrom joins what eventColumns reads.
const eventFrom = ` FROM event e LEFT JOIN city c ON c.slug = e.city LEFT JOIN guest g ON g.event_id = e.id `

// nullable turns an empty city into NULL.
func nullable(s string) *string {
	if s == "" {
		return nil
	}
	return &s
}

func cityError(err error) error {
	var pe *pgconn.PgError
	if errors.As(err, &pe) && pe.Code == "23503" && pe.ConstraintName == "event_city_fkey" {
		return invalid("unknown city")
	}
	return err
}

// Create starts a new event for the caller.
func (s *Service) Create(ctx context.Context, p identity.Principal, in EventInput, ip string) (Event, error) {
	if err := in.clean(); err != nil {
		return Event{}, err
	}
	var e Event
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		var id string
		if err := tx.QueryRow(ctx, `INSERT INTO event (organiser_id, type, title, message, parts, starts_at,
				visibility, city, lat, lng, capacity)
			VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11) RETURNING id`,
			p.UserID, in.Type, in.Title, in.Message, in.Parts, in.Parts[0].StartsAt,
			in.Visibility, nullable(in.City), in.Lat, in.Lng, in.Capacity).Scan(&id); err != nil {
			return cityError(err)
		}
		if err := audit.Append(ctx, tx, audit.Entry{ActorUserID: p.UserID, Action: "event.created",
			SubjectType: "event", SubjectID: id, Data: map[string]any{"type": in.Type, "visibility": in.Visibility}, IP: ip}); err != nil {
			return err
		}
		var err error
		e, err = get(ctx, tx, p.UserID, id)
		return err
	})
	return e, err
}

func get(ctx context.Context, tx pgx.Tx, organiser, id string) (Event, error) {
	if !uuidRe.MatchString(id) {
		return Event{}, ErrNotFound
	}
	return scanEvent(tx.QueryRow(ctx, `SELECT `+eventColumns+eventFrom+`
		WHERE e.id = $1 AND e.organiser_id = $2 GROUP BY e.id, c.slug`, id, organiser))
}

// Get returns one of the caller's events with its reply counts.
func (s *Service) Get(ctx context.Context, p identity.Principal, id string) (Event, error) {
	var e Event
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		var err error
		e, err = get(ctx, tx, p.UserID, id)
		return err
	})
	return e, err
}

// Mine lists the caller's events: upcoming first (soonest first), then past ones.
func (s *Service) Mine(ctx context.Context, p identity.Principal) ([]Event, error) {
	out := []Event{}
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		rows, err := tx.Query(ctx, `SELECT `+eventColumns+eventFrom+`
			WHERE e.organiser_id = $1 GROUP BY e.id, c.slug
			ORDER BY (e.starts_at < now() - interval '1 day'), CASE WHEN e.starts_at >= now() - interval '1 day' THEN e.starts_at END,
				e.starts_at DESC`, p.UserID)
		if err != nil {
			return err
		}
		defer rows.Close()
		for rows.Next() {
			e, err := scanEvent(rows)
			if err != nil {
				return err
			}
			out = append(out, e)
		}
		return rows.Err()
	})
	return out, err
}

// Update replaces an event's details.
func (s *Service) Update(ctx context.Context, p identity.Principal, id string, in EventInput) (Event, error) {
	if err := in.clean(); err != nil {
		return Event{}, err
	}
	var e Event
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		if _, err := get(ctx, tx, p.UserID, id); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `UPDATE event SET type = $2, title = $3, message = $4, parts = $5, starts_at = $6,
				visibility = $7, city = $8, lat = $9, lng = $10, capacity = $11, updated_at = now()
			WHERE id = $1`, id, in.Type, in.Title, in.Message, in.Parts, in.Parts[0].StartsAt,
			in.Visibility, nullable(in.City), in.Lat, in.Lng, in.Capacity); err != nil {
			return cityError(err)
		}
		var err error
		e, err = get(ctx, tx, p.UserID, id)
		return err
	})
	return e, err
}

// Cancel marks the event cancelled; guests see it on their page and can no longer reply.
func (s *Service) Cancel(ctx context.Context, p identity.Principal, id, ip string) (Event, error) {
	var e Event
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		if _, err := get(ctx, tx, p.UserID, id); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `UPDATE event SET status = 'cancelled', updated_at = now() WHERE id = $1`, id); err != nil {
			return err
		}
		if err := audit.Append(ctx, tx, audit.Entry{ActorUserID: p.UserID, Action: "event.cancelled",
			SubjectType: "event", SubjectID: id, IP: ip}); err != nil {
			return err
		}
		var err error
		e, err = get(ctx, tx, p.UserID, id)
		return err
	})
	return e, err
}

// ---- guests -----------------------------------------------------------------

func (in *GuestInput) clean() (phone *string, err error) {
	in.Name, in.Category, in.Table = strings.TrimSpace(in.Name), strings.TrimSpace(in.Category), strings.TrimSpace(in.Table)
	if n := utf8.RuneCountInString(in.Name); n < 1 || n > 120 {
		return nil, invalid("name must be 1 to 120 characters")
	}
	if utf8.RuneCountInString(in.Category) > 40 || utf8.RuneCountInString(in.Table) > 40 {
		return nil, invalid("category and table must be at most 40 characters")
	}
	if in.Places == 0 {
		in.Places = 1
	}
	if in.Places < 1 || in.Places > 20 {
		return nil, invalid("places must be 1 to 20")
	}
	if strings.TrimSpace(in.Phone) == "" {
		return nil, nil
	}
	n, err := identity.NormalizePhone(in.Phone)
	if err != nil {
		return nil, invalid("enter a valid phone number, e.g. 6 90 00 00 01")
	}
	return &n, nil
}

const guestColumns = `id, name, phone, category, table_label, places, invite_code, rsvp_status, rsvp_places, rsvp_note, responded_at, checked_in_at`

func scanGuest(row pgx.Row) (Guest, error) {
	var g Guest
	err := row.Scan(&g.ID, &g.Name, &g.Phone, &g.Category, &g.Table, &g.Places, &g.InviteCode,
		&g.RSVPStatus, &g.RSVPPlaces, &g.RSVPNote, &g.RespondedAt, &g.CheckedInAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return g, ErrNotFound
	}
	return g, err
}

// Guests lists an event's guests by name.
func (s *Service) Guests(ctx context.Context, p identity.Principal, eventID string) ([]Guest, error) {
	out := []Guest{}
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		if _, err := get(ctx, tx, p.UserID, eventID); err != nil {
			return err
		}
		rows, err := tx.Query(ctx, `SELECT `+guestColumns+` FROM guest WHERE event_id = $1 ORDER BY lower(name), created_at`, eventID)
		if err != nil {
			return err
		}
		defer rows.Close()
		for rows.Next() {
			g, err := scanGuest(rows)
			if err != nil {
				return err
			}
			out = append(out, g)
		}
		return rows.Err()
	})
	return out, err
}

// inviteAlphabet has no 0, 1, l or o, so a code read aloud is not misread.
const inviteAlphabet = "abcdefghijkmnpqrstuvwxyz23456789"

// newInviteCode returns 12 random characters: 60 bits, far beyond guessing.
func newInviteCode() string {
	b := make([]byte, 12)
	_, _ = rand.Read(b)
	for i := range b {
		b[i] = inviteAlphabet[int(b[i])%len(inviteAlphabet)] // 256 is a multiple of 32: no bias
	}
	return string(b)
}

func isUniqueViolation(err error, constraint string) bool {
	var pe *pgconn.PgError
	return errors.As(err, &pe) && pe.Code == "23505" && pe.ConstraintName == constraint
}

// AddGuest invites someone and gives them a personal invitation code.
func (s *Service) AddGuest(ctx context.Context, p identity.Principal, eventID string, in GuestInput) (Guest, error) {
	phone, err := in.clean()
	if err != nil {
		return Guest{}, err
	}
	var g Guest
	err = db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		e, err := get(ctx, tx, p.UserID, eventID)
		if err != nil {
			return err
		}
		if e.Status == "cancelled" {
			return ErrClosed
		}
		g, err = scanGuest(tx.QueryRow(ctx, `INSERT INTO guest (event_id, name, phone, category, table_label, places, invite_code)
			VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING `+guestColumns,
			eventID, in.Name, phone, in.Category, in.Table, in.Places, newInviteCode()))
		return err
	})
	if isUniqueViolation(err, "guest_event_phone_idx") {
		return Guest{}, ErrConflict
	}
	return g, err
}

// UpdateGuest changes a guest's details. Fewer places than already confirmed
// lowers the confirmation to match.
func (s *Service) UpdateGuest(ctx context.Context, p identity.Principal, eventID, guestID string, in GuestInput) (Guest, error) {
	phone, err := in.clean()
	if err != nil {
		return Guest{}, err
	}
	if !uuidRe.MatchString(guestID) {
		return Guest{}, ErrNotFound
	}
	var g Guest
	err = db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		if _, err := get(ctx, tx, p.UserID, eventID); err != nil {
			return err
		}
		g, err = scanGuest(tx.QueryRow(ctx, `UPDATE guest SET name = $3, phone = $4, category = $5, table_label = $6,
				places = $7, rsvp_places = least(rsvp_places, $7), updated_at = now()
			WHERE id = $2 AND event_id = $1 RETURNING `+guestColumns,
			eventID, guestID, in.Name, phone, in.Category, in.Table, in.Places))
		return err
	})
	if isUniqueViolation(err, "guest_event_phone_idx") {
		return Guest{}, ErrConflict
	}
	return g, err
}

// RemoveGuest deletes a guest; their invitation link stops working.
func (s *Service) RemoveGuest(ctx context.Context, p identity.Principal, eventID, guestID string) error {
	if !uuidRe.MatchString(guestID) {
		return ErrNotFound
	}
	return db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		if _, err := get(ctx, tx, p.UserID, eventID); err != nil {
			return err
		}
		tag, err := tx.Exec(ctx, `DELETE FROM guest WHERE id = $2 AND event_id = $1`, eventID, guestID)
		if err == nil && tag.RowsAffected() == 0 {
			return ErrNotFound
		}
		return err
	})
}

// ---- guest side (no account) ------------------------------------------------

var codeRe = regexp.MustCompile(`^[a-z2-9]{12}$`)

func invitation(ctx context.Context, tx pgx.Tx, code string, forUpdate bool) (Invitation, error) {
	var inv Invitation
	if !codeRe.MatchString(code) {
		return inv, ErrNotFound
	}
	q := `SELECT e.type, e.title, e.message, e.parts, e.status, u.name,
			g.name, g.places, g.table_label, g.rsvp_status, g.rsvp_places, g.rsvp_note
		FROM guest g JOIN event e ON e.id = g.event_id JOIN app_user u ON u.id = e.organiser_id
		WHERE g.invite_code = $1`
	if forUpdate {
		q += ` FOR UPDATE OF g`
	}
	ev, gu := &inv.Event, &inv.Guest
	err := tx.QueryRow(ctx, q, code).Scan(&ev.Type, &ev.Title, &ev.Message, &ev.Parts, &ev.Status, &ev.Host,
		&gu.Name, &gu.Places, &gu.Table, &gu.RSVPStatus, &gu.RSVPPlaces, &gu.RSVPNote)
	if errors.Is(err, pgx.ErrNoRows) {
		return inv, ErrNotFound
	}
	return inv, err
}

// Invitation returns the personal invitation behind a code.
func (s *Service) Invitation(ctx context.Context, code string) (Invitation, error) {
	var inv Invitation
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		var err error
		inv, err = invitation(ctx, tx, code, false)
		return err
	})
	return inv, err
}

// Respond records a guest's reply. A guest may change their mind until the
// event is cancelled.
func (s *Service) Respond(ctx context.Context, code string, in RSVPInput) (Invitation, error) {
	in.Note = strings.TrimSpace(in.Note)
	if utf8.RuneCountInString(in.Note) > 300 {
		return Invitation{}, invalid("the note must be at most 300 characters")
	}
	var inv Invitation
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		var err error
		if inv, err = invitation(ctx, tx, code, true); err != nil {
			return err
		}
		if inv.Event.Status == "cancelled" {
			return ErrClosed
		}
		switch in.Status {
		case "attending":
			if in.Places < 1 || in.Places > inv.Guest.Places {
				return invalid("places must be 1 to %d", inv.Guest.Places)
			}
		case "declined":
			in.Places = 0
		default:
			return invalid("status must be attending or declined")
		}
		if _, err := tx.Exec(ctx, `UPDATE guest SET rsvp_status = $2, rsvp_places = $3, rsvp_note = $4,
				responded_at = now(), updated_at = now() WHERE invite_code = $1`,
			code, in.Status, in.Places, in.Note); err != nil {
			return err
		}
		inv.Guest.RSVPStatus, inv.Guest.RSVPPlaces, inv.Guest.RSVPNote = in.Status, in.Places, in.Note
		return nil
	})
	return inv, err
}
