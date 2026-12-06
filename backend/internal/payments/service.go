package payments

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"slices"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/riverqueue/river"
	"github.com/riverqueue/river/rivertype"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/audit"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/identity"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/notifications"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/db"
)

// Jobs enqueues background jobs in the caller's transaction (River client).
type Jobs interface {
	InsertTx(ctx context.Context, tx pgx.Tx, args river.JobArgs, opts *river.InsertOpts) (*rivertype.JobInsertResult, error)
}

// RoutingLookup returns a beneficiary's routing mode ("split", "own_merchant", "offline").
type RoutingLookup func(ctx context.Context, tenantID string) (string, error)

type Service struct {
	DB            *pgxpool.Pool
	Providers     map[string]Provider
	Jobs          Jobs
	Routing       RoutingLookup
	PublicBaseURL string
	PendingTTL    time.Duration // how long a payer has to confirm (default 15 min)
	Count         func(name, help string, labels ...string)
}

var (
	ErrNotFound          = errors.New("payment not found")
	ErrIdempotencyReused = errors.New("this Idempotency-Key was already used for a different payment")
	ErrInvalid           = errors.New("invalid payment")
	ErrOfflineOnly       = errors.New("this beneficiary only takes payments at the counter")
)

var Purposes = []string{"export", "plan", "deposit", "balance", "gift", "quote"}

type Payment struct {
	ID                  string    `json:"id"`
	PayerUserID         string    `json:"payer_user_id"`
	BeneficiaryTenantID *string   `json:"beneficiary_tenant_id"`
	Purpose             string    `json:"purpose"`
	Amount              int64     `json:"amount"`
	Currency            string    `json:"currency"`
	Provider            string    `json:"provider"`
	Method              string    `json:"method"`
	Routing             string    `json:"routing"`
	Status              Status    `json:"status"`
	ProviderRef         *string   `json:"provider_ref"`
	FailureReason       string    `json:"failure_reason,omitempty"`
	Instructions        string    `json:"instructions,omitempty"`
	ExpiresAt           time.Time `json:"expires_at"`
	CreatedAt           time.Time `json:"created_at"`
	UpdatedAt           time.Time `json:"updated_at"`
}

type CreateInput struct {
	Purpose             string `json:"purpose"`
	Amount              int64  `json:"amount"`
	Provider            string `json:"provider"`
	Method              string `json:"method"`
	PayerPhone          string `json:"payer_phone"` // defaults to the signed-in user's phone
	BeneficiaryTenantID string `json:"beneficiary_tenant_id"`
	Description         string `json:"description"`
}

const cols = `id, payer_user_id, beneficiary_tenant_id, purpose, amount, currency, provider, method, routing, status,
	provider_ref, failure_reason, expires_at, created_at, updated_at`

func scan(row pgx.Row) (Payment, error) {
	var p Payment
	err := row.Scan(&p.ID, &p.PayerUserID, &p.BeneficiaryTenantID, &p.Purpose, &p.Amount, &p.Currency, &p.Provider, &p.Method,
		&p.Routing, &p.Status, &p.ProviderRef, &p.FailureReason, &p.ExpiresAt, &p.CreatedAt, &p.UpdatedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return p, ErrNotFound
	}
	return p, err
}

func (s *Service) count(name, help string, labels ...string) {
	if s.Count != nil {
		s.Count(name, help, labels...)
	}
}

// Create starts a payment. Calling it again with the same idempotency key
// returns the same payment instead of charging twice.
func (s *Service) Create(ctx context.Context, p identity.Principal, in CreateInput, idemKey, ip string) (Payment, error) {
	if len(idemKey) < 8 || len(idemKey) > 200 {
		return Payment{}, fmt.Errorf("%w: an Idempotency-Key header of 8-200 characters is required", ErrInvalid)
	}
	prov, ok := s.Providers[in.Provider]
	if !ok {
		return Payment{}, fmt.Errorf("%w: unknown provider %q", ErrInvalid, in.Provider)
	}
	if !slices.Contains(prov.Methods(), in.Method) {
		return Payment{}, fmt.Errorf("%w: %s does not support %q", ErrInvalid, in.Provider, in.Method)
	}
	if !slices.Contains(Purposes, in.Purpose) {
		return Payment{}, fmt.Errorf("%w: purpose must be one of %v", ErrInvalid, Purposes)
	}
	if in.Amount < 100 || in.Amount > 5_000_000 {
		return Payment{}, fmt.Errorf("%w: amount must be between 100 and 5 000 000 FCFA", ErrInvalid)
	}
	phone := p.Phone
	if in.PayerPhone != "" {
		var err error
		if phone, err = identity.NormalizePhone(in.PayerPhone); err != nil {
			return Payment{}, fmt.Errorf("%w: payer phone", ErrInvalid)
		}
	}
	routing := "platform"
	if in.BeneficiaryTenantID != "" {
		r, err := s.Routing(ctx, in.BeneficiaryTenantID)
		if err != nil {
			return Payment{}, err
		}
		if r == "offline" {
			return Payment{}, ErrOfflineOnly
		}
		routing = r
	}
	ttl := s.PendingTTL
	if ttl == 0 {
		ttl = 15 * time.Minute
	}

	var pay Payment
	var existing bool
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		row := tx.QueryRow(ctx, `
			INSERT INTO payment (payer_user_id, beneficiary_tenant_id, purpose, amount, provider, method, payer_phone, routing, idempotency_key, expires_at)
			VALUES ($1, nullif($2, '')::uuid, $3, $4, $5, $6, $7, $8, $9, now() + $10::interval)
			ON CONFLICT (payer_user_id, idempotency_key) DO NOTHING
			RETURNING `+cols,
			p.UserID, in.BeneficiaryTenantID, in.Purpose, in.Amount, in.Provider, in.Method, phone, routing, idemKey, ttl.String())
		var err error
		pay, err = scan(row)
		if errors.Is(err, ErrNotFound) { // conflict: the key was used before
			existing = true
			pay, err = scan(tx.QueryRow(ctx, `SELECT `+cols+` FROM payment WHERE payer_user_id = $1 AND idempotency_key = $2`, p.UserID, idemKey))
			if err != nil {
				return err
			}
			if pay.Amount != in.Amount || pay.Purpose != in.Purpose || pay.Provider != in.Provider || pay.Method != in.Method {
				return ErrIdempotencyReused
			}
			return nil
		}
		if err != nil {
			return err
		}
		return audit.Append(ctx, tx, audit.Entry{TenantID: in.BeneficiaryTenantID, ActorUserID: p.UserID, Action: "payment.created",
			SubjectType: "payment", SubjectID: pay.ID, IP: ip,
			Data: map[string]any{"amount": in.Amount, "purpose": in.Purpose, "provider": in.Provider, "method": in.Method, "routing": routing}})
	})
	if err != nil || existing {
		return pay, err
	}

	// Call the aggregator outside the transaction (never hold a DB lock over the network).
	res, perr := prov.Create(ctx, CreateRequest{PaymentID: pay.ID, Amount: pay.Amount, Currency: pay.Currency, Method: pay.Method,
		PayerPhone: phone, Description: in.Description, NotifyURL: s.PublicBaseURL + "/v1/webhooks/payments/" + prov.Name()})
	if perr != nil {
		slog.ErrorContext(ctx, "payment provider create failed", "payment", pay.ID, "provider", prov.Name(), "err", perr)
		pay, err = s.move(ctx, pay.ID, Failed, "", "provider unavailable", "")
		return pay, err
	}
	pay, err = s.move(ctx, pay.ID, res.Status, res.ProviderRef, "", "")
	pay.Instructions = res.Instructions
	s.count("payments_created_total", "Payments started.", "provider", prov.Name(), "method", in.Method)
	return pay, err
}

// move applies a status change if allowed and records its consequences.
// Moving to the current status is a no-op, so repeated calls are safe.
func (s *Service) move(ctx context.Context, id string, to Status, providerRef, reason, eventSource string) (Payment, error) {
	var out Payment
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		cur, err := scan(tx.QueryRow(ctx, `SELECT `+cols+` FROM payment WHERE id = $1 FOR UPDATE`, id))
		if err != nil {
			return err
		}
		out = cur
		if cur.Status == to || !canMove(cur.Status, to) {
			if providerRef != "" && cur.ProviderRef == nil {
				_, err = tx.Exec(ctx, `UPDATE payment SET provider_ref = $2, updated_at = now() WHERE id = $1`, id, providerRef)
				out.ProviderRef = &providerRef
			}
			return err
		}
		out, err = scan(tx.QueryRow(ctx, `UPDATE payment SET status = $2, provider_ref = coalesce(provider_ref, nullif($3, '')),
			failure_reason = $4, updated_at = now() WHERE id = $1 RETURNING `+cols, id, to, providerRef, reason))
		if err != nil {
			return err
		}
		if to == Pending {
			return nil // nothing to announce yet
		}
		data := map[string]any{"from": cur.Status, "to": to, "amount": cur.Amount}
		if eventSource != "" {
			data["source"] = eventSource
		}
		if reason != "" {
			data["reason"] = reason
		}
		tenant := ""
		if cur.BeneficiaryTenantID != nil {
			tenant = *cur.BeneficiaryTenantID
		}
		if err := audit.Append(ctx, tx, audit.Entry{TenantID: tenant, Action: "payment." + string(to),
			SubjectType: "payment", SubjectID: id, Data: data}); err != nil {
			return err
		}
		s.count("payments_final_total", "Payments reaching a final status.", "status", string(to))
		if (to == Succeeded || to == Failed) && s.Jobs != nil {
			var phone, lang string
			if err := tx.QueryRow(ctx, `SELECT p.payer_phone, u.language FROM payment p JOIN app_user u ON u.id = p.payer_user_id WHERE p.id = $1`, id).
				Scan(&phone, &lang); err != nil {
				return err
			}
			ref := id[:8]
			if out.ProviderRef != nil {
				ref = *out.ProviderRef
			}
			// Enqueued in the same transaction: the receipt is sent if and only if the status change commits.
			_, err := s.Jobs.InsertTx(ctx, tx, notifications.SendArgs{To: phone, Channel: notifications.SMS,
				Template: "payment." + string(to), Language: lang,
				Data: map[string]any{"amount": formatXAF(cur.Amount), "ref": ref}}, nil)
			return err
		}
		return nil
	})
	return out, err
}

// Get returns a payment visible to the caller (the payer).
func (s *Service) Get(ctx context.Context, p identity.Principal, id string) (Payment, error) {
	var pay Payment
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		var err error
		pay, err = scan(tx.QueryRow(ctx, `SELECT `+cols+` FROM payment WHERE id = $1 AND payer_user_id = $2`, id, p.UserID))
		return err
	})
	return pay, err
}

// Refresh asks the provider for the current status ("check again" in the app).
func (s *Service) Refresh(ctx context.Context, p identity.Principal, id string) (Payment, error) {
	pay, err := s.Get(ctx, p, id)
	if err != nil {
		return pay, err
	}
	return s.sync(ctx, pay, "refresh")
}

func (s *Service) sync(ctx context.Context, pay Payment, source string) (Payment, error) {
	if pay.ProviderRef == nil || pay.Status == Succeeded || pay.Status == Refunded {
		return pay, nil
	}
	prov, ok := s.Providers[pay.Provider]
	if !ok {
		return pay, fmt.Errorf("provider %s not configured", pay.Provider)
	}
	st, err := prov.Status(ctx, *pay.ProviderRef)
	if err != nil {
		return pay, err
	}
	return s.move(ctx, pay.ID, st.Status, "", st.Reason, source)
}

// HandleWebhook verifies and deduplicates a provider callback, then confirms
// the status with the provider. Returns duplicate = true for a replay.
func (s *Service) HandleWebhook(ctx context.Context, providerName string, ev WebhookEvent) (duplicate bool, err error) {
	prov, ok := s.Providers[providerName]
	if !ok {
		return false, ErrNotFound
	}
	var pay Payment
	err = db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		pay, err = scan(tx.QueryRow(ctx, `SELECT `+cols+` FROM payment WHERE provider = $1 AND provider_ref = $2`, prov.Name(), ev.ProviderRef))
		if err != nil {
			return err
		}
		tag, err := tx.Exec(ctx, `INSERT INTO payment_event (payment_id, provider, provider_event_id, status, payload)
			VALUES ($1, $2, $3, $4, $5) ON CONFLICT (provider, provider_event_id) DO NOTHING`,
			pay.ID, prov.Name(), ev.EventID, string(pay.Status), ev.Raw)
		if err != nil {
			return err
		}
		duplicate = tag.RowsAffected() == 0
		return nil
	})
	if err != nil || duplicate {
		if duplicate {
			s.count("webhooks_duplicate_total", "Webhooks received more than once (ignored).", "provider", prov.Name())
		}
		return duplicate, err
	}
	_, err = s.sync(ctx, pay, "webhook")
	return false, err
}

// Reconcile checks payments still open: it asks the provider for their status
// and expires those the payer never confirmed. Run it every minute (worker).
func (s *Service) Reconcile(ctx context.Context) (checked int, err error) {
	var open []Payment
	err = db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		rows, err := tx.Query(ctx, `SELECT `+cols+` FROM payment
			WHERE status IN ('created', 'pending') AND updated_at < now() - interval '30 seconds'
			ORDER BY created_at LIMIT 200`)
		if err != nil {
			return err
		}
		open, err = pgx.CollectRows(rows, func(r pgx.CollectableRow) (Payment, error) { return scan(r) })
		return err
	})
	if err != nil {
		return 0, err
	}
	for _, p := range open {
		got, err := s.sync(ctx, p, "reconciliation")
		if err != nil {
			slog.WarnContext(ctx, "reconcile: provider status failed", "payment", p.ID, "err", err)
		}
		if !got.Status.Final() && time.Now().After(p.ExpiresAt) {
			if _, err := s.move(ctx, p.ID, Expired, "", "the payer did not confirm in time", "reconciliation"); err != nil {
				return checked, err
			}
		}
		checked++
	}
	return checked, nil
}

func formatXAF(n int64) string {
	s := fmt.Sprintf("%d", n)
	var out []byte
	for i, c := range []byte(s) {
		if i > 0 && (len(s)-i)%3 == 0 {
			out = append(out, ' ')
		}
		out = append(out, c)
	}
	return string(out)
}
