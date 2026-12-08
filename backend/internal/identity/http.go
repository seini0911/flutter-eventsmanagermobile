package identity

import (
	"errors"
	"math"
	"net/http"

	"github.com/go-chi/chi/v5"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/httpx"
)

// Routes mounts /v1/auth and /v1/me.
func (s *Service) Routes(r chi.Router) {
	r.Post("/v1/auth/otp/request", httpx.Handle(s.handleRequestCode))
	r.Post("/v1/auth/otp/verify", httpx.Handle(s.handleVerify))
	r.Post("/v1/auth/refresh", httpx.Handle(s.handleRefresh))
	r.Group(func(r chi.Router) {
		r.Use(s.RequireAuth)
		r.Post("/v1/auth/logout", httpx.Handle(s.handleLogout))
		r.Get("/v1/me", httpx.Handle(s.handleMe))
		r.Patch("/v1/me", httpx.Handle(s.handleUpdateMe))
	})
}

func (s *Service) handleRequestCode(w http.ResponseWriter, r *http.Request) error {
	var in struct {
		Phone    string `json:"phone"`
		Language string `json:"language"`
		Channel  string `json:"channel"`
	}
	if err := httpx.Decode(r, &in); err != nil {
		return err
	}
	phone, err := s.RequestCode(r.Context(), in.Phone, in.Language, in.Channel, httpx.ClientIP(r.Context()))
	if err != nil {
		return authError(err)
	}
	// The same answer whether or not the phone has an account (no enumeration).
	return httpx.JSON(w, http.StatusAccepted, map[string]any{
		"phone": phone, "expires_in": int(s.OTP.TTL.Seconds()), "resend_after": int(resendCooldown.Seconds()),
	})
}

func (s *Service) handleVerify(w http.ResponseWriter, r *http.Request) error {
	var in struct {
		Phone  string `json:"phone"`
		Code   string `json:"code"`
		Device string `json:"device"`
	}
	if err := httpx.Decode(r, &in); err != nil {
		return err
	}
	u, t, err := s.SignIn(r.Context(), in.Phone, in.Code, in.Device, httpx.ClientIP(r.Context()))
	if err != nil {
		return authError(err)
	}
	return httpx.JSON(w, http.StatusOK, map[string]any{"user": u, "tokens": t})
}

func (s *Service) handleRefresh(w http.ResponseWriter, r *http.Request) error {
	var in struct {
		RefreshToken string `json:"refresh_token"`
	}
	if err := httpx.Decode(r, &in); err != nil {
		return err
	}
	t, err := s.Refresh(r.Context(), in.RefreshToken)
	if err != nil {
		return authError(err)
	}
	return httpx.JSON(w, http.StatusOK, map[string]any{"tokens": t})
}

func (s *Service) handleLogout(w http.ResponseWriter, r *http.Request) error {
	if err := s.SignOut(r.Context(), MustPrincipal(r), httpx.ClientIP(r.Context())); err != nil {
		return err
	}
	w.WriteHeader(http.StatusNoContent)
	return nil
}

func (s *Service) handleMe(w http.ResponseWriter, r *http.Request) error {
	u, err := s.Me(r.Context(), MustPrincipal(r).UserID)
	if err != nil {
		return err
	}
	return httpx.JSON(w, http.StatusOK, u)
}

func (s *Service) handleUpdateMe(w http.ResponseWriter, r *http.Request) error {
	var in ProfileUpdate
	if err := httpx.Decode(r, &in); err != nil {
		return err
	}
	u, err := s.UpdateProfile(r.Context(), MustPrincipal(r).UserID, in)
	if errors.Is(err, ErrInvalidProfile) {
		return httpx.BadRequest(err.Error())
	}
	if err != nil {
		return err
	}
	return httpx.JSON(w, http.StatusOK, u)
}

func authError(err error) error {
	var rl *RateLimitError
	switch {
	case errors.As(err, &rl):
		e := httpx.E(http.StatusTooManyRequests, "rate_limited", "Too many attempts. Please wait before trying again.")
		e.RetryAfter = int(math.Ceil(rl.RetryAfter.Seconds()))
		return e
	case errors.Is(err, ErrInvalidChannel):
		return httpx.E(http.StatusBadRequest, "invalid_channel", "The code can be sent by sms or whatsapp.")
	case errors.Is(err, ErrInvalidPhone):
		return httpx.E(http.StatusBadRequest, "invalid_phone", "Enter a valid phone number, e.g. 6 90 00 00 01.")
	case errors.Is(err, ErrCodeInvalid):
		return httpx.E(http.StatusUnauthorized, "invalid_code", "The code is wrong or has expired.")
	case errors.Is(err, ErrSessionInvalid):
		return httpx.ErrUnauthorized
	}
	return err
}
