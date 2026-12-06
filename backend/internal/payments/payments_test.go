package payments_test

import (
	"bytes"
	"context"
	"errors"
	"net/http"
	"net/http/httptest"
	"strconv"
	"testing"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/jackc/pgx/v5"
	"github.com/riverqueue/river"
	"github.com/riverqueue/river/riverdriver/riverpgxv5"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/audit"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/identity"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/payments"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/db"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/testdb"
)

func TestMain(m *testing.M) { testdb.Main(m) }

type env struct {
	svc     *payments.Service
	sandbox *payments.Sandbox
	payer   identity.Principal
	srv     *httptest.Server
}

func setup(t *testing.T) env {
	t.Helper()
	ctx := context.Background()
	pool := testdb.Pool(t)
	jobs, err := river.NewClient(riverpgxv5.New(pool), &river.Config{})
	if err != nil {
		t.Fatal(err)
	}
	sb := &payments.Sandbox{Redis: testdb.Redis(t), Secret: []byte("sandbox-secret-sandbox-secret-sa")}
	svc := &payments.Service{DB: pool, Providers: map[string]payments.Provider{"sandbox": sb}, Jobs: jobs,
		Routing: func(context.Context, string) (string, error) { return "offline", nil }}
	r := chi.NewRouter()
	svc.Routes(r, func(h http.Handler) http.Handler { return h })
	srv := httptest.NewServer(r)
	t.Cleanup(srv.Close)
	svc.PublicBaseURL = srv.URL

	phone := testdb.Phone()
	var uid string
	err = db.InPlatform(ctx, pool, func(tx pgx.Tx) error {
		return tx.QueryRow(ctx, `INSERT INTO app_user (phone) VALUES ($1) RETURNING id`, phone).Scan(&uid)
	})
	if err != nil {
		t.Fatal(err)
	}
	return env{svc: svc, sandbox: sb, payer: identity.Principal{UserID: uid, Phone: phone}, srv: srv}
}

func export(amount int64) payments.CreateInput {
	return payments.CreateInput{Purpose: "export", Amount: amount, Provider: "sandbox", Method: "orange_money"}
}

func TestSandboxPaymentSucceedsEndToEnd(t *testing.T) {
	ctx := context.Background()
	e := setup(t)
	pay, err := e.svc.Create(ctx, e.payer, export(1000), "order-0001-abc", "")
	if err != nil {
		t.Fatal(err)
	}
	if pay.Status != payments.Pending || pay.ProviderRef == nil || pay.Instructions == "" {
		t.Fatalf("after create: %+v", pay)
	}
	// The payer confirms with their PIN: the sandbox sends a signed webhook to the API.
	if err := e.sandbox.Complete(ctx, *pay.ProviderRef, true); err != nil {
		t.Fatal(err)
	}
	got, err := e.svc.Get(ctx, e.payer, pay.ID)
	if err != nil || got.Status != payments.Succeeded {
		t.Fatalf("after webhook: %+v %v", got, err)
	}
	// The receipt SMS was queued in the same transaction, and the change audited.
	var jobs, audits int
	_ = db.InPlatform(ctx, e.svc.DB, func(tx pgx.Tx) error {
		_ = tx.QueryRow(ctx, `SELECT count(*) FROM river_job WHERE kind = 'notifications.send' AND args->>'template' = 'payment.succeeded' AND args->>'to' = $1`, e.payer.Phone).Scan(&jobs)
		_ = tx.QueryRow(ctx, `SELECT count(*) FROM audit_log WHERE subject_id = $1 AND action IN ('payment.created', 'payment.succeeded')`, pay.ID).Scan(&audits)
		if broken, _ := audit.Verify(ctx, tx); broken != 0 {
			t.Errorf("audit chain broken at %d", broken)
		}
		return nil
	})
	if jobs != 1 || audits != 2 {
		t.Fatalf("receipt jobs %d (want 1), audit entries %d (want 2)", jobs, audits)
	}
}

func TestSameIdempotencyKeyNeverChargesTwice(t *testing.T) {
	ctx := context.Background()
	e := setup(t)
	a, err := e.svc.Create(ctx, e.payer, export(1000), "same-key-123", "")
	if err != nil {
		t.Fatal(err)
	}
	b, err := e.svc.Create(ctx, e.payer, export(1000), "same-key-123", "")
	if err != nil || b.ID != a.ID {
		t.Fatalf("retry created another payment: %s vs %s (%v)", a.ID, b.ID, err)
	}
	if _, err := e.svc.Create(ctx, e.payer, export(5000), "same-key-123", ""); !errors.Is(err, payments.ErrIdempotencyReused) {
		t.Fatalf("key reused for another amount: %v", err)
	}
}

func TestReplayedWebhookIsIgnoredAndForgedOneRejected(t *testing.T) {
	ctx := context.Background()
	e := setup(t)
	pay, err := e.svc.Create(ctx, e.payer, export(2500), "replay-key-01", "")
	if err != nil {
		t.Fatal(err)
	}
	ev := payments.WebhookEvent{EventID: "evt_fixed", ProviderRef: *pay.ProviderRef, Raw: []byte(`{}`)}
	if dup, err := e.svc.HandleWebhook(ctx, "sandbox", ev); err != nil || dup {
		t.Fatalf("first delivery: dup=%v err=%v", dup, err)
	}
	if dup, err := e.svc.HandleWebhook(ctx, "sandbox", ev); err != nil || !dup {
		t.Fatalf("second delivery not detected: dup=%v err=%v", dup, err)
	}
	// A webhook claiming success does not make it so: the provider still says pending.
	got, _ := e.svc.Get(ctx, e.payer, pay.ID)
	if got.Status != payments.Pending {
		t.Fatalf("status %s, want pending (webhooks are confirmed with the provider)", got.Status)
	}
	// Forged signature → 401.
	body := []byte(`{"event_id":"evt_x","ref":"` + *pay.ProviderRef + `","status":"succeeded"}`)
	req, _ := http.NewRequest(http.MethodPost, e.srv.URL+"/v1/webhooks/payments/sandbox", bytes.NewReader(body))
	req.Header.Set("X-Sandbox-Timestamp", strconv.FormatInt(time.Now().Unix(), 10))
	req.Header.Set("X-Sandbox-Signature", "00ff")
	resp, err := http.DefaultClient.Do(req)
	if err != nil {
		t.Fatal(err)
	}
	_ = resp.Body.Close()
	if resp.StatusCode != http.StatusUnauthorized {
		t.Fatalf("forged webhook: HTTP %d", resp.StatusCode)
	}
}

func TestDeclinedThenReconciledAndExpired(t *testing.T) {
	ctx := context.Background()
	e := setup(t)
	declined, _ := e.svc.Create(ctx, e.payer, export(1000), "declined-key-1", "")
	if err := e.sandbox.Complete(ctx, *declined.ProviderRef, false); err != nil {
		t.Fatal(err)
	}
	if got, _ := e.svc.Get(ctx, e.payer, declined.ID); got.Status != payments.Failed || got.FailureReason == "" {
		t.Fatalf("declined: %+v", got)
	}

	e.svc.PendingTTL = time.Second
	stale, _ := e.svc.Create(ctx, e.payer, export(1000), "stale-key-0001", "")
	_ = db.InPlatform(ctx, e.svc.DB, func(tx pgx.Tx) error {
		_, err := tx.Exec(ctx, `UPDATE payment SET updated_at = now() - interval '1 minute', expires_at = now() - interval '1 second' WHERE id = $1`, stale.ID)
		return err
	})
	if _, err := e.svc.Reconcile(ctx); err != nil {
		t.Fatal(err)
	}
	if got, _ := e.svc.Get(ctx, e.payer, stale.ID); got.Status != payments.Expired {
		t.Fatalf("stale payment: %s, want expired", got.Status)
	}
	// If the money arrives after all, the late success is recorded.
	if err := e.sandbox.Complete(ctx, *stale.ProviderRef, true); err != nil {
		t.Fatal(err)
	}
	if got, _ := e.svc.Get(ctx, e.payer, stale.ID); got.Status != payments.Succeeded {
		t.Fatalf("late success lost: %s", got.Status)
	}
}

func TestOfflineBeneficiaryRefusesOnlinePayment(t *testing.T) {
	e := setup(t)
	in := export(50000)
	in.Purpose, in.BeneficiaryTenantID = "deposit", "00000000-0000-0000-0000-000000000001"
	if _, err := e.svc.Create(context.Background(), e.payer, in, "offline-key-1", ""); !errors.Is(err, payments.ErrOfflineOnly) {
		t.Fatalf("got %v", err)
	}
}

func TestOtherPeopleCannotSeeMyPayment(t *testing.T) {
	ctx := context.Background()
	e := setup(t)
	pay, _ := e.svc.Create(ctx, e.payer, export(1000), "private-key-01", "")
	other := identity.Principal{UserID: "00000000-0000-0000-0000-0000000000ff"}
	if _, err := e.svc.Get(ctx, other, pay.ID); !errors.Is(err, payments.ErrNotFound) {
		t.Fatalf("another user read the payment: %v", err)
	}
}
