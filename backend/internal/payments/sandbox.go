package payments

import (
	"bytes"
	"context"
	"crypto/hmac"
	"crypto/rand"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"strconv"
	"time"

	"github.com/redis/go-redis/v9"
)

// Sandbox is a local stand-in for a mobile money aggregator. It behaves like
// one: a payment stays pending until the payer "confirms with their PIN"
// (Sandbox.Complete, exposed at /dev/sandbox/... in development), then a
// signed webhook is sent to the API. Real aggregators plug in the same way.
type Sandbox struct {
	Redis  *redis.Client
	Secret []byte
	HTTP   *http.Client
}

type sandboxPayment struct {
	Ref       string `json:"ref"`
	Amount    int64  `json:"amount"`
	Phone     string `json:"phone"`
	Status    Status `json:"status"`
	Reason    string `json:"reason,omitempty"`
	NotifyURL string `json:"notify_url"`
}

const sandboxTTL = 7 * 24 * time.Hour

func (s *Sandbox) Name() string      { return "sandbox" }
func (s *Sandbox) Methods() []string { return []string{"mtn_momo", "orange_money"} }

func (s *Sandbox) Create(ctx context.Context, r CreateRequest) (CreateResult, error) {
	b := make([]byte, 8)
	_, _ = rand.Read(b)
	p := sandboxPayment{Ref: "SBX-" + hex.EncodeToString(b), Amount: r.Amount, Phone: r.PayerPhone, Status: Pending, NotifyURL: r.NotifyURL}
	if err := s.save(ctx, p); err != nil {
		return CreateResult{}, err
	}
	return CreateResult{ProviderRef: p.Ref, Status: Pending,
		Instructions: "Sandbox: confirm the payment from the JOSENT dev panel (simulates entering the mobile money PIN)."}, nil
}

func (s *Sandbox) Status(ctx context.Context, ref string) (StatusResult, error) {
	p, err := s.load(ctx, ref)
	if err != nil {
		return StatusResult{}, err
	}
	return StatusResult{Status: p.Status, Reason: p.Reason}, nil
}

// Complete simulates the payer's answer, then sends the signed webhook.
func (s *Sandbox) Complete(ctx context.Context, ref string, approve bool) error {
	p, err := s.load(ctx, ref)
	if err != nil {
		return err
	}
	if p.Status != Pending {
		return fmt.Errorf("sandbox payment %s is already %s", ref, p.Status)
	}
	p.Status = Succeeded
	if !approve {
		p.Status, p.Reason = Failed, "payer declined"
	}
	if err := s.save(ctx, p); err != nil {
		return err
	}
	b := make([]byte, 8)
	_, _ = rand.Read(b)
	body, _ := json.Marshal(map[string]any{"event_id": "evt_" + hex.EncodeToString(b), "ref": p.Ref, "status": p.Status})
	return s.send(ctx, p.NotifyURL, body)
}

func (s *Sandbox) send(ctx context.Context, url string, body []byte) error {
	ts := strconv.FormatInt(time.Now().Unix(), 10)
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, url, bytes.NewReader(body))
	if err != nil {
		return err
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("X-Sandbox-Timestamp", ts)
	req.Header.Set("X-Sandbox-Signature", s.sign(ts, body))
	client := s.HTTP
	if client == nil {
		client = &http.Client{Timeout: 10 * time.Second}
	}
	resp, err := client.Do(req)
	if err != nil {
		return fmt.Errorf("sandbox webhook: %w", err)
	}
	defer func() { _ = resp.Body.Close() }()
	if resp.StatusCode >= 300 {
		return fmt.Errorf("sandbox webhook: HTTP %d", resp.StatusCode)
	}
	return nil
}

// ParseWebhook checks the HMAC over "timestamp.body" and rejects messages
// older than 5 minutes (replay protection).
func (s *Sandbox) ParseWebhook(r *http.Request, body []byte) (WebhookEvent, error) {
	ts := r.Header.Get("X-Sandbox-Timestamp")
	sec, err := strconv.ParseInt(ts, 10, 64)
	if err != nil || time.Since(time.Unix(sec, 0)).Abs() > 5*time.Minute {
		return WebhookEvent{}, ErrBadSignature
	}
	if !hmac.Equal([]byte(r.Header.Get("X-Sandbox-Signature")), []byte(s.sign(ts, body))) {
		return WebhookEvent{}, ErrBadSignature
	}
	var in struct {
		EventID string `json:"event_id"`
		Ref     string `json:"ref"`
	}
	if err := json.Unmarshal(body, &in); err != nil || in.EventID == "" || in.Ref == "" {
		return WebhookEvent{}, errors.New("sandbox webhook: malformed body")
	}
	return WebhookEvent{EventID: in.EventID, ProviderRef: in.Ref, Raw: body}, nil
}

func (s *Sandbox) sign(ts string, body []byte) string {
	m := hmac.New(sha256.New, s.Secret)
	m.Write([]byte(ts + "."))
	m.Write(body)
	return hex.EncodeToString(m.Sum(nil))
}

func (s *Sandbox) save(ctx context.Context, p sandboxPayment) error {
	raw, _ := json.Marshal(p)
	return s.Redis.Set(ctx, "sandbox:pay:"+p.Ref, raw, sandboxTTL).Err()
}

func (s *Sandbox) load(ctx context.Context, ref string) (sandboxPayment, error) {
	raw, err := s.Redis.Get(ctx, "sandbox:pay:"+ref).Bytes()
	if errors.Is(err, redis.Nil) {
		return sandboxPayment{}, fmt.Errorf("sandbox payment %s not found", ref)
	}
	if err != nil {
		return sandboxPayment{}, err
	}
	var p sandboxPayment
	return p, json.Unmarshal(raw, &p)
}
