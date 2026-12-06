package payments

import (
	"errors"
	"io"
	"log/slog"
	"net/http"

	"github.com/go-chi/chi/v5"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/identity"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/httpx"
)

// Routes mounts the payer endpoints (behind auth) and the public webhook.
func (s *Service) Routes(r chi.Router, auth func(http.Handler) http.Handler) {
	r.Post("/v1/webhooks/payments/{provider}", httpx.Handle(s.handleWebhook))
	r.Group(func(r chi.Router) {
		r.Use(auth)
		r.Post("/v1/payments", httpx.Handle(s.handleCreate))
		r.Get("/v1/payments/{id}", httpx.Handle(s.handleGet))
		r.Post("/v1/payments/{id}/refresh", httpx.Handle(s.handleRefresh))
	})
}

func (s *Service) handleCreate(w http.ResponseWriter, r *http.Request) error {
	var in CreateInput
	if err := httpx.Decode(r, &in); err != nil {
		return err
	}
	pay, err := s.Create(r.Context(), identity.MustPrincipal(r), in, r.Header.Get("Idempotency-Key"), httpx.ClientIP(r.Context()))
	if err != nil {
		return payError(err)
	}
	return httpx.JSON(w, http.StatusCreated, pay)
}

func (s *Service) handleGet(w http.ResponseWriter, r *http.Request) error {
	pay, err := s.Get(r.Context(), identity.MustPrincipal(r), chi.URLParam(r, "id"))
	if err != nil {
		return payError(err)
	}
	return httpx.JSON(w, http.StatusOK, pay)
}

func (s *Service) handleRefresh(w http.ResponseWriter, r *http.Request) error {
	pay, err := s.Refresh(r.Context(), identity.MustPrincipal(r), chi.URLParam(r, "id"))
	if err != nil {
		return payError(err)
	}
	return httpx.JSON(w, http.StatusOK, pay)
}

func (s *Service) handleWebhook(w http.ResponseWriter, r *http.Request) error {
	prov, ok := s.Providers[chi.URLParam(r, "provider")]
	if !ok {
		return httpx.ErrNotFound
	}
	body, err := io.ReadAll(http.MaxBytesReader(w, r.Body, 64<<10))
	if err != nil {
		return httpx.BadRequest("unreadable body")
	}
	ev, err := prov.ParseWebhook(r, body)
	if err != nil {
		s.count("security_events_total", "Security events by type.", "type", "webhook_bad_signature")
		slog.WarnContext(r.Context(), "webhook rejected", "provider", prov.Name(), "ip", httpx.ClientIP(r.Context()), "err", err)
		return httpx.E(http.StatusUnauthorized, "bad_signature", "Webhook signature invalid.")
	}
	dup, err := s.HandleWebhook(r.Context(), prov.Name(), ev)
	if errors.Is(err, ErrNotFound) {
		// Acknowledge so the provider stops retrying an event we cannot match; it is logged.
		slog.WarnContext(r.Context(), "webhook for unknown payment", "provider", prov.Name(), "ref", ev.ProviderRef)
		return httpx.JSON(w, http.StatusOK, map[string]any{"received": true})
	}
	if err != nil {
		return err // 500: the provider will retry, and the event id makes the retry safe
	}
	return httpx.JSON(w, http.StatusOK, map[string]any{"received": true, "duplicate": dup})
}

func payError(err error) error {
	switch {
	case errors.Is(err, ErrNotFound):
		return httpx.ErrNotFound
	case errors.Is(err, ErrIdempotencyReused):
		return httpx.E(http.StatusConflict, "idempotency_key_reused", err.Error())
	case errors.Is(err, ErrOfflineOnly):
		return httpx.E(http.StatusUnprocessableEntity, "offline_only", "This beneficiary takes payments at the counter only.")
	case errors.Is(err, ErrInvalid):
		return httpx.BadRequest(err.Error())
	}
	return err
}
