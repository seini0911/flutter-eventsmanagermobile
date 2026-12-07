package config

import (
	"strings"
	"testing"
)

const secret = "0123456789abcdef0123456789abcdef"

func setSecrets(t *testing.T) {
	t.Setenv("TOKEN_SECRET", secret)
	t.Setenv("OTP_SECRET", secret)
	t.Setenv("SANDBOX_WEBHOOK_SECRET", secret)
}

func TestDevDefaultsUseStandIns(t *testing.T) {
	t.Setenv("APP_ENV", "dev")
	c, err := Load()
	if err != nil {
		t.Fatal(err)
	}
	if c.MessagingProvider != "outbox" || len(c.PaymentProviders) != 1 || c.PaymentProviders[0] != "sandbox" {
		t.Fatalf("got %q %v", c.MessagingProvider, c.PaymentProviders)
	}
}

func TestStagingAcceptsStandInsWithRealSecrets(t *testing.T) {
	t.Setenv("APP_ENV", "staging")
	if _, err := Load(); err == nil || !strings.Contains(err.Error(), "must be set") {
		t.Fatalf("staging without secrets: want a secrets error, got %v", err)
	}
	setSecrets(t)
	if _, err := Load(); err != nil {
		t.Fatalf("staging with stand-ins: %v", err)
	}
}

func TestProductionRefusesStandIns(t *testing.T) {
	t.Setenv("APP_ENV", "prod")
	setSecrets(t)
	_, err := Load()
	if err == nil || !strings.Contains(err.Error(), "MESSAGING_PROVIDER=outbox is a stand-in") {
		t.Fatalf("prod with the outbox: got %v", err)
	}
	// Even with a (future) real messaging provider, the sandbox aggregator is refused.
	messagingProviders["realsms"] = false
	t.Cleanup(func() { delete(messagingProviders, "realsms") })
	t.Setenv("MESSAGING_PROVIDER", "realsms")
	if _, err := Load(); err == nil || !strings.Contains(err.Error(), "payment provider sandbox is a stand-in") {
		t.Fatalf("prod with the sandbox: got %v", err)
	}
}

func TestRejectsUnknownValues(t *testing.T) {
	for name, env := range map[string]map[string]string{
		"env":       {"APP_ENV": "production"},
		"messaging": {"MESSAGING_PROVIDER": "twilio"},
		"payments":  {"PAYMENT_PROVIDERS": "sandbox,kpay"},
		"empty":     {"PAYMENT_PROVIDERS": " , "},
	} {
		t.Run(name, func(t *testing.T) {
			t.Setenv("APP_ENV", "dev")
			for k, v := range env {
				t.Setenv(k, v)
			}
			if _, err := Load(); err == nil {
				t.Fatal("want an error")
			}
		})
	}
}
