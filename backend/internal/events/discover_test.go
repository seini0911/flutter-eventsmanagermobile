package events_test

import (
	"context"
	"errors"
	"fmt"
	"testing"
	"time"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/events"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/testdb"
)

func concert(title, city string, at time.Time, capacity *int) events.EventInput {
	return events.EventInput{
		Type: "other", Title: title, Visibility: "public", City: city, Capacity: capacity,
		Parts: []events.Part{{Name: "Concert", Place: "Esplanade", StartsAt: at}},
	}
}

func ptr[T any](v T) *T { return &v }

func TestDiscoverFindsPublicEventsNearestFirst(t *testing.T) {
	ctx := context.Background()
	s := &events.Service{DB: testdb.Pool(t)}
	org := user(t, s, "Awa")
	at := time.Now().Add(10 * 24 * time.Hour).Truncate(time.Minute).UTC()
	tag := fmt.Sprintf("Zx%d", time.Now().UnixNano()) // isolates this test's events by search

	// A public event needs a known city.
	if _, err := s.Create(ctx, org, events.EventInput{Type: "other", Title: "x", Visibility: "public",
		Parts: []events.Part{{Name: "a", StartsAt: at}}}, ""); !invalid(err) {
		t.Fatalf("public without city: %v", err)
	}
	if _, err := s.Create(ctx, org, concert(tag, "atlantis", at, nil), ""); !invalid(err) {
		t.Fatalf("unknown city: %v", err)
	}

	// Yaoundé is sooner, Douala nearer to someone in Douala.
	yde, err := s.Create(ctx, org, concert(tag+" Yaoundé", "yaounde", at, nil), "")
	if err != nil {
		t.Fatal(err)
	}
	if yde.Visibility != "public" || yde.City == nil || yde.City.Name != "Yaoundé" {
		t.Fatalf("created %+v", yde)
	}
	dla, err := s.Create(ctx, org, concert(tag+" Douala", "douala", at.Add(48*time.Hour), nil), "")
	if err != nil {
		t.Fatal(err)
	}
	priv := wedding(at)
	priv.Title = tag + " privé"
	if _, err := s.Create(ctx, org, priv, ""); err != nil {
		t.Fatal(err)
	}

	// Without a position: by date, private events never listed.
	all, err := s.Discover(ctx, events.DiscoverQuery{Q: tag})
	if err != nil {
		t.Fatal(err)
	}
	if len(all) != 2 || all[0].ID != yde.ID || all[0].DistanceKm != nil {
		t.Fatalf("by date: %+v", all)
	}

	// From Akwa, Douala: the Douala event first, about 0 km; Yaoundé ~200 km.
	lat, lng := 4.05, 9.70
	near, err := s.Discover(ctx, events.DiscoverQuery{Q: tag, Lat: &lat, Lng: &lng})
	if err != nil {
		t.Fatal(err)
	}
	if len(near) != 2 || near[0].ID != dla.ID || *near[0].DistanceKm > 10 || *near[1].DistanceKm < 150 || *near[1].DistanceKm > 250 {
		t.Fatalf("near Douala: %+v", near)
	}
	// A city works as a position too, and the search matches it.
	byCity, err := s.Discover(ctx, events.DiscoverQuery{Q: tag, City: "yaounde"})
	if err != nil || len(byCity) != 2 || byCity[0].ID != yde.ID {
		t.Fatalf("from Yaoundé: %+v %v", byCity, err)
	}
	if _, err := s.Discover(ctx, events.DiscoverQuery{City: "atlantis"}); !invalid(err) {
		t.Fatalf("unknown origin city: %v", err)
	}
	// Literal search: "%" matches nothing rather than everything.
	if pct, _ := s.Discover(ctx, events.DiscoverQuery{Q: tag + "%"}); len(pct) != 0 {
		t.Fatalf("wildcard leaked: %d", len(pct))
	}

	// A cancelled event leaves the listing.
	if _, err := s.Cancel(ctx, org, dla.ID, ""); err != nil {
		t.Fatal(err)
	}
	if left, _ := s.Discover(ctx, events.DiscoverQuery{Q: tag}); len(left) != 1 {
		t.Fatalf("cancelled still listed: %+v", left)
	}

	cities, err := s.Cities(ctx)
	if err != nil || len(cities) < 20 {
		t.Fatalf("cities: %d %v", len(cities), err)
	}
}

func TestJoinPublicEventWithinCapacity(t *testing.T) {
	ctx := context.Background()
	s := &events.Service{DB: testdb.Pool(t)}
	org, ama, ben := user(t, s, "Organisatrice"), user(t, s, "Ama"), user(t, s, "Ben")
	at := time.Now().Add(5 * 24 * time.Hour).Truncate(time.Minute).UTC()

	e, err := s.Create(ctx, org, concert("Festival", "douala", at, ptr(3)), "")
	if err != nil {
		t.Fatal(err)
	}
	if _, err := s.Join(ctx, org, e.ID, events.JoinInput{Places: 1}, ""); !invalid(err) {
		t.Fatalf("organiser joined: %v", err)
	}
	if _, err := s.Join(ctx, ama, e.ID, events.JoinInput{Places: 11}, ""); !invalid(err) {
		t.Fatalf("11 places: %v", err)
	}
	a, err := s.Join(ctx, ama, e.ID, events.JoinInput{Places: 2, Note: " J'arrive "}, "")
	if err != nil || a.RSVPStatus != "attending" || a.RSVPPlaces != 2 || len(a.InviteCode) != 12 {
		t.Fatalf("join: %+v %v", a, err)
	}
	// Joining again changes the reply, it does not add a second guest.
	if again, err := s.Join(ctx, ama, e.ID, events.JoinInput{Places: 1}, ""); err != nil || again.InviteCode != a.InviteCode {
		t.Fatalf("rejoin: %+v %v", again, err)
	}
	if _, err := s.Join(ctx, ama, e.ID, events.JoinInput{Places: 2}, ""); err != nil {
		t.Fatal(err)
	}
	// 2 of 3 places taken: Ben cannot bring 2, but can come alone.
	if _, err := s.Join(ctx, ben, e.ID, events.JoinInput{Places: 2}, ""); !errors.Is(err, events.ErrFull) {
		t.Fatalf("over capacity: %v", err)
	}
	if _, err := s.Join(ctx, ben, e.ID, events.JoinInput{Places: 1}, ""); err != nil {
		t.Fatal(err)
	}
	pub, err := s.Public(ctx, e.ID)
	if err != nil || pub.Going != 3 || pub.SpotsLeft == nil || *pub.SpotsLeft != 0 || pub.Host != "Organisatrice" {
		t.Fatalf("public view: %+v %v", pub, err)
	}
	// The organiser sees them as guests.
	guests, _ := s.Guests(ctx, org, e.ID)
	if len(guests) != 2 {
		t.Fatalf("guests: %+v", guests)
	}

	// Leaving frees the place.
	if l, err := s.Leave(ctx, ben, e.ID); err != nil || l.RSVPStatus != "declined" {
		t.Fatalf("leave: %+v %v", l, err)
	}
	if pub, _ := s.Public(ctx, e.ID); pub.Going != 2 {
		t.Fatalf("after leave going %d", pub.Going)
	}

	// Private events cannot be read or joined by id.
	priv, _ := s.Create(ctx, org, wedding(at), "")
	if _, err := s.Public(ctx, priv.ID); !errors.Is(err, events.ErrNotFound) {
		t.Fatalf("private read: %v", err)
	}
	if _, err := s.Join(ctx, ama, priv.ID, events.JoinInput{Places: 1}, ""); !errors.Is(err, events.ErrNotFound) {
		t.Fatalf("private join: %v", err)
	}

	// Cancelled: no more joining.
	if _, err := s.Cancel(ctx, org, e.ID, ""); err != nil {
		t.Fatal(err)
	}
	if _, err := s.Join(ctx, ben, e.ID, events.JoinInput{Places: 1}, ""); !errors.Is(err, events.ErrClosed) {
		t.Fatalf("join cancelled: %v", err)
	}
}

func TestParticipationsIncludeInvitationsToMyPhone(t *testing.T) {
	ctx := context.Background()
	s := &events.Service{DB: testdb.Pool(t)}
	org, me := user(t, s, "Brenda"), user(t, s, "Tante Marie")
	at := time.Now().Add(20 * 24 * time.Hour).Truncate(time.Minute).UTC()

	// Invited privately with my number (the organiser does not know my account)…
	priv, _ := s.Create(ctx, org, wedding(at), "")
	g, err := s.AddGuest(ctx, org, priv.ID, events.GuestInput{Name: "Tata", Phone: me.Phone, Places: 2})
	if err != nil {
		t.Fatal(err)
	}
	// …and joined a public event myself.
	pub, _ := s.Create(ctx, org, concert("Gala", "kribi", at.Add(-24*time.Hour), nil), "")
	if _, err := s.Join(ctx, me, pub.ID, events.JoinInput{Places: 1}, ""); err != nil {
		t.Fatal(err)
	}

	list, err := s.Participations(ctx, me)
	if err != nil || len(list) != 2 {
		t.Fatalf("participations: %+v %v", list, err)
	}
	if list[0].Event.ID != pub.ID || list[0].Event.City == nil || list[0].Event.City.Name != "Kribi" || list[0].RSVPStatus != "attending" {
		t.Fatalf("first (sooner) is the gala: %+v", list[0])
	}
	if list[1].InviteCode != g.InviteCode || list[1].Event.Visibility != "private" || list[1].Places != 2 || list[1].Event.Host != "Brenda" {
		t.Fatalf("second is the private invitation: %+v", list[1])
	}
	// The organiser's own events are not their participations.
	if mine, _ := s.Participations(ctx, org); len(mine) != 0 {
		t.Fatalf("organiser participations: %+v", mine)
	}
}
