package identity_test

import (
	"context"
	"errors"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/identity"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/notifications"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/testdb"
)

func TestMain(m *testing.M) { testdb.Main(m) }

// captureSender keeps sent messages so tests can read the OTP.
type captureSender struct {
	mu       sync.Mutex
	last     map[string]string
	channels map[string]notifications.Channel
}

func (c *captureSender) Send(_ context.Context, m notifications.Message) error {
	c.mu.Lock()
	defer c.mu.Unlock()
	if c.last == nil {
		c.last = map[string]string{}
		c.channels = map[string]notifications.Channel{}
	}
	c.last[m.To] = m.Body
	c.channels[m.To] = m.Channel
	return nil
}

func (c *captureSender) channel(phone string) notifications.Channel {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.channels[phone]
}

func (c *captureSender) code(t *testing.T, phone string) string {
	c.mu.Lock()
	defer c.mu.Unlock()
	body := c.last[phone]
	i := strings.Index(body, "code est ")
	if i < 0 {
		if j := strings.Index(body, "code is "); j >= 0 {
			return body[j+8 : j+14]
		}
		t.Fatalf("no OTP sent to %s: %q", phone, body)
	}
	return body[i+9 : i+15]
}

func newService(t *testing.T) (*identity.Service, *captureSender) {
	snd := &captureSender{}
	return &identity.Service{
		DB:          testdb.Pool(t),
		OTP:         identity.OTPStore{Redis: testdb.Redis(t), Secret: []byte("otp-secret-otp-secret-otp-secret!"), TTL: 5 * time.Minute},
		Sender:      snd,
		TokenSecret: []byte("token-secret-token-secret-token-s"),
		AccessTTL:   15 * time.Minute,
		RefreshTTL:  24 * time.Hour,
	}, snd
}

func TestSignInRefreshAndSignOut(t *testing.T) {
	ctx := context.Background()
	s, snd := newService(t)
	phone, ip := testdb.Phone(), testdb.IP()

	if _, err := s.RequestCode(ctx, phone, "fr", "", ip); err != nil {
		t.Fatal(err)
	}
	u, tok, err := s.SignIn(ctx, phone, snd.code(t, phone), "Pixel 7", ip)
	if err != nil {
		t.Fatal(err)
	}
	if u.Phone != phone || tok.AccessToken == "" || tok.RefreshToken == "" {
		t.Fatalf("unexpected sign-in result: %+v %+v", u, tok)
	}

	p, err := s.Authenticate(ctx, tok.AccessToken)
	if err != nil || p.UserID != u.ID {
		t.Fatalf("authenticate: %+v %v", p, err)
	}

	// Rotation: the new refresh token works, the old one no longer does.
	tok2, err := s.Refresh(ctx, tok.RefreshToken)
	if err != nil || tok2.RefreshToken == tok.RefreshToken {
		t.Fatalf("refresh: %v", err)
	}

	if err := s.SignOut(ctx, p, ip); err != nil {
		t.Fatal(err)
	}
	if _, err := s.Authenticate(ctx, tok2.AccessToken); !errors.Is(err, identity.ErrSessionInvalid) {
		t.Fatalf("access token still valid after sign-out: %v", err)
	}
	if _, err := s.Refresh(ctx, tok2.RefreshToken); !errors.Is(err, identity.ErrSessionInvalid) {
		t.Fatalf("refresh still valid after sign-out: %v", err)
	}
}

func TestCodeIsSingleUse(t *testing.T) {
	ctx := context.Background()
	s, snd := newService(t)
	phone, ip := testdb.Phone(), testdb.IP()
	if _, err := s.RequestCode(ctx, phone, "fr", "", ip); err != nil {
		t.Fatal(err)
	}
	code := snd.code(t, phone)
	if _, _, err := s.SignIn(ctx, phone, code, "d", ip); err != nil {
		t.Fatal(err)
	}
	if _, _, err := s.SignIn(ctx, phone, code, "d", ip); !errors.Is(err, identity.ErrCodeInvalid) {
		t.Fatalf("second use of the same code: %v, want ErrCodeInvalid", err)
	}
}

func TestStolenRefreshTokenRevokesSession(t *testing.T) {
	ctx := context.Background()
	s, snd := newService(t)
	phone, ip := testdb.Phone(), testdb.IP()
	_, _ = s.RequestCode(ctx, phone, "fr", "", ip)
	_, tok, err := s.SignIn(ctx, phone, snd.code(t, phone), "d", ip)
	if err != nil {
		t.Fatal(err)
	}
	stolen := tok.RefreshToken
	fresh, err := s.Refresh(ctx, stolen) // the legitimate app rotates
	if err != nil {
		t.Fatal(err)
	}
	if _, err := s.Refresh(ctx, stolen); !errors.Is(err, identity.ErrSessionInvalid) { // the thief replays
		t.Fatalf("replayed token: %v", err)
	}
	if _, err := s.Refresh(ctx, fresh.RefreshToken); !errors.Is(err, identity.ErrSessionInvalid) {
		t.Fatal("session should be revoked after a replay, but the fresh token still works")
	}
}

func TestOTPSendLimits(t *testing.T) {
	ctx := context.Background()
	s, _ := newService(t)
	phone, ip := testdb.Phone(), testdb.IP()
	if _, err := s.RequestCode(ctx, phone, "fr", "", ip); err != nil {
		t.Fatal(err)
	}
	// A second request within the 60 s cooldown is refused with a wait time.
	_, err := s.RequestCode(ctx, phone, "fr", "", ip)
	var rl *identity.RateLimitError
	if !errors.As(err, &rl) || rl.RetryAfter <= 0 || rl.RetryAfter > time.Minute {
		t.Fatalf("expected cooldown, got %v", err)
	}
}

func TestBruteForceIsLockedOut(t *testing.T) {
	ctx := context.Background()
	s, snd := newService(t)
	phone, ip := testdb.Phone(), testdb.IP()
	if _, err := s.RequestCode(ctx, phone, "fr", "", ip); err != nil {
		t.Fatal(err)
	}
	real := snd.code(t, phone)
	wrong := "000000"
	if real == wrong {
		wrong = "111111"
	}
	// 5 wrong guesses burn the code: even the right code fails afterwards.
	for range 5 {
		if _, _, err := s.SignIn(ctx, phone, wrong, "d", ip); !errors.Is(err, identity.ErrCodeInvalid) {
			t.Fatalf("wrong code: %v", err)
		}
	}
	if _, _, err := s.SignIn(ctx, phone, real, "d", ip); !errors.Is(err, identity.ErrCodeInvalid) {
		t.Fatalf("burnt code accepted: %v", err)
	}
	// Keep guessing (from many IPs, as a botnet would): the phone gets locked.
	var lastErr error
	for range 10 {
		_, _, lastErr = s.SignIn(ctx, phone, wrong, "d", testdb.IP())
	}
	if !errors.Is(lastErr, identity.ErrRateLimited) {
		t.Fatalf("phone not locked after repeated failures: %v", lastErr)
	}
}
