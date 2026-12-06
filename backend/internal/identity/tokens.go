package identity

import (
	"crypto/hmac"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"errors"
	"strconv"
	"strings"
	"time"
)

// Access tokens are short-lived and self-contained:
//
//	v1.<base64url(sessionID "|" userID "|" expiryUnix)>.<base64url(HMAC-SHA256)>
//
// The API still checks that the session is not revoked on each request, so a
// sign-out takes effect immediately. Refresh tokens are random, stored only as
// a SHA-256 hash, and replaced on every use (rotation).

var ErrBadToken = errors.New("invalid or expired token")

var b64 = base64.RawURLEncoding

type Claims struct {
	SessionID string
	UserID    string
	Expiry    time.Time
}

func SignAccessToken(secret []byte, c Claims) string {
	body := b64.EncodeToString([]byte(c.SessionID + "|" + c.UserID + "|" + strconv.FormatInt(c.Expiry.Unix(), 10)))
	return "v1." + body + "." + b64.EncodeToString(mac(secret, "v1."+body))
}

func ParseAccessToken(secret []byte, tok string, now time.Time) (Claims, error) {
	parts := strings.Split(tok, ".")
	if len(parts) != 3 || parts[0] != "v1" {
		return Claims{}, ErrBadToken
	}
	sig, err := b64.DecodeString(parts[2])
	if err != nil || !hmac.Equal(sig, mac(secret, "v1."+parts[1])) {
		return Claims{}, ErrBadToken
	}
	raw, err := b64.DecodeString(parts[1])
	if err != nil {
		return Claims{}, ErrBadToken
	}
	f := strings.Split(string(raw), "|")
	if len(f) != 3 {
		return Claims{}, ErrBadToken
	}
	exp, err := strconv.ParseInt(f[2], 10, 64)
	if err != nil || !now.Before(time.Unix(exp, 0)) {
		return Claims{}, ErrBadToken
	}
	return Claims{SessionID: f[0], UserID: f[1], Expiry: time.Unix(exp, 0)}, nil
}

// NewRefreshToken returns a random token and the hash to store.
func NewRefreshToken() (token string, hash []byte) {
	b := make([]byte, 32)
	_, _ = rand.Read(b) // crypto/rand never fails on supported platforms
	token = "r1." + b64.EncodeToString(b)
	return token, HashRefreshToken(token)
}

func HashRefreshToken(token string) []byte {
	h := sha256.Sum256([]byte(token))
	return h[:]
}

func mac(secret []byte, msg string) []byte {
	m := hmac.New(sha256.New, secret)
	m.Write([]byte(msg))
	return m.Sum(nil)
}
