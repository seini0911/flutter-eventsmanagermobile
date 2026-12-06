package identity

import (
	"context"
	"errors"
	"net/http"
	"strings"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/httpx"
)

// Principal is the authenticated caller of a request.
type Principal struct {
	UserID          string
	SessionID       string
	Phone           string
	IsPlatformAdmin bool
}

type ctxKey struct{}

func WithPrincipal(ctx context.Context, p Principal) context.Context {
	return context.WithValue(ctx, ctxKey{}, p)
}

// FromContext returns the caller, if the request was authenticated.
func FromContext(ctx context.Context) (Principal, bool) {
	p, ok := ctx.Value(ctxKey{}).(Principal)
	return p, ok
}

// RequireAuth rejects requests without a valid bearer token.
func (s *Service) RequireAuth(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		h := r.Header.Get("Authorization")
		tok, ok := strings.CutPrefix(h, "Bearer ")
		if !ok || tok == "" {
			httpx.WriteError(w, r, httpx.ErrUnauthorized)
			return
		}
		p, err := s.Authenticate(r.Context(), tok)
		if err != nil {
			if errors.Is(err, ErrBadToken) || errors.Is(err, ErrSessionInvalid) {
				httpx.WriteError(w, r, httpx.ErrUnauthorized)
			} else {
				httpx.WriteError(w, r, err)
			}
			return
		}
		next.ServeHTTP(w, r.WithContext(WithPrincipal(r.Context(), p)))
	})
}

// MustPrincipal returns the caller; use only behind RequireAuth.
func MustPrincipal(r *http.Request) Principal {
	p, ok := FromContext(r.Context())
	if !ok {
		panic("identity: MustPrincipal outside RequireAuth")
	}
	return p
}
