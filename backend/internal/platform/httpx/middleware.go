package httpx

import (
	"context"
	"crypto/rand"
	"encoding/hex"
	"log/slog"
	"net"
	"net/http"
	"runtime/debug"
	"slices"
	"strings"
	"time"
)

type ctxKey int

const (
	keyRequestID ctxKey = iota
	keyClientIP
)

func RequestID(ctx context.Context) string { s, _ := ctx.Value(keyRequestID).(string); return s }
func ClientIP(ctx context.Context) string  { s, _ := ctx.Value(keyClientIP).(string); return s }

// Observer receives one call per finished request (metrics).
type Observer func(method, route string, status int, d time.Duration)

// Base wraps h with request id, client ip, recovery, access logging and metrics.
// trustProxy: read the client IP from X-Forwarded-For (only behind our own proxy/CDN).
func Base(h http.Handler, trustProxy bool, observe Observer, routeOf func(*http.Request) string) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		start := time.Now()
		id := r.Header.Get("X-Request-ID")
		if id == "" || len(id) > 64 {
			b := make([]byte, 8)
			_, _ = rand.Read(b)
			id = hex.EncodeToString(b)
		}
		ctx := context.WithValue(r.Context(), keyRequestID, id)
		ctx = context.WithValue(ctx, keyClientIP, clientIP(r, trustProxy))
		r = r.WithContext(ctx)
		w.Header().Set("X-Request-ID", id)

		sw := &statusWriter{ResponseWriter: w, status: http.StatusOK}
		defer func() {
			if p := recover(); p != nil {
				slog.ErrorContext(ctx, "panic", "panic", p, "stack", string(debug.Stack()))
				WriteError(sw, r, E(http.StatusInternalServerError, "internal", "Something went wrong. Please try again."))
			}
			d := time.Since(start)
			route := routeOf(r)
			if observe != nil {
				observe(r.Method, route, sw.status, d)
			}
			lvl := slog.LevelInfo
			if sw.status >= 500 {
				lvl = slog.LevelError
			}
			if route != "/healthz" && route != "/readyz" && route != "/metrics" {
				slog.Log(ctx, lvl, "http", "method", r.Method, "route", route, "status", sw.status,
					"ms", d.Milliseconds(), "request_id", id, "ip", ClientIP(ctx))
			}
		}()
		h.ServeHTTP(sw, r)
	})
}

// SecurityHeaders sets conservative headers for a JSON API.
func SecurityHeaders(h http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		hd := w.Header()
		hd.Set("X-Content-Type-Options", "nosniff")
		hd.Set("X-Frame-Options", "DENY")
		hd.Set("Referrer-Policy", "no-referrer")
		hd.Set("Content-Security-Policy", "default-src 'none'; frame-ancestors 'none'")
		hd.Set("Cache-Control", "no-store")
		h.ServeHTTP(w, r)
	})
}

// CORS allows the listed browser origins (the Next.js app) to call the API.
func CORS(origins []string) func(http.Handler) http.Handler {
	return func(h http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			o := r.Header.Get("Origin")
			if o != "" && slices.Contains(origins, o) {
				hd := w.Header()
				hd.Set("Access-Control-Allow-Origin", o)
				hd.Set("Vary", "Origin")
				hd.Set("Access-Control-Allow-Headers", "Authorization, Content-Type, Idempotency-Key, X-Request-ID")
				hd.Set("Access-Control-Allow-Methods", "GET, POST, PUT, PATCH, DELETE, OPTIONS")
				hd.Set("Access-Control-Max-Age", "600")
				hd.Set("Access-Control-Expose-Headers", "X-Request-ID, Retry-After")
			}
			if r.Method == http.MethodOptions && r.Header.Get("Access-Control-Request-Method") != "" {
				w.WriteHeader(http.StatusNoContent)
				return
			}
			h.ServeHTTP(w, r)
		})
	}
}

func clientIP(r *http.Request, trustProxy bool) string {
	if trustProxy {
		if xff := r.Header.Get("X-Forwarded-For"); xff != "" {
			return strings.TrimSpace(strings.Split(xff, ",")[0])
		}
	}
	host, _, err := net.SplitHostPort(r.RemoteAddr)
	if err != nil {
		return r.RemoteAddr
	}
	return host
}

type statusWriter struct {
	http.ResponseWriter
	status int
	wrote  bool
}

func (s *statusWriter) WriteHeader(code int) {
	if !s.wrote {
		s.status, s.wrote = code, true
	}
	s.ResponseWriter.WriteHeader(code)
}

func (s *statusWriter) Write(b []byte) (int, error) {
	if !s.wrote {
		s.wrote = true
	}
	return s.ResponseWriter.Write(b)
}

func (s *statusWriter) Unwrap() http.ResponseWriter { return s.ResponseWriter }
