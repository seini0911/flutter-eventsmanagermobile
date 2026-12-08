package identity_test

import (
	"context"
	"errors"
	"slices"
	"strings"
	"testing"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/identity"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/notifications"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/testdb"
)

func ptr[T any](v T) *T { return &v }

func signIn(t *testing.T, s *identity.Service, snd *captureSender) identity.User {
	t.Helper()
	ctx := context.Background()
	phone, ip := testdb.Phone(), testdb.IP()
	if _, err := s.RequestCode(ctx, phone, "fr", "", ip); err != nil {
		t.Fatal(err)
	}
	u, _, err := s.SignIn(ctx, phone, snd.code(t, phone), "test", ip)
	if err != nil {
		t.Fatal(err)
	}
	return u
}

// The onboarding screen (1.4) and the language setting send only what changed.
func TestProfileUpdateIsPartialAndMarksOnboarding(t *testing.T) {
	ctx := context.Background()
	s, snd := newService(t)
	u := signIn(t, s, snd)
	if u.OnboardedAt != nil || u.City != "" || u.Intents == nil || len(u.Intents) != 0 {
		t.Fatalf("new user: %+v (intents must be an empty list, not null)", u)
	}

	got, err := s.UpdateProfile(ctx, u.ID, identity.ProfileUpdate{Language: ptr("en")})
	if err != nil {
		t.Fatal(err)
	}
	if got.Language != "en" || got.Name != "" || got.OnboardedAt == nil {
		t.Fatalf("language only: %+v", got)
	}
	first := *got.OnboardedAt

	got, err = s.UpdateProfile(ctx, u.ID, identity.ProfileUpdate{
		Name: ptr("  Brenda Ateba "), City: ptr("Douala"),
		Intents: &[]string{"rent_hall", "organise", "organise"},
	})
	if err != nil {
		t.Fatal(err)
	}
	if got.Name != "Brenda Ateba" || got.City != "Douala" || got.Language != "en" {
		t.Fatalf("partial update lost or kept the wrong fields: %+v", got)
	}
	if !slices.Equal(got.Intents, []string{"organise", "rent_hall"}) {
		t.Fatalf("intents must be deduplicated, in catalogue order: %v", got.Intents)
	}
	if !got.OnboardedAt.Equal(first) {
		t.Fatal("onboarded_at must keep the first completion time")
	}
	if me, err := s.Me(ctx, u.ID); err != nil || me.City != "Douala" || len(me.Intents) != 2 {
		t.Fatalf("me: %+v %v", me, err)
	}
}

func TestProfileUpdateRejectsBadValues(t *testing.T) {
	ctx := context.Background()
	s, snd := newService(t)
	u := signIn(t, s, snd)
	for name, p := range map[string]identity.ProfileUpdate{
		"language": {Language: ptr("de")},
		"intent":   {Intents: &[]string{"organise", "hack"}},
		"name":     {Name: ptr(strings.Repeat("a", 121))},
		"city":     {City: ptr(strings.Repeat("b", 81))},
		"nothing":  {},
	} {
		t.Run(name, func(t *testing.T) {
			if _, err := s.UpdateProfile(ctx, u.ID, p); !errors.Is(err, identity.ErrInvalidProfile) {
				t.Fatalf("want ErrInvalidProfile, got %v", err)
			}
		})
	}
}

// Screen 1.2 lets the user receive the code by SMS or WhatsApp.
func TestCodeChannel(t *testing.T) {
	ctx := context.Background()
	s, snd := newService(t)
	phone, ip := testdb.Phone(), testdb.IP()
	if _, err := s.RequestCode(ctx, phone, "en", "whatsapp", ip); err != nil {
		t.Fatal(err)
	}
	if got := snd.channel(phone); got != notifications.WhatsApp {
		t.Fatalf("channel %q, want whatsapp", got)
	}
	if _, err := s.RequestCode(ctx, testdb.Phone(), "fr", "pigeon", ip); !errors.Is(err, identity.ErrInvalidChannel) {
		t.Fatalf("want ErrInvalidChannel, got %v", err)
	}
}
