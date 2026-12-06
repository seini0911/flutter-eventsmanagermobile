// Package notifications renders templated messages in French and English and
// sends them through a channel provider (SMS, WhatsApp, push).
//
// Providers are adapters behind Sender. In development the DevSender logs the
// message and keeps the last ones in Redis so they can be read at /dev/outbox
// (this is how a developer reads an OTP code without a real SMS gateway).
package notifications

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"log/slog"
	"text/template"
	"time"

	"github.com/redis/go-redis/v9"
)

type Channel string

const (
	SMS      Channel = "sms"
	WhatsApp Channel = "whatsapp"
	Push     Channel = "push"
)

// Message is a rendered message ready to send.
type Message struct {
	To       string    `json:"to"` // E.164 phone, or device token for push
	Channel  Channel   `json:"channel"`
	Template string    `json:"template"`
	Language string    `json:"language"`
	Body     string    `json:"body"`
	SentAt   time.Time `json:"sent_at"`
}

// Sender delivers a message through one provider.
type Sender interface {
	Send(ctx context.Context, m Message) error
}

// templates holds every message text in both languages. Institutions will be
// able to override these per tenant (configuration group "notifications").
var templates = map[string]map[string]string{
	"auth.otp": {
		"fr": "JOSENT : votre code est {{.code}}. Il expire dans {{.minutes}} min. Ne le partagez avec personne.",
		"en": "JOSENT: your code is {{.code}}. It expires in {{.minutes}} min. Never share it.",
	},
	"payment.succeeded": {
		"fr": "JOSENT : paiement de {{.amount}} FCFA reçu (réf. {{.ref}}). Merci !",
		"en": "JOSENT: payment of {{.amount}} FCFA received (ref. {{.ref}}). Thank you!",
	},
	"payment.failed": {
		"fr": "JOSENT : le paiement de {{.amount}} FCFA n'a pas abouti. Aucun montant n'a été débité.",
		"en": "JOSENT: the payment of {{.amount}} FCFA did not go through. You were not charged.",
	},
}

// Templates returns the template names, for tests and the admin UI.
func Templates() map[string]map[string]string { return templates }

// Render builds the text of template name in lang ("fr" default, "en").
func Render(name, lang string, data map[string]any) (string, error) {
	byLang, ok := templates[name]
	if !ok {
		return "", fmt.Errorf("notifications: unknown template %q", name)
	}
	src, ok := byLang[lang]
	if !ok {
		src = byLang["fr"]
	}
	t, err := template.New(name).Option("missingkey=error").Parse(src)
	if err != nil {
		return "", err
	}
	var b bytes.Buffer
	if err := t.Execute(&b, data); err != nil {
		return "", fmt.Errorf("notifications: render %s: %w", name, err)
	}
	return b.String(), nil
}

// DevSender logs messages and keeps the last 50 in Redis under dev:outbox.
type DevSender struct{ Redis *redis.Client }

const outboxKey = "dev:outbox"

func (d DevSender) Send(ctx context.Context, m Message) error {
	m.SentAt = time.Now().UTC()
	slog.InfoContext(ctx, "dev message", "to", Mask(m.To), "channel", m.Channel, "template", m.Template)
	raw, _ := json.Marshal(m)
	pipe := d.Redis.TxPipeline()
	pipe.LPush(ctx, outboxKey, raw)
	pipe.LTrim(ctx, outboxKey, 0, 49)
	_, err := pipe.Exec(ctx)
	return err
}

// Outbox returns the dev messages, newest first (development only).
func Outbox(ctx context.Context, r *redis.Client) ([]Message, error) {
	items, err := r.LRange(ctx, outboxKey, 0, 49).Result()
	if err != nil {
		return nil, err
	}
	out := make([]Message, 0, len(items))
	for _, it := range items {
		var m Message
		if json.Unmarshal([]byte(it), &m) == nil {
			out = append(out, m)
		}
	}
	return out, nil
}

// Mask hides the middle of a phone number for logs and admin views: +2376****0001.
func Mask(phone string) string {
	if len(phone) <= 8 {
		return "****"
	}
	return phone[:5] + "****" + phone[len(phone)-4:]
}
