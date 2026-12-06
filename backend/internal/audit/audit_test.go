package audit_test

import (
	"context"
	"errors"
	"sync"
	"testing"

	"github.com/jackc/pgx/v5"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/audit"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/db"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/testdb"
)

func TestMain(m *testing.M) { testdb.Main(m) }

func TestChainIsIntactUnderConcurrentWrites(t *testing.T) {
	ctx := context.Background()
	pool := testdb.Pool(t)

	var wg sync.WaitGroup
	for i := range 20 {
		wg.Add(1)
		go func() {
			defer wg.Done()
			err := db.InPlatform(ctx, pool, func(tx pgx.Tx) error {
				return audit.Append(ctx, tx, audit.Entry{
					Action: "test.event", SubjectType: "thing", SubjectID: "x",
					Data: map[string]any{"i": i, "nested": map[string]any{"b": 2, "a": "é"}},
				})
			})
			if err != nil {
				t.Error(err)
			}
		}()
	}
	wg.Wait()

	_ = db.InPlatform(ctx, pool, func(tx pgx.Tx) error {
		broken, err := audit.Verify(ctx, tx)
		if err != nil {
			t.Fatal(err)
		}
		if broken != 0 {
			t.Fatalf("chain broken at seq %d", broken)
		}
		recs, err := audit.List(ctx, tx, "", 0, 100)
		if err != nil {
			t.Fatal(err)
		}
		if len(recs) != 20 {
			t.Fatalf("got %d records, want 20", len(recs))
		}
		return nil
	})
}

func TestLogIsAppendOnly(t *testing.T) {
	ctx := context.Background()
	pool := testdb.Pool(t)
	_ = db.InPlatform(ctx, pool, func(tx pgx.Tx) error {
		return audit.Append(ctx, tx, audit.Entry{Action: "test.once"})
	})
	for _, q := range []string{`UPDATE audit_log SET action = 'forged'`, `DELETE FROM audit_log`} {
		err := db.InPlatform(ctx, pool, func(tx pgx.Tx) error { _, err := tx.Exec(ctx, q); return err })
		if err == nil {
			t.Errorf("%q succeeded; the audit log must be append-only", q)
		}
	}
}

// Tampering by someone who bypasses the trigger (e.g. a database superuser)
// must still be detected by Verify.
func TestVerifyDetectsTampering(t *testing.T) {
	ctx := context.Background()
	pool := testdb.Pool(t)
	for range 3 {
		_ = db.InPlatform(ctx, pool, func(tx pgx.Tx) error {
			return audit.Append(ctx, tx, audit.Entry{Action: "test.tamper", Data: map[string]any{"amount": 1000}})
		})
	}
	var target int64
	err := db.InPlatform(ctx, pool, func(tx pgx.Tx) error {
		if err := tx.QueryRow(ctx, `SELECT max(seq) - 1 FROM audit_log`).Scan(&target); err != nil {
			return err
		}
		// Simulate a superuser edit: the table owner may disable its own triggers.
		if _, err := tx.Exec(ctx, `ALTER TABLE audit_log DISABLE TRIGGER audit_log_no_update`); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `UPDATE audit_log SET data = '{"amount": 1}' WHERE seq = $1`, target); err != nil {
			return err
		}
		broken, err := audit.Verify(ctx, tx)
		if err != nil {
			return err
		}
		if broken != target {
			t.Errorf("Verify reported %d, want the tampered seq %d", broken, target)
		}
		return errRollback
	})
	if !errors.Is(err, errRollback) {
		t.Fatal(err)
	}
}

type rollback struct{}

func (rollback) Error() string { return "rollback" }

var errRollback error = rollback{}
