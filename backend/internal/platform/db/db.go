// Package db owns the PostgreSQL pool, scoped transactions and migrations.
//
// Every query runs inside a scoped transaction:
//   - InTenant(ctx, pool, tenantID, fn): sees only that tenant's rows (RLS).
//   - InPlatform(ctx, pool, fn): cross-tenant, for identity and JOSENT Control.
//
// Without one of the two, row-level security hides all tenant rows.
package db

import (
	"context"
	"database/sql"
	"errors"
	"fmt"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/jackc/pgx/v5/stdlib"
	"github.com/pressly/goose/v3"
	"github.com/riverqueue/river/riverdriver/riverpgxv5"
	"github.com/riverqueue/river/rivermigrate"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/migrations"
)

// ErrNotFound is returned when a requested row does not exist (or is not visible).
var ErrNotFound = errors.New("not found")

func Connect(ctx context.Context, url string) (*pgxpool.Pool, error) {
	cfg, err := pgxpool.ParseConfig(url)
	if err != nil {
		return nil, fmt.Errorf("parse DATABASE_URL: %w", err)
	}
	pool, err := pgxpool.NewWithConfig(ctx, cfg)
	if err != nil {
		return nil, err
	}
	if err := pool.Ping(ctx); err != nil {
		pool.Close()
		return nil, fmt.Errorf("ping database: %w", err)
	}
	return pool, nil
}

// InTenant runs fn in a transaction restricted to one tenant's rows.
func InTenant(ctx context.Context, pool *pgxpool.Pool, tenantID string, fn func(pgx.Tx) error) error {
	if tenantID == "" {
		return errors.New("db: empty tenant id")
	}
	return inTx(ctx, pool, fn, "app.tenant_id", tenantID)
}

// InPlatform runs fn in a cross-tenant transaction. Callers must apply their
// own filters; use only for identity, platform administration and jobs.
func InPlatform(ctx context.Context, pool *pgxpool.Pool, fn func(pgx.Tx) error) error {
	return inTx(ctx, pool, fn, "app.scope", "platform")
}

func inTx(ctx context.Context, pool *pgxpool.Pool, fn func(pgx.Tx) error, key, val string) error {
	return pgx.BeginFunc(ctx, pool, func(tx pgx.Tx) error {
		// is_local = true: the setting ends with the transaction, so a pooled
		// connection never leaks one request's scope into the next.
		if _, err := tx.Exec(ctx, "SELECT set_config($1, $2, true)", key, val); err != nil {
			return err
		}
		return fn(tx)
	})
}

// Migrate applies the schema migrations, then River's job-queue migrations.
func Migrate(ctx context.Context, pool *pgxpool.Pool) error {
	goose.SetBaseFS(migrations.FS)
	goose.SetLogger(goose.NopLogger())
	if err := goose.SetDialect("postgres"); err != nil {
		return err
	}
	sqlDB := stdlib.OpenDBFromPool(pool)
	defer func() { _ = sqlDB.Close() }()
	if err := goose.UpContext(ctx, sqlDB, "."); err != nil {
		return fmt.Errorf("schema migrations: %w", err)
	}
	return migrateRiver(ctx, pool)
}

func migrateRiver(ctx context.Context, pool *pgxpool.Pool) error {
	m, err := rivermigrate.New(riverpgxv5.New(pool), nil)
	if err != nil {
		return err
	}
	if _, err := m.Migrate(ctx, rivermigrate.DirectionUp, nil); err != nil {
		return fmt.Errorf("river migrations: %w", err)
	}
	return nil
}

// SQLDB exposes the pool as database/sql for tools that need it.
func SQLDB(pool *pgxpool.Pool) *sql.DB { return stdlib.OpenDBFromPool(pool) }
