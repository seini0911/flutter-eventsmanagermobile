// Command josent is the JOSENT backend: one binary, several roles.
//
//	josent api                start the HTTP API (applies migrations if MIGRATE_ON_START=true)
//	josent worker             run background jobs (notifications, reconciliation)
//	josent migrate            apply database migrations and exit
//	josent healthcheck URL    exit 0 if URL answers 2xx (container healthchecks; no curl in the image)
//	josent outbox [PHONE]     print the stand-in outbox (MESSAGING_PROVIDER=outbox), e.g. OTP codes
//	josent sandbox-pay REF approve|decline   settle a sandbox payment (PAYMENT_PROVIDERS has sandbox)
//	josent version
//
// outbox and sandbox-pay replace the dev-only HTTP routes on a staging server:
// they are reachable only by an operator with shell access, never over HTTP.
package main

import (
	"context"
	"fmt"
	"net/http"
	"os"
	"os/signal"
	"slices"
	"syscall"
	"time"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/app"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/notifications"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/payments"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/config"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/db"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/obs"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/redisx"
)

func main() {
	if err := run(os.Args[1:]); err != nil {
		fmt.Fprintln(os.Stderr, "josent:", err)
		os.Exit(1)
	}
}

func run(args []string) error {
	if len(args) == 0 {
		return fmt.Errorf("usage: josent api|worker|migrate|outbox [PHONE]|sandbox-pay REF approve|decline|healthcheck URL|version")
	}
	switch args[0] {
	case "version":
		fmt.Println(app.Version)
		return nil
	case "healthcheck":
		url := "http://localhost:8080/readyz"
		if len(args) > 1 {
			url = args[1]
		}
		ctx, cancel := context.WithTimeout(context.Background(), 3*time.Second)
		defer cancel()
		// The URL is the operator's own healthcheck target, given on the command line.
		req, err := http.NewRequestWithContext(ctx, http.MethodGet, url, nil) //nolint:gosec // G704: see above
		if err != nil {
			return err
		}
		resp, err := http.DefaultClient.Do(req) //nolint:gosec // G704: see above
		if err != nil {
			return err
		}
		_ = resp.Body.Close()
		if resp.StatusCode/100 != 2 {
			return fmt.Errorf("unhealthy: HTTP %d", resp.StatusCode)
		}
		return nil
	}

	cfg, err := config.Load()
	if err != nil {
		return err
	}
	obs.NewLogger(cfg.Env, "josent-"+args[0])
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()

	switch args[0] {
	case "outbox":
		return outbox(ctx, cfg, args[1:])
	case "sandbox-pay":
		return sandboxPay(ctx, cfg, args[1:])
	}

	if args[0] == "migrate" {
		pool, err := db.Connect(ctx, cfg.DatabaseURL)
		if err != nil {
			return err
		}
		defer pool.Close()
		return db.Migrate(ctx, pool)
	}

	a, err := app.New(ctx, cfg)
	if err != nil {
		return err
	}
	defer a.Close()
	switch args[0] {
	case "api":
		return a.RunAPI(ctx)
	case "worker":
		return a.RunWorker(ctx)
	}
	return fmt.Errorf("unknown command %q", args[0])
}

func outbox(ctx context.Context, cfg config.Config, args []string) error {
	if cfg.MessagingProvider != "outbox" {
		return fmt.Errorf("MESSAGING_PROVIDER is %q: there is no outbox to read", cfg.MessagingProvider)
	}
	rdb, err := redisx.Connect(ctx, cfg.RedisURL)
	if err != nil {
		return err
	}
	defer func() { _ = rdb.Close() }()
	msgs, err := notifications.Outbox(ctx, rdb)
	if err != nil {
		return err
	}
	for _, m := range msgs {
		if len(args) > 0 && m.To != args[0] {
			continue
		}
		fmt.Printf("%s  %-8s %-15s %s\n", m.SentAt.Format(time.RFC3339), m.Channel, m.To, m.Body)
	}
	return nil
}

func sandboxPay(ctx context.Context, cfg config.Config, args []string) error {
	if len(args) != 2 || (args[1] != "approve" && args[1] != "decline") {
		return fmt.Errorf("usage: josent sandbox-pay REF approve|decline")
	}
	if !slices.Contains(cfg.PaymentProviders, "sandbox") {
		return fmt.Errorf("the sandbox payment provider is not enabled (PAYMENT_PROVIDERS)")
	}
	rdb, err := redisx.Connect(ctx, cfg.RedisURL)
	if err != nil {
		return err
	}
	defer func() { _ = rdb.Close() }()
	sb := &payments.Sandbox{Redis: rdb, Secret: cfg.SandboxWebhookSecret}
	if err := sb.Complete(ctx, args[0], args[1] == "approve"); err != nil {
		return err
	}
	fmt.Printf("%s: %sd; the provider webhook was sent\n", args[0], args[1])
	return nil
}
