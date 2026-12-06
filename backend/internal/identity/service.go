// Package identity handles sign-in by phone + OTP, device sessions and tokens.
package identity

import (
	"context"
	"errors"
	"log/slog"
	"slices"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/audit"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/notifications"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/db"
)

type Service struct {
	DB          *pgxpool.Pool
	OTP         OTPStore
	Sender      notifications.Sender
	TokenSecret []byte
	AccessTTL   time.Duration
	RefreshTTL  time.Duration
	AdminPhones []string
	// Count records security-relevant counters (metrics); may be nil.
	Count func(name, help string, labels ...string)
	Now   func() time.Time
}

type User struct {
	ID              string    `json:"id"`
	Phone           string    `json:"phone"`
	Name            string    `json:"name"`
	Language        string    `json:"language"`
	IsPlatformAdmin bool      `json:"is_platform_admin"`
	CreatedAt       time.Time `json:"created_at"`
}

type Tokens struct {
	AccessToken      string    `json:"access_token"`
	AccessExpiresAt  time.Time `json:"access_expires_at"`
	RefreshToken     string    `json:"refresh_token"`
	RefreshExpiresAt time.Time `json:"refresh_expires_at"`
	TokenType        string    `json:"token_type"`
}

var ErrSessionInvalid = errors.New("session invalid")

func (s *Service) now() time.Time {
	if s.Now != nil {
		return s.Now()
	}
	return time.Now()
}

func (s *Service) count(name, help string, labels ...string) {
	if s.Count != nil {
		s.Count(name, help, labels...)
	}
}

// RequestCode sends a sign-in code. The OTP goes out directly (not through the
// job queue) so the code is never written to the database.
func (s *Service) RequestCode(ctx context.Context, rawPhone, lang, ip string) (phone string, err error) {
	phone, err = NormalizePhone(rawPhone)
	if err != nil {
		return "", err
	}
	code, err := s.OTP.Issue(ctx, phone, ip)
	if err != nil {
		if errors.Is(err, ErrRateLimited) {
			s.count("security_events_total", "Security events by type.", "type", "otp_send_limited")
			slog.WarnContext(ctx, "otp send limited", "phone", notifications.Mask(phone), "ip", ip)
		}
		return "", err
	}
	if lang != "en" {
		lang = "fr"
	}
	body, err := notifications.Render("auth.otp", lang, map[string]any{"code": code, "minutes": int(s.OTP.TTL.Minutes())})
	if err != nil {
		return "", err
	}
	if err := s.Sender.Send(ctx, notifications.Message{To: phone, Channel: notifications.SMS, Template: "auth.otp", Language: lang, Body: body}); err != nil {
		return "", err
	}
	s.count("otp_sent_total", "OTP codes sent.")
	return phone, nil
}

// SignIn verifies the code, creates the user on first sign-in and opens a session.
func (s *Service) SignIn(ctx context.Context, rawPhone, code, deviceName, ip string) (User, Tokens, error) {
	phone, err := NormalizePhone(rawPhone)
	if err != nil {
		return User{}, Tokens{}, err
	}
	if err := s.OTP.Check(ctx, phone, ip, code); err != nil {
		label := "otp_wrong_code"
		if errors.Is(err, ErrRateLimited) {
			label = "otp_locked"
			slog.WarnContext(ctx, "otp verify locked", "phone", notifications.Mask(phone), "ip", ip)
		}
		s.count("security_events_total", "Security events by type.", "type", label)
		return User{}, Tokens{}, err
	}
	isAdmin := slices.Contains(s.AdminPhones, phone)
	var u User
	var t Tokens
	err = db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		var created bool
		err := tx.QueryRow(ctx, `
			INSERT INTO app_user (phone, is_platform_admin) VALUES ($1, $2)
			ON CONFLICT (phone) DO UPDATE SET is_platform_admin = app_user.is_platform_admin OR EXCLUDED.is_platform_admin,
			                                  updated_at = now()
			RETURNING id, phone, name, language, is_platform_admin, created_at, (xmax = 0)`,
			phone, isAdmin).Scan(&u.ID, &u.Phone, &u.Name, &u.Language, &u.IsPlatformAdmin, &u.CreatedAt, &created)
		if err != nil {
			return err
		}
		var status string
		if err := tx.QueryRow(ctx, `SELECT status FROM app_user WHERE id = $1`, u.ID).Scan(&status); err != nil {
			return err
		}
		if status != "active" {
			return ErrSessionInvalid
		}
		sessionID, toks, err := s.openSession(ctx, tx, u.ID, deviceName)
		if err != nil {
			return err
		}
		t = toks
		action := "auth.signed_in"
		if created {
			action = "auth.signed_up"
		}
		return audit.Append(ctx, tx, audit.Entry{ActorUserID: u.ID, Action: action, SubjectType: "session", SubjectID: sessionID, IP: ip,
			Data: map[string]any{"device": deviceName}})
	})
	if err != nil {
		return User{}, Tokens{}, err
	}
	s.count("sign_ins_total", "Successful sign-ins.")
	return u, t, nil
}

func (s *Service) openSession(ctx context.Context, tx pgx.Tx, userID, device string) (string, Tokens, error) {
	now := s.now()
	refresh, hash := NewRefreshToken()
	var sessionID string
	refreshExp := now.Add(s.RefreshTTL)
	if len(device) > 120 {
		device = device[:120]
	}
	if err := tx.QueryRow(ctx, `INSERT INTO device_session (user_id, device_name, refresh_token_hash, expires_at)
		VALUES ($1, $2, $3, $4) RETURNING id`, userID, device, hash, refreshExp).Scan(&sessionID); err != nil {
		return "", Tokens{}, err
	}
	return sessionID, s.tokens(sessionID, userID, refresh, refreshExp), nil
}

func (s *Service) tokens(sessionID, userID, refresh string, refreshExp time.Time) Tokens {
	exp := s.now().Add(s.AccessTTL)
	return Tokens{
		AccessToken:      SignAccessToken(s.TokenSecret, Claims{SessionID: sessionID, UserID: userID, Expiry: exp}),
		AccessExpiresAt:  exp.UTC(),
		RefreshToken:     refresh,
		RefreshExpiresAt: refreshExp.UTC(),
		TokenType:        "Bearer",
	}
}

// Refresh rotates the refresh token. If an old (already rotated) token is
// presented again, it was probably stolen: the whole session is revoked.
func (s *Service) Refresh(ctx context.Context, refreshToken string) (Tokens, error) {
	var t Tokens
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		var sessionID, userID string
		var exp time.Time
		var revoked *time.Time
		err := tx.QueryRow(ctx, `SELECT s.id, s.user_id, s.expires_at, s.revoked_at FROM device_session s
			JOIN app_user u ON u.id = s.user_id AND u.status = 'active'
			WHERE s.refresh_token_hash = $1 FOR UPDATE OF s`, HashRefreshToken(refreshToken)).Scan(&sessionID, &userID, &exp, &revoked)
		if errors.Is(err, pgx.ErrNoRows) {
			// Unknown token. Commit (return nil) so a reuse revocation is kept;
			// t stays empty and the caller gets ErrSessionInvalid below.
			return s.revokeOnReuse(ctx, tx, refreshToken)
		}
		if err != nil {
			return err
		}
		if revoked != nil || !s.now().Before(exp) {
			return ErrSessionInvalid
		}
		refresh, hash := NewRefreshToken()
		if _, err := tx.Exec(ctx, `UPDATE device_session SET previous_refresh_hash = refresh_token_hash, refresh_token_hash = $2, last_seen_at = now() WHERE id = $1`, sessionID, hash); err != nil {
			return err
		}
		t = s.tokens(sessionID, userID, refresh, exp)
		return nil
	})
	if err == nil && t.AccessToken == "" {
		return Tokens{}, ErrSessionInvalid
	}
	return t, err
}

// revokeOnReuse handles a refresh token that matches no current session. If it
// is the token replaced by the last rotation, someone else already used it:
// the session is revoked, so both the thief and the user must sign in again.
func (s *Service) revokeOnReuse(ctx context.Context, tx pgx.Tx, refreshToken string) error {
	var sessionID, userID string
	err := tx.QueryRow(ctx, `UPDATE device_session SET revoked_at = now()
		WHERE previous_refresh_hash = $1 AND revoked_at IS NULL RETURNING id, user_id`,
		HashRefreshToken(refreshToken)).Scan(&sessionID, &userID)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil
	}
	if err != nil {
		return err
	}
	s.count("security_events_total", "Security events by type.", "type", "refresh_token_reuse")
	slog.WarnContext(ctx, "refresh token reuse: session revoked", "session", sessionID)
	return audit.Append(ctx, tx, audit.Entry{ActorUserID: userID, Action: "auth.refresh_reuse_revoked", SubjectType: "session", SubjectID: sessionID})
}

// SignOut revokes the session of the current access token.
func (s *Service) SignOut(ctx context.Context, p Principal, ip string) error {
	return db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		if _, err := tx.Exec(ctx, `UPDATE device_session SET revoked_at = now() WHERE id = $1 AND revoked_at IS NULL`, p.SessionID); err != nil {
			return err
		}
		return audit.Append(ctx, tx, audit.Entry{ActorUserID: p.UserID, Action: "auth.signed_out", SubjectType: "session", SubjectID: p.SessionID, IP: ip})
	})
}

// Authenticate turns an access token into a Principal, checking that the
// session is still open and the user active.
func (s *Service) Authenticate(ctx context.Context, token string) (Principal, error) {
	c, err := ParseAccessToken(s.TokenSecret, token, s.now())
	if err != nil {
		return Principal{}, err
	}
	p := Principal{SessionID: c.SessionID, UserID: c.UserID}
	err = db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		err := tx.QueryRow(ctx, `SELECT u.phone, u.is_platform_admin FROM device_session s JOIN app_user u ON u.id = s.user_id
			WHERE s.id = $1 AND s.user_id = $2 AND s.revoked_at IS NULL AND s.expires_at > now() AND u.status = 'active'`,
			c.SessionID, c.UserID).Scan(&p.Phone, &p.IsPlatformAdmin)
		if errors.Is(err, pgx.ErrNoRows) {
			return ErrSessionInvalid
		}
		return err
	})
	return p, err
}

func (s *Service) Me(ctx context.Context, userID string) (User, error) {
	var u User
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		return tx.QueryRow(ctx, `SELECT id, phone, name, language, is_platform_admin, created_at FROM app_user WHERE id = $1`, userID).
			Scan(&u.ID, &u.Phone, &u.Name, &u.Language, &u.IsPlatformAdmin, &u.CreatedAt)
	})
	return u, err
}

// UpdateProfile changes the user's display name and language.
func (s *Service) UpdateProfile(ctx context.Context, userID, name, lang string) (User, error) {
	if lang != "fr" && lang != "en" {
		return User{}, errors.New("language must be fr or en")
	}
	if len(name) > 120 {
		return User{}, errors.New("name is too long")
	}
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		_, err := tx.Exec(ctx, `UPDATE app_user SET name = $2, language = $3, updated_at = now() WHERE id = $1`, userID, name, lang)
		return err
	})
	if err != nil {
		return User{}, err
	}
	return s.Me(ctx, userID)
}
