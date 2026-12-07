package app

import (
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/go-chi/chi/v5"
)

// The access log and the metrics label requests by route pattern: middleware
// outside the router must see the pattern chi matched.
func TestRoutePatternVisibleOutsideRouter(t *testing.T) {
	r := chi.NewRouter()
	ok := func(w http.ResponseWriter, _ *http.Request) { w.WriteHeader(http.StatusNoContent) }
	r.Get("/readyz", ok)
	r.Get("/v1/payments/{id}", ok)
	r.Route("/v1/tenants/{tid}", func(r chi.Router) { r.Get("/members", ok) })

	var got string
	h := withRoutePattern(r, func(next http.Handler, routeOf func(*http.Request) string) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, req *http.Request) {
			next.ServeHTTP(w, req)
			got = routeOf(req)
		})
	})
	for path, want := range map[string]string{
		"/readyz":                "/readyz",
		"/v1/payments/abc":       "/v1/payments/{id}",
		"/v1/tenants/t1/members": "/v1/tenants/{tid}/members",
		"/nothing/here":          "unmatched",
	} {
		h.ServeHTTP(httptest.NewRecorder(), httptest.NewRequest(http.MethodGet, path, nil))
		if got != want {
			t.Errorf("%s: route %q, want %q", path, got, want)
		}
	}
}
