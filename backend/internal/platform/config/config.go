// Package config reads the service configuration from environment variables.
// Every value has a safe development default except secrets, which must be
// set explicitly outside development.
package config

import (
	"errors"
	"fmt"
	"os"
	"strconv"
	"strings"
	"time"
)

type Config struct {
	Env         string // dev | test | staging | prod
	HTTPAddr    string
	DatabaseURL string
	RedisURL    string
	// PublicBaseURL is where the API is reachable by aggregators (webhooks).
	PublicBaseURL string

	// TokenSecret signs access tokens; OTPSecret keys the OTP hashes.
	TokenSecret []byte
	OTPSecret   []byte

	AccessTokenTTL  time.Duration
	RefreshTokenTTL time.Duration
	OTPTTL          time.Duration

	// PlatformAdminPhones are granted JOSENT Control access on sign-in (E.164).
	PlatformAdminPhones []string

	// SandboxWebhookSecret signs webhooks from the sandbox payment provider.
	SandboxWebhookSecret []byte

	MigrateOnStart bool
	CORSOrigins    []string
}

func (c Config) IsDev() bool { return c.Env == "dev" || c.Env == "test" }

// devSecret is only used when APP_ENV is dev or test; Load refuses to start
// elsewhere without real secrets.
const devSecret = "dev-only-insecure-secret-change-me-32b" //nolint:gosec // G101: placeholder, never valid outside dev

func Load() (Config, error) {
	c := Config{
		Env:                  get("APP_ENV", "dev"),
		HTTPAddr:             get("HTTP_ADDR", ":8080"),
		DatabaseURL:          get("DATABASE_URL", "postgres://josent_app:josent_app@localhost:5432/josent?sslmode=disable"),
		RedisURL:             get("REDIS_URL", "redis://localhost:6379/0"),
		PublicBaseURL:        get("PUBLIC_BASE_URL", "http://localhost:8080"),
		TokenSecret:          []byte(get("TOKEN_SECRET", "")),
		OTPSecret:            []byte(get("OTP_SECRET", "")),
		SandboxWebhookSecret: []byte(get("SANDBOX_WEBHOOK_SECRET", "")),
		PlatformAdminPhones:  list(get("PLATFORM_ADMIN_PHONES", "")),
		CORSOrigins:          list(get("CORS_ORIGINS", "http://localhost:3000")),
	}
	var err error
	if c.AccessTokenTTL, err = dur("ACCESS_TOKEN_TTL", 15*time.Minute); err != nil {
		return c, err
	}
	if c.RefreshTokenTTL, err = dur("REFRESH_TOKEN_TTL", 30*24*time.Hour); err != nil {
		return c, err
	}
	if c.OTPTTL, err = dur("OTP_TTL", 5*time.Minute); err != nil {
		return c, err
	}
	if c.MigrateOnStart, err = strconv.ParseBool(get("MIGRATE_ON_START", "true")); err != nil {
		return c, fmt.Errorf("MIGRATE_ON_START: %w", err)
	}
	for name, v := range map[string]*[]byte{"TOKEN_SECRET": &c.TokenSecret, "OTP_SECRET": &c.OTPSecret, "SANDBOX_WEBHOOK_SECRET": &c.SandboxWebhookSecret} {
		if len(*v) == 0 {
			if !c.IsDev() {
				return c, fmt.Errorf("%s must be set when APP_ENV=%s", name, c.Env)
			}
			*v = []byte(devSecret + name)
		}
		if len(*v) < 32 {
			return c, errors.New(name + " must be at least 32 bytes")
		}
	}
	return c, nil
}

func get(k, def string) string {
	if v, ok := os.LookupEnv(k); ok && v != "" {
		return v
	}
	return def
}

func list(s string) []string {
	var out []string
	for _, p := range strings.Split(s, ",") {
		if p = strings.TrimSpace(p); p != "" {
			out = append(out, p)
		}
	}
	return out
}

func dur(k string, def time.Duration) (time.Duration, error) {
	v := get(k, "")
	if v == "" {
		return def, nil
	}
	d, err := time.ParseDuration(v)
	if err != nil {
		return 0, fmt.Errorf("%s: %w", k, err)
	}
	return d, nil
}
