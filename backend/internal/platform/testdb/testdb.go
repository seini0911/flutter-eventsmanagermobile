// Package testdb gives each test package its own migrated PostgreSQL database,
// connected as the non-superuser application role so row-level security applies.
//
// Set TEST_DATABASE_ADMIN_URL to a superuser URL (docker compose provides one:
// postgres://postgres:postgres@localhost:5432/postgres?sslmode=disable).
// Without it, tests are skipped locally and fail in CI.
package testdb

import (
	"context"
	"crypto/rand"
	"encoding/hex"
	"fmt"
	"net/url"
	"os"
	"sync"
	"testing"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/redis/go-redis/v9"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/db"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/redisx"
)

const appRole = "josent_app"

var (
	once     sync.Once
	shared   *pgxpool.Pool
	dbName   string
	setupErr error
)

// Main runs the package's tests, then drops the database it created.
// Use it from TestMain: func TestMain(m *testing.M) { testdb.Main(m) }.
func Main(m *testing.M) {
	code := m.Run()
	if shared != nil {
		shared.Close()
		if a, err := pgx.Connect(context.Background(), os.Getenv("TEST_DATABASE_ADMIN_URL")); err == nil {
			_, _ = a.Exec(context.Background(), "DROP DATABASE IF EXISTS "+dbName+" WITH (FORCE)")
			_ = a.Close(context.Background())
		}
	}
	os.Exit(code)
}

// Pool returns a pool for a fresh database shared by the calling test package.
func Pool(t testing.TB) *pgxpool.Pool {
	t.Helper()
	admin := os.Getenv("TEST_DATABASE_ADMIN_URL")
	if admin == "" {
		if os.Getenv("CI") != "" {
			t.Fatal("TEST_DATABASE_ADMIN_URL is required in CI")
		}
		t.Skip("TEST_DATABASE_ADMIN_URL not set; start the stack with `docker compose up -d postgres redis`")
	}
	once.Do(func() { shared, setupErr = create(admin) })
	if setupErr != nil {
		t.Fatalf("test database: %v", setupErr)
	}
	return shared
}

func create(adminURL string) (*pgxpool.Pool, error) {
	ctx := context.Background()
	admin, err := pgx.Connect(ctx, adminURL)
	if err != nil {
		return nil, err
	}
	defer func() { _ = admin.Close(ctx) }()

	b := make([]byte, 6)
	_, _ = rand.Read(b)
	name := "josent_test_" + hex.EncodeToString(b)
	dbName = name

	// The role may already exist (shared server); creating it is idempotent here.
	// Test packages run in parallel processes: the advisory lock serialises the
	// check-then-create, or two first runs on a fresh server collide.
	if _, err := admin.Exec(ctx, fmt.Sprintf(`DO $$ BEGIN
		PERFORM pg_advisory_xact_lock(hashtext('josent-testdb-role'));
		IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = '%[1]s') THEN
			CREATE ROLE %[1]s LOGIN PASSWORD '%[1]s' NOSUPERUSER NOBYPASSRLS;
		END IF; END $$`, appRole)); err != nil {
		return nil, fmt.Errorf("create role: %w", err)
	}
	if _, err := admin.Exec(ctx, fmt.Sprintf("CREATE DATABASE %s OWNER %s", name, appRole)); err != nil {
		return nil, fmt.Errorf("create database: %w", err)
	}

	u, err := url.Parse(adminURL)
	if err != nil {
		return nil, err
	}
	u.User = url.UserPassword(appRole, appRole)
	u.Path = "/" + name
	pool, err := db.Connect(ctx, u.String())
	if err != nil {
		return nil, err
	}
	if err := db.Migrate(ctx, pool); err != nil {
		pool.Close()
		return nil, err
	}
	return pool, nil
}

// Redis returns a client for TEST_REDIS_URL. Tests must use unique keys
// (random phones, IPs), because packages run in parallel on the same server.
func Redis(t testing.TB) *redis.Client {
	t.Helper()
	u := os.Getenv("TEST_REDIS_URL")
	if u == "" {
		if os.Getenv("CI") != "" {
			t.Fatal("TEST_REDIS_URL is required in CI")
		}
		t.Skip("TEST_REDIS_URL not set; start the stack with `docker compose up -d postgres redis`")
	}
	c, err := redisx.Connect(context.Background(), u)
	if err != nil {
		t.Fatalf("redis: %v", err)
	}
	t.Cleanup(func() { _ = c.Close() })
	return c
}

// Phone returns a random, valid Cameroon mobile number.
func Phone() string {
	b := make([]byte, 4)
	_, _ = rand.Read(b)
	n := (uint32(b[0])<<24 | uint32(b[1])<<16 | uint32(b[2])<<8 | uint32(b[3])) % 100_000_000
	return fmt.Sprintf("+2376%08d", n)
}

// IP returns a random documentation-range IP address.
func IP() string {
	b := make([]byte, 2)
	_, _ = rand.Read(b)
	return fmt.Sprintf("198.51.%d.%d", b[0], b[1])
}
