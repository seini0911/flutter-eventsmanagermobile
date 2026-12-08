package events

import (
	"errors"
	"net/http"

	"github.com/go-chi/chi/v5"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/identity"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/httpx"
)

// Routes mounts the organiser endpoints (behind auth) and the guest's
// invitation endpoints (public: the code is the credential).
func (s *Service) Routes(r chi.Router, auth func(http.Handler) http.Handler) {
	r.Get("/v1/invitations/{code}", httpx.Handle(s.handleInvitation))
	r.Post("/v1/invitations/{code}/rsvp", httpx.Handle(s.handleRespond))
	r.Group(func(r chi.Router) {
		r.Use(auth)
		r.Get("/v1/events", httpx.Handle(s.handleMine))
		r.Post("/v1/events", httpx.Handle(s.handleCreate))
		r.Route("/v1/events/{id}", func(r chi.Router) {
			r.Get("/", httpx.Handle(s.handleGet))
			r.Put("/", httpx.Handle(s.handleUpdate))
			r.Post("/cancel", httpx.Handle(s.handleCancel))
			r.Get("/guests", httpx.Handle(s.handleGuests))
			r.Post("/guests", httpx.Handle(s.handleAddGuest))
			r.Put("/guests/{gid}", httpx.Handle(s.handleUpdateGuest))
			r.Delete("/guests/{gid}", httpx.Handle(s.handleRemoveGuest))
		})
	})
}

func httpErr(err error) error {
	var inv *InvalidError
	switch {
	case errors.Is(err, ErrNotFound):
		return httpx.ErrNotFound
	case errors.Is(err, ErrConflict):
		return httpx.E(http.StatusConflict, "guest_exists", "A guest with this phone number is already invited.")
	case errors.Is(err, ErrClosed):
		return httpx.E(http.StatusConflict, "event_cancelled", "This event is cancelled.")
	case errors.As(err, &inv):
		return httpx.BadRequest(inv.Msg)
	}
	return err
}

func ip(r *http.Request) string { return httpx.ClientIP(r.Context()) }

func (s *Service) handleMine(w http.ResponseWriter, r *http.Request) error {
	ev, err := s.Mine(r.Context(), identity.MustPrincipal(r))
	if err != nil {
		return err
	}
	return httpx.JSON(w, http.StatusOK, ev)
}

func (s *Service) handleCreate(w http.ResponseWriter, r *http.Request) error {
	var in EventInput
	if err := httpx.Decode(r, &in); err != nil {
		return err
	}
	e, err := s.Create(r.Context(), identity.MustPrincipal(r), in, ip(r))
	if err != nil {
		return httpErr(err)
	}
	return httpx.JSON(w, http.StatusCreated, e)
}

func (s *Service) handleGet(w http.ResponseWriter, r *http.Request) error {
	e, err := s.Get(r.Context(), identity.MustPrincipal(r), chi.URLParam(r, "id"))
	if err != nil {
		return httpErr(err)
	}
	return httpx.JSON(w, http.StatusOK, e)
}

func (s *Service) handleUpdate(w http.ResponseWriter, r *http.Request) error {
	var in EventInput
	if err := httpx.Decode(r, &in); err != nil {
		return err
	}
	e, err := s.Update(r.Context(), identity.MustPrincipal(r), chi.URLParam(r, "id"), in)
	if err != nil {
		return httpErr(err)
	}
	return httpx.JSON(w, http.StatusOK, e)
}

func (s *Service) handleCancel(w http.ResponseWriter, r *http.Request) error {
	e, err := s.Cancel(r.Context(), identity.MustPrincipal(r), chi.URLParam(r, "id"), ip(r))
	if err != nil {
		return httpErr(err)
	}
	return httpx.JSON(w, http.StatusOK, e)
}

func (s *Service) handleGuests(w http.ResponseWriter, r *http.Request) error {
	g, err := s.Guests(r.Context(), identity.MustPrincipal(r), chi.URLParam(r, "id"))
	if err != nil {
		return httpErr(err)
	}
	return httpx.JSON(w, http.StatusOK, g)
}

func (s *Service) handleAddGuest(w http.ResponseWriter, r *http.Request) error {
	var in GuestInput
	if err := httpx.Decode(r, &in); err != nil {
		return err
	}
	g, err := s.AddGuest(r.Context(), identity.MustPrincipal(r), chi.URLParam(r, "id"), in)
	if err != nil {
		return httpErr(err)
	}
	return httpx.JSON(w, http.StatusCreated, g)
}

func (s *Service) handleUpdateGuest(w http.ResponseWriter, r *http.Request) error {
	var in GuestInput
	if err := httpx.Decode(r, &in); err != nil {
		return err
	}
	g, err := s.UpdateGuest(r.Context(), identity.MustPrincipal(r), chi.URLParam(r, "id"), chi.URLParam(r, "gid"), in)
	if err != nil {
		return httpErr(err)
	}
	return httpx.JSON(w, http.StatusOK, g)
}

func (s *Service) handleRemoveGuest(w http.ResponseWriter, r *http.Request) error {
	if err := s.RemoveGuest(r.Context(), identity.MustPrincipal(r), chi.URLParam(r, "id"), chi.URLParam(r, "gid")); err != nil {
		return httpErr(err)
	}
	w.WriteHeader(http.StatusNoContent)
	return nil
}

func (s *Service) handleInvitation(w http.ResponseWriter, r *http.Request) error {
	inv, err := s.Invitation(r.Context(), chi.URLParam(r, "code"))
	if err != nil {
		return httpErr(err)
	}
	// Personal: never stored by shared caches.
	w.Header().Set("Cache-Control", "private, no-store")
	return httpx.JSON(w, http.StatusOK, inv)
}

func (s *Service) handleRespond(w http.ResponseWriter, r *http.Request) error {
	var in RSVPInput
	if err := httpx.Decode(r, &in); err != nil {
		return err
	}
	inv, err := s.Respond(r.Context(), chi.URLParam(r, "code"), in)
	if err != nil {
		return httpErr(err)
	}
	w.Header().Set("Cache-Control", "private, no-store")
	return httpx.JSON(w, http.StatusOK, inv)
}
