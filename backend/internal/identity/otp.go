package identity

import (
	"context"
	"crypto/hmac"
	"crypto/rand"
	"encoding/hex"
	"errors"
	"fmt"
	"math/big"
	"time"

	"github.com/redis/go-redis/v9"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/redisx"
)

// OTP brute-force protection (see the "attacker guesses OTP codes" scenario):
//   - sending:   per phone 3 per 15 min and 10 per day; per IP 20 per hour;
//                at least 60 s between two codes for the same phone.
//   - verifying: 5 wrong guesses kill the current code; 10 wrong guesses per
//                phone per hour, or 30 per IP per hour, lock further attempts.
// Codes are 6 digits from crypto/rand, stored only as an HMAC, and single-use.

var (
	ErrRateLimited = errors.New("too many attempts")
	ErrCodeInvalid = errors.New("the code is wrong or has expired")
)

// RateLimitError says how long to wait.
type RateLimitError struct{ RetryAfter time.Duration }

func (e *RateLimitError) Error() string { return ErrRateLimited.Error() }
func (e *RateLimitError) Unwrap() error { return ErrRateLimited }

type limitRule struct {
	key   string
	limit redisx.Limit
}

var (
	sendPerPhone15m = redisx.Limit{Max: 3, Window: 15 * time.Minute}
	sendPerPhoneDay = redisx.Limit{Max: 10, Window: 24 * time.Hour}
	sendPerIPHour   = redisx.Limit{Max: 20, Window: time.Hour}
	failPerPhoneHr  = redisx.Limit{Max: 10, Window: time.Hour}
	failPerIPHour   = redisx.Limit{Max: 30, Window: time.Hour}
	resendCooldown  = 60 * time.Second
	maxGuessPerCode = 5
)

type OTPStore struct {
	Redis  *redis.Client
	Secret []byte
	TTL    time.Duration
}

// Issue checks the send limits and returns a fresh code for phone.
func (s OTPStore) Issue(ctx context.Context, phone, ip string) (string, error) {
	// The cooldown is checked first so that a rapid "resend" does not use up
	// the per-phone quota.
	if ttl, err := s.Redis.PTTL(ctx, "otp:cooldown:"+phone).Result(); err == nil && ttl > 0 {
		return "", &RateLimitError{RetryAfter: ttl}
	}
	for _, r := range []limitRule{
		{"otp:send:ip:" + ip, sendPerIPHour},
		{"otp:send:phone15:" + phone, sendPerPhone15m},
		{"otp:send:phoneday:" + phone, sendPerPhoneDay},
	} {
		ok, wait, err := redisx.Allow(ctx, s.Redis, r.key, r.limit)
		if err != nil {
			return "", err
		}
		if !ok {
			return "", &RateLimitError{RetryAfter: wait}
		}
	}
	n, err := rand.Int(rand.Reader, big.NewInt(1_000_000))
	if err != nil {
		return "", err
	}
	code := fmt.Sprintf("%06d", n.Int64())
	pipe := s.Redis.TxPipeline()
	pipe.HSet(ctx, "otp:code:"+phone, "h", s.hash(phone, code), "tries", 0)
	pipe.PExpire(ctx, "otp:code:"+phone, s.TTL)
	pipe.Set(ctx, "otp:cooldown:"+phone, 1, resendCooldown)
	if _, err := pipe.Exec(ctx); err != nil {
		return "", err
	}
	return code, nil
}

// Check verifies code for phone. A correct code is consumed.
func (s OTPStore) Check(ctx context.Context, phone, ip, code string) error {
	// Locked out already? (counters are read without incrementing)
	for _, r := range []limitRule{{"otp:fail:phone:" + phone, failPerPhoneHr}, {"otp:fail:ip:" + ip, failPerIPHour}} {
		n, err := s.Redis.Get(ctx, "rl:"+r.key).Int64()
		if err != nil && !errors.Is(err, redis.Nil) {
			return err
		}
		if n >= r.limit.Max {
			ttl, _ := s.Redis.PTTL(ctx, "rl:"+r.key).Result()
			return &RateLimitError{RetryAfter: max(ttl, time.Second)}
		}
	}
	key := "otp:code:" + phone
	stored, err := s.Redis.HGet(ctx, key, "h").Result()
	if errors.Is(err, redis.Nil) {
		return s.fail(ctx, phone, ip)
	}
	if err != nil {
		return err
	}
	if !hmac.Equal([]byte(stored), []byte(s.hash(phone, code))) {
		tries, err := s.Redis.HIncrBy(ctx, key, "tries", 1).Result()
		if err == nil && tries >= int64(maxGuessPerCode) {
			s.Redis.Del(ctx, key) // this code is burnt; the user must request a new one
		}
		return s.fail(ctx, phone, ip)
	}
	// Single use: only the request that deletes the key wins a race.
	if n, err := s.Redis.Del(ctx, key).Result(); err != nil || n == 0 {
		return ErrCodeInvalid
	}
	s.Redis.Del(ctx, "rl:otp:fail:phone:"+phone)
	return nil
}

func (s OTPStore) fail(ctx context.Context, phone, ip string) error {
	for _, r := range []limitRule{{"otp:fail:phone:" + phone, failPerPhoneHr}, {"otp:fail:ip:" + ip, failPerIPHour}} {
		if _, _, err := redisx.Allow(ctx, s.Redis, r.key, r.limit); err != nil {
			return err
		}
	}
	return ErrCodeInvalid
}

func (s OTPStore) hash(phone, code string) string {
	return hex.EncodeToString(mac(s.Secret, "otp|"+phone+"|"+code))
}
