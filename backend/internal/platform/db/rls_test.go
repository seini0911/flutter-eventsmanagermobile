package db_test

import (
	"context"
	"testing"

	"github.com/jackc/pgx/v5"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/db"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/testdb"
)

func TestMain(m *testing.M) { testdb.Main(m) }

// A council must never see another council's rows, and code that forgets to
// pick a scope must see nothing at all.
func TestRowLevelSecurityIsolatesTenants(t *testing.T) {
	ctx := context.Background()
	pool := testdb.Pool(t)

	var a, b string
	err := db.InPlatform(ctx, pool, func(tx pgx.Tx) error {
		for _, p := range []*string{&a, &b} {
			if err := tx.QueryRow(ctx, `INSERT INTO tenant (type, name) VALUES ('council', 'Council') RETURNING id`).Scan(p); err != nil {
				return err
			}
			if _, err := tx.Exec(ctx, `INSERT INTO role (tenant_id, name) VALUES ($1, 'admin')`, *p); err != nil {
				return err
			}
		}
		return nil
	})
	if err != nil {
		t.Fatal(err)
	}

	count := func(tx pgx.Tx) int {
		var n int
		if err := tx.QueryRow(ctx, `SELECT count(*) FROM role WHERE tenant_id IN ($1, $2)`, a, b).Scan(&n); err != nil {
			t.Fatal(err)
		}
		return n
	}

	_ = db.InTenant(ctx, pool, a, func(tx pgx.Tx) error {
		if n := count(tx); n != 1 {
			t.Errorf("tenant A sees %d roles, want only its own 1", n)
		}
		// Writing into another tenant must be refused by the policy.
		if _, err := tx.Exec(ctx, `INSERT INTO role (tenant_id, name) VALUES ($1, 'intruder')`, b); err == nil {
			t.Error("tenant A could insert a row for tenant B")
		}
		return nil
	})

	// No scope at all: fail closed.
	conn, err := pool.Acquire(ctx)
	if err != nil {
		t.Fatal(err)
	}
	defer conn.Release()
	var n int
	if err := conn.QueryRow(ctx, `SELECT count(*) FROM role`).Scan(&n); err != nil {
		t.Fatal(err)
	}
	if n != 0 {
		t.Errorf("unscoped query sees %d roles, want 0", n)
	}

	// The scope must not leak to the next transaction on the same connection.
	_ = db.InTenant(ctx, pool, a, func(pgx.Tx) error { return nil })
	if err := conn.QueryRow(ctx, `SELECT count(*) FROM role`).Scan(&n); err != nil || n != 0 {
		t.Errorf("scope leaked after transaction: n=%d err=%v", n, err)
	}
}
