// Package httpx holds the HTTP conventions shared by every module:
// JSON in and out, one error format (RFC 9457 problem details), and handlers
// that return errors instead of writing them.
package httpx

import (
	"encoding/json"
	"errors"
	"log/slog"
	"net/http"
	"strconv"
	"strings"
)

// Error is an error with an HTTP status and a stable machine-readable code.
// Clients switch on Code; Message is for humans and may change.
type Error struct {
	Status  int    `json:"status"`
	Code    string `json:"code"`
	Message string `json:"detail"`
	// RetryAfter, in seconds, is sent as a Retry-After header when > 0.
	RetryAfter int `json:"retry_after,omitempty"`
}

func (e *Error) Error() string { return e.Code + ": " + e.Message }

func E(status int, code, msg string) *Error { return &Error{Status: status, Code: code, Message: msg} }

var (
	ErrUnauthorized = E(http.StatusUnauthorized, "unauthorized", "Sign in to continue.")
	ErrForbidden    = E(http.StatusForbidden, "forbidden", "You do not have permission to do this.")
	ErrNotFound     = E(http.StatusNotFound, "not_found", "Not found.")
)

func BadRequest(msg string) *Error { return E(http.StatusBadRequest, "invalid_request", msg) }

// HandlerFunc is an http.HandlerFunc that may return an error.
type HandlerFunc func(w http.ResponseWriter, r *http.Request) error

// Handle adapts a HandlerFunc: *Error values are written as problem details,
// any other error is logged and answered with a generic 500.
func Handle(h HandlerFunc) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		if err := h(w, r); err != nil {
			WriteError(w, r, err)
		}
	}
}

func WriteError(w http.ResponseWriter, r *http.Request, err error) {
	var he *Error
	if !errors.As(err, &he) {
		slog.ErrorContext(r.Context(), "unhandled error", "err", err, "path", r.URL.Path)
		he = E(http.StatusInternalServerError, "internal", "Something went wrong. Please try again.")
	}
	if he.RetryAfter > 0 {
		w.Header().Set("Retry-After", strconv.Itoa(he.RetryAfter))
	}
	body := map[string]any{
		"type":       "https://josent.cm/errors/" + he.Code,
		"title":      http.StatusText(he.Status),
		"status":     he.Status,
		"code":       he.Code,
		"detail":     he.Message,
		"request_id": RequestID(r.Context()),
	}
	writeJSON(w, he.Status, "application/problem+json", body)
}

func JSON(w http.ResponseWriter, status int, v any) error {
	writeJSON(w, status, "application/json", v)
	return nil
}

func writeJSON(w http.ResponseWriter, status int, ctype string, v any) {
	w.Header().Set("Content-Type", ctype+"; charset=utf-8")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}

// MaxBody is the largest JSON body accepted by Decode (64 KiB).
const MaxBody = 64 << 10

// Decode reads a JSON body into v, rejecting unknown fields and oversized bodies.
func Decode(r *http.Request, v any) error {
	if ct := r.Header.Get("Content-Type"); ct != "" && !strings.HasPrefix(ct, "application/json") {
		return E(http.StatusUnsupportedMediaType, "unsupported_media_type", "Send JSON (Content-Type: application/json).")
	}
	dec := json.NewDecoder(http.MaxBytesReader(nil, r.Body, MaxBody))
	dec.DisallowUnknownFields()
	if err := dec.Decode(v); err != nil {
		var mbe *http.MaxBytesError
		if errors.As(err, &mbe) {
			return E(http.StatusRequestEntityTooLarge, "body_too_large", "The request body is too large.")
		}
		return BadRequest("Invalid JSON body: " + err.Error())
	}
	return nil
}
