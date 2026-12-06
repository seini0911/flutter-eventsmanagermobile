// Command josent is the JOSENT backend: one binary, several roles.
//
//	josent api                start the HTTP API (applies migrations if MIGRATE_ON_START=true)
//	josent worker             run background jobs (notifications, reconciliation)
//	josent migrate            apply database migrations and exit
//	josent healthcheck URL    exit 0 if URL answers 2xx (container healthchecks; no curl in the image)
//	josent version
package main

import (
	"context"
	"fmt"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/app"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/config"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/db"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/obs"
)

func main() {
	if err := run(os.Args[1:]); err != nil {
		fmt.Fprintln(os.Stderr, "josent:", err)
		os.Exit(1)
	}
}

func run(args []string) error {
	if len(args) == 0 {
		return fmt.Errorf("usage: josent api|worker|migrate|healthcheck URL|version")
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
