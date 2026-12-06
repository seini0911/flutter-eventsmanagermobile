// Package redisx connects to Redis and provides a fixed-window rate limiter.
package redisx

import (
	"context"
	"fmt"
	"time"

	"github.com/redis/go-redis/v9"
)

func Connect(ctx context.Context, url string) (*redis.Client, error) {
	opt, err := redis.ParseURL(url)
	if err != nil {
		return nil, fmt.Errorf("parse REDIS_URL: %w", err)
	}
	c := redis.NewClient(opt)
	if err := c.Ping(ctx).Err(); err != nil {
		_ = c.Close()
		return nil, fmt.Errorf("ping redis: %w", err)
	}
	return c, nil
}

// Limit describes "at most Max events per Window".
type Limit struct {
	Max    int64
	Window time.Duration
}

// allowScript increments the counter and sets its expiry on first use, atomically.
var allowScript = redis.NewScript(`
local n = redis.call('INCR', KEYS[1])
if n == 1 then redis.call('PEXPIRE', KEYS[1], ARGV[1]) end
return {n, redis.call('PTTL', KEYS[1])}
`)

// Allow counts one event for key and reports whether it is within the limit.
// When refused, retryAfter is how long until the window resets.
func Allow(ctx context.Context, c *redis.Client, key string, l Limit) (ok bool, retryAfter time.Duration, err error) {
	res, err := allowScript.Run(ctx, c, []string{"rl:" + key}, l.Window.Milliseconds()).Int64Slice()
	if err != nil {
		return false, 0, err
	}
	n, ttl := res[0], time.Duration(res[1])*time.Millisecond
	if n > l.Max {
		return false, max(ttl, time.Second), nil
	}
	return true, 0, nil
}
