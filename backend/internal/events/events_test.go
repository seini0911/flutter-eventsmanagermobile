package events_test

import (
	"context"
	"errors"
	"regexp"
	"testing"
	"time"

	"github.com/jackc/pgx/v5"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/events"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/identity"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/db"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/testdb"
)

func TestMain(m *testing.M) { testdb.Main(m) }

func user(t *testing.T, s *events.Service, name string) identity.Principal {
	t.Helper()
	phone := testdb.Phone()
	var id string
	err := db.InPlatform(context.Background(), s.DB, func(tx pgx.Tx) error {
		return tx.QueryRow(context.Background(), `INSERT INTO app_user (phone, name) VALUES ($1, $2) RETURNING id`, phone, name).Scan(&id)
	})
	if err != nil {
		t.Fatal(err)
	}
	return identity.Principal{UserID: id, Phone: phone}
}

func wedding(at time.Time) events.EventInput {
	return events.EventInput{
		Type: "wedding", Title: "  Brenda & Junior ", Message: "Nous serions heureux de vous compter parmi nous.",
		Parts: []events.Part{
			{Name: "Réception", Place: "Hôtel Akwa Palace, Douala", StartsAt: at.Add(6 * time.Hour)},
			{Name: "Mariage civil", Place: "Mairie de Douala Ier", StartsAt: at},
		},
	}
}

func invalid(err error) bool {
	var ie *events.InvalidError
	return errors.As(err, &ie)
}

func TestEventLifecycleIsPrivateToItsOrganiser(t *testing.T) {
	ctx := context.Background()
	s := &events.Service{DB: testdb.Pool(t)}
	org, other := user(t, s, "Brenda"), user(t, s, "Paul")
	at := time.Now().Add(30 * 24 * time.Hour).Truncate(time.Minute).UTC()

	e, err := s.Create(ctx, org, wedding(at), "")
	if err != nil {
		t.Fatal(err)
	}
	if e.Title != "Brenda & Junior" || e.Status != "active" || len(e.Parts) != 2 {
		t.Fatalf("created %+v", e)
	}
	// The programme is sorted, and the event starts with its first part.
	if e.Parts[0].Name != "Mariage civil" || e.StartsAt == nil || !e.StartsAt.Equal(at) {
		t.Fatalf("programme not ordered: %+v starts %v", e.Parts, e.StartsAt)
	}

	// Another user sees nothing, and cannot change it.
	if _, err := s.Get(ctx, other, e.ID); !errors.Is(err, events.ErrNotFound) {
		t.Fatalf("other user read the event: %v", err)
	}
	if _, err := s.Update(ctx, other, e.ID, wedding(at)); !errors.Is(err, events.ErrNotFound) {
		t.Fatalf("other user updated the event: %v", err)
	}
	if _, err := s.AddGuest(ctx, other, e.ID, events.GuestInput{Name: "Intrus"}); !errors.Is(err, events.ErrNotFound) {
		t.Fatalf("other user added a guest: %v", err)
	}
	if mine, _ := s.Mine(ctx, other); len(mine) != 0 {
		t.Fatalf("other user lists %d events", len(mine))
	}
	if _, err := s.Get(ctx, org, "not-a-uuid"); !errors.Is(err, events.ErrNotFound) {
		t.Fatalf("bad id: %v", err)
	}

	// Upcoming events come first, soonest first; past ones after.
	soon := wedding(time.Now().Add(48 * time.Hour))
	soon.Title = "Dot"
	past := wedding(time.Now().Add(-60 * 24 * time.Hour))
	past.Title = "Anniversaire passé"
	for _, in := range []events.EventInput{past, soon} {
		if _, err := s.Create(ctx, org, in, ""); err != nil {
			t.Fatal(err)
		}
	}
	mine, err := s.Mine(ctx, org)
	if err != nil || len(mine) != 3 {
		t.Fatalf("mine: %v %d", err, len(mine))
	}
	if mine[0].Title != "Dot" || mine[1].Title != "Brenda & Junior" || mine[2].Title != "Anniversaire passé" {
		t.Fatalf("order: %s, %s, %s", mine[0].Title, mine[1].Title, mine[2].Title)
	}

	// Validation.
	bad := []func(*events.EventInput){
		func(in *events.EventInput) { in.Type = "rave" },
		func(in *events.EventInput) { in.Title = "   " },
		func(in *events.EventInput) { in.Parts = nil },
		func(in *events.EventInput) { in.Parts[0].Name = "" },
		func(in *events.EventInput) { in.Parts[0].StartsAt = time.Time{} },
		func(in *events.EventInput) { end := in.Parts[0].StartsAt; in.Parts[0].EndsAt = &end },
	}
	for i, mut := range bad {
		in := wedding(at)
		mut(&in)
		if _, err := s.Create(ctx, org, in, ""); !invalid(err) {
			t.Errorf("case %d accepted: %v", i, err)
		}
	}

	// Update replaces the details.
	upd := wedding(at)
	upd.Type, upd.Title = "dot", "Dot de Brenda"
	if e, err = s.Update(ctx, org, e.ID, upd); err != nil || e.Title != "Dot de Brenda" || e.Type != "dot" {
		t.Fatalf("update: %v %+v", err, e)
	}
}

var inviteCode = regexp.MustCompile(`^[a-z2-9]{12}$`)

func TestGuestsInvitationsAndReplies(t *testing.T) {
	ctx := context.Background()
	s := &events.Service{DB: testdb.Pool(t)}
	org := user(t, s, "Brenda Ngo")
	e, err := s.Create(ctx, org, wedding(time.Now().Add(72*time.Hour)), "")
	if err != nil {
		t.Fatal(err)
	}

	aunt, err := s.AddGuest(ctx, org, e.ID, events.GuestInput{Name: "Tante Marie", Phone: "690 00 00 01", Places: 3, Category: "Famille", Table: "1"})
	if err != nil {
		t.Fatal(err)
	}
	if aunt.Phone == nil || *aunt.Phone != "+237690000001" || aunt.RSVPStatus != "pending" || !inviteCode.MatchString(aunt.InviteCode) {
		t.Fatalf("guest %+v", aunt)
	}
	friend, err := s.AddGuest(ctx, org, e.ID, events.GuestInput{Name: "Paul"}) // no phone, 1 place by default
	if err != nil || friend.Places != 1 || friend.Phone != nil {
		t.Fatalf("friend %v %+v", err, friend)
	}
	if friend.InviteCode == aunt.InviteCode {
		t.Fatal("invitation codes repeat")
	}
	// The same phone twice in one event is refused; bad input too.
	if _, err := s.AddGuest(ctx, org, e.ID, events.GuestInput{Name: "Marie", Phone: "+237 6 90 00 00 01"}); !errors.Is(err, events.ErrConflict) {
		t.Fatalf("duplicate phone: %v", err)
	}
	for _, in := range []events.GuestInput{{Name: ""}, {Name: "X", Places: 21}, {Name: "X", Phone: "12"}} {
		if _, err := s.AddGuest(ctx, org, e.ID, in); !invalid(err) {
			t.Errorf("accepted %+v: %v", in, err)
		}
	}

	// The guest's page shows the event and only their own invitation.
	inv, err := s.Invitation(ctx, aunt.InviteCode)
	if err != nil {
		t.Fatal(err)
	}
	if inv.Event.Title != "Brenda & Junior" || inv.Event.Host != "Brenda Ngo" || inv.Guest.Name != "Tante Marie" || inv.Guest.Places != 3 {
		t.Fatalf("invitation %+v", inv)
	}
	if _, err := s.Invitation(ctx, "aaaaaaaaaaaa"); !errors.Is(err, events.ErrNotFound) {
		t.Fatalf("unknown code: %v", err)
	}
	if _, err := s.Invitation(ctx, "'; drop table"); !errors.Is(err, events.ErrNotFound) {
		t.Fatalf("malformed code: %v", err)
	}

	// Replies: places are bounded by the invitation; a guest may change their mind.
	if _, err := s.Respond(ctx, aunt.InviteCode, events.RSVPInput{Status: "attending", Places: 4}); !invalid(err) {
		t.Fatalf("too many places: %v", err)
	}
	if _, err := s.Respond(ctx, aunt.InviteCode, events.RSVPInput{Status: "maybe"}); !invalid(err) {
		t.Fatalf("unknown status: %v", err)
	}
	if inv, err = s.Respond(ctx, aunt.InviteCode, events.RSVPInput{Status: "attending", Places: 2, Note: " Sans porc "}); err != nil || inv.Guest.RSVPPlaces != 2 || inv.Guest.RSVPNote != "Sans porc" {
		t.Fatalf("respond: %v %+v", err, inv.Guest)
	}
	if _, err = s.Respond(ctx, friend.InviteCode, events.RSVPInput{Status: "declined", Places: 5}); err != nil {
		t.Fatal(err)
	}

	// The dashboard counts follow.
	got, _ := s.Get(ctx, org, e.ID)
	want := events.Stats{Guests: 2, Places: 4, Attending: 1, AttendingPlaces: 2, Declined: 1, Pending: 0}
	if got.Stats != want {
		t.Fatalf("stats %+v, want %+v", got.Stats, want)
	}

	// Lowering a guest's places lowers an existing confirmation to match.
	aunt, err = s.UpdateGuest(ctx, org, e.ID, aunt.ID, events.GuestInput{Name: "Tante Marie", Phone: "690000001", Places: 1})
	if err != nil || aunt.RSVPPlaces != 1 {
		t.Fatalf("update guest: %v %+v", err, aunt)
	}

	// Removing a guest kills their link.
	if err := s.RemoveGuest(ctx, org, e.ID, friend.ID); err != nil {
		t.Fatal(err)
	}
	if _, err := s.Invitation(ctx, friend.InviteCode); !errors.Is(err, events.ErrNotFound) {
		t.Fatalf("removed guest still invited: %v", err)
	}
	if err := s.RemoveGuest(ctx, org, e.ID, friend.ID); !errors.Is(err, events.ErrNotFound) {
		t.Fatalf("second removal: %v", err)
	}

	// Once cancelled, guests see it and can no longer reply; no new guests.
	if e, err = s.Cancel(ctx, org, e.ID, ""); err != nil || e.Status != "cancelled" {
		t.Fatalf("cancel: %v %+v", err, e)
	}
	if inv, _ = s.Invitation(ctx, aunt.InviteCode); inv.Event.Status != "cancelled" {
		t.Fatalf("guest page status %q", inv.Event.Status)
	}
	if _, err := s.Respond(ctx, aunt.InviteCode, events.RSVPInput{Status: "declined"}); !errors.Is(err, events.ErrClosed) {
		t.Fatalf("reply after cancel: %v", err)
	}
	if _, err := s.AddGuest(ctx, org, e.ID, events.GuestInput{Name: "Late"}); !errors.Is(err, events.ErrClosed) {
		t.Fatalf("guest after cancel: %v", err)
	}
	guests, err := s.Guests(ctx, org, e.ID)
	if err != nil || len(guests) != 1 || guests[0].Name != "Tante Marie" {
		t.Fatalf("guests %v %+v", err, guests)
	}
}
