package identity

import (
	"strings"
	"testing"
	"time"
)

var secret = []byte("0123456789abcdef0123456789abcdef")

func TestAccessTokenRoundTrip(t *testing.T) {
	now := time.Unix(1_800_000_000, 0)
	c := Claims{SessionID: "s1", UserID: "u1", Expiry: now.Add(time.Minute)}
	tok := SignAccessToken(secret, c)
	got, err := ParseAccessToken(secret, tok, now)
	if err != nil || got.SessionID != "s1" || got.UserID != "u1" {
		t.Fatalf("round trip: %+v %v", got, err)
	}
	if _, err := ParseAccessToken(secret, tok, now.Add(2*time.Minute)); err == nil {
		t.Error("expired token accepted")
	}
	if _, err := ParseAccessToken([]byte("another-secret-another-secret-xx"), tok, now); err == nil {
		t.Error("token signed with another secret accepted")
	}
	// Changing the body (e.g. another user id) must break the signature.
	parts := strings.Split(tok, ".")
	forged := parts[0] + "." + b64.EncodeToString([]byte("s1|admin|9999999999")) + "." + parts[2]
	if _, err := ParseAccessToken(secret, forged, now); err == nil {
		t.Error("forged token accepted")
	}
	for _, junk := range []string{"", "v1", "v1.a.b", "v2." + parts[1] + "." + parts[2], "v1..."} {
		if _, err := ParseAccessToken(secret, junk, now); err == nil {
			t.Errorf("junk %q accepted", junk)
		}
	}
}

func TestRefreshTokensAreRandomAndHashed(t *testing.T) {
	a, ha := NewRefreshToken()
	b, hb := NewRefreshToken()
	if a == b || string(ha) == string(hb) {
		t.Fatal("refresh tokens repeat")
	}
	if string(HashRefreshToken(a)) != string(ha) {
		t.Fatal("hash mismatch")
	}
}
