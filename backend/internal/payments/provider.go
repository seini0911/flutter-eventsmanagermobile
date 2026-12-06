// Package payments records payments collected by licensed aggregators
// (CinetPay, Kpay, ...). JOSENT never holds third-party funds (ADR-0002).
//
// Each aggregator is an adapter behind Provider; the business code never
// depends on one. A payment is a state machine:
//
//	created → pending → succeeded | failed | expired;  succeeded → refunded
//
// Webhooks are deduplicated by event id and never trusted alone: the status
// is always confirmed by asking the provider (Provider.Status).
package payments

import (
	"context"
	"errors"
	"net/http"
)

type Status string

const (
	Created   Status = "created"
	Pending   Status = "pending"
	Succeeded Status = "succeeded"
	Failed    Status = "failed"
	Expired   Status = "expired"
	Refunded  Status = "refunded"
)

// next lists the allowed transitions. A late success after failed/expired is
// accepted: if the provider says the money moved, the record must say so.
var next = map[Status][]Status{
	Created:   {Pending, Succeeded, Failed, Expired},
	Pending:   {Succeeded, Failed, Expired},
	Failed:    {Succeeded},
	Expired:   {Succeeded},
	Succeeded: {Refunded},
}

func canMove(from, to Status) bool {
	for _, s := range next[from] {
		if s == to {
			return true
		}
	}
	return false
}

// Final statuses never change again except by a late success or a refund.
func (s Status) Final() bool { return s == Succeeded || s == Failed || s == Expired || s == Refunded }

type CreateRequest struct {
	PaymentID   string
	Amount      int64
	Currency    string
	Method      string // mtn_momo | orange_money | card
	PayerPhone  string
	Description string
	NotifyURL   string // where the provider sends webhooks
}

type CreateResult struct {
	ProviderRef string
	Status      Status // usually Pending
	// Instructions for the payer, e.g. "Confirm with your PIN on your phone" or a USSD code.
	Instructions string
}

type StatusResult struct {
	Status Status
	Reason string
}

type WebhookEvent struct {
	EventID     string
	ProviderRef string
	// Raw is stored for audit and support.
	Raw []byte
}

// Provider is one aggregator integration.
type Provider interface {
	Name() string
	Methods() []string
	Create(ctx context.Context, r CreateRequest) (CreateResult, error)
	Status(ctx context.Context, providerRef string) (StatusResult, error)
	// ParseWebhook verifies the signature and extracts the event.
	ParseWebhook(r *http.Request, body []byte) (WebhookEvent, error)
}

var ErrBadSignature = errors.New("webhook signature invalid")
