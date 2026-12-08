// Package app assembles the modules into the API server and the worker.
package app

import (
	"context"
	"fmt"
	"log/slog"
	"net/http"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/redis/go-redis/v9"
	"github.com/riverqueue/river"
	"github.com/riverqueue/river/riverdriver/riverpgxv5"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/events"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/identity"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/notifications"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/payments"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/config"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/db"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/httpx"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/obs"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/redisx"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/tenantconfig"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/tenants"
)

// Version is set at build time (-ldflags "-X ...app.Version=...").
var Version = "dev"

type App struct {
	Cfg      config.Config
	DB       *pgxpool.Pool
	Redis    *redis.Client
	Metrics  *obs.Metrics
	Sender   notifications.Sender
	Identity *identity.Service
	Tenants  *tenants.Service
	Config   *tenantconfig.Store
	Payments *payments.Service
	Events   *events.Service
	Sandbox  *payments.Sandbox
	jobs     *river.Client[pgx.Tx]
}

// New connects to the database and Redis and builds every module.
func New(ctx context.Context, cfg config.Config) (*App, error) {
	pool, err := db.Connect(ctx, cfg.DatabaseURL)
	if err != nil {
		return nil, err
	}
	rdb, err := redisx.Connect(ctx, cfg.RedisURL)
	if err != nil {
		pool.Close()
		return nil, err
	}
	a := &App{Cfg: cfg, DB: pool, Redis: rdb, Metrics: obs.NewMetrics()}
	// config.Load has checked the provider names (and refused stand-ins in prod).
	// Real SMS/WhatsApp and aggregator adapters are added beside these.
	switch cfg.MessagingProvider {
	case "outbox":
		a.Sender = notifications.DevSender{Redis: rdb}
	default:
		return nil, fmt.Errorf("messaging provider %q is not wired", cfg.MessagingProvider)
	}

	if a.Config, err = tenantconfig.New(pool); err != nil {
		return nil, err
	}
	a.Tenants = &tenants.Service{DB: pool}
	a.Events = &events.Service{DB: pool}
	a.Identity = &identity.Service{
		DB: pool, Sender: a.Sender, TokenSecret: cfg.TokenSecret,
		OTP:       identity.OTPStore{Redis: rdb, Secret: cfg.OTPSecret, TTL: cfg.OTPTTL},
		AccessTTL: cfg.AccessTokenTTL, RefreshTTL: cfg.RefreshTokenTTL,
		AdminPhones: cfg.PlatformAdminPhones, Count: a.Metrics.Inc,
	}
	providers := map[string]payments.Provider{}
	for _, name := range cfg.PaymentProviders {
		switch name {
		case "sandbox":
			a.Sandbox = &payments.Sandbox{Redis: rdb, Secret: cfg.SandboxWebhookSecret}
			providers[name] = a.Sandbox
		default:
			return nil, fmt.Errorf("payment provider %q is not wired", name)
		}
	}
	a.Payments = &payments.Service{
		DB: pool, Providers: providers,
		PublicBaseURL: cfg.PublicBaseURL, Count: a.Metrics.Inc,
		Routing: func(ctx context.Context, tenantID string) (string, error) {
			doc, _, err := a.Config.Effective(ctx, tenantID, "payment", "")
			if err != nil {
				return "", err
			}
			r, _ := doc["routing"].(string)
			return r, nil
		},
	}
	return a, nil
}

func (a *App) Close() {
	_ = a.Redis.Close()
	a.DB.Close()
}

// Router builds the HTTP handler.
func (a *App) Router() http.Handler {
	r := chi.NewRouter()
	r.Use(httpx.SecurityHeaders, httpx.CORS(a.Cfg.CORSOrigins))

	r.Get("/healthz", func(w http.ResponseWriter, _ *http.Request) { _, _ = w.Write([]byte("ok")) })
	r.Get("/readyz", httpx.Handle(a.ready))
	// Metrics are served on the internal listener (:8081); the public router
	// exposes them only in dev, for the smoke test.
	if a.Cfg.IsDev() {
		r.Handle("/metrics", a.Metrics.Handler())
	}
	r.Get("/v1/version", httpx.Handle(func(w http.ResponseWriter, _ *http.Request) error {
		return httpx.JSON(w, http.StatusOK, map[string]any{"version": Version, "env": a.Cfg.Env})
	}))

	a.Identity.Routes(r)
	a.Payments.Routes(r, a.Identity.RequireAuth)
	a.Events.Routes(r, a.Identity.RequireAuth)
	r.Group(func(r chi.Router) {
		r.Use(a.Identity.RequireAuth)
		a.tenantRoutes(r)
	})
	if a.Cfg.IsDev() {
		a.devRoutes(r)
	}
	r.NotFound(func(w http.ResponseWriter, r *http.Request) { httpx.WriteError(w, r, httpx.ErrNotFound) })
	r.MethodNotAllowed(func(w http.ResponseWriter, r *http.Request) {
		httpx.WriteError(w, r, httpx.E(http.StatusMethodNotAllowed, "method_not_allowed", "Method not allowed."))
	})

	return withRoutePattern(r, func(h http.Handler, routeOf func(*http.Request) string) http.Handler {
		return httpx.Base(h, !a.Cfg.IsDev(), a.Metrics.ObserveHTTP, routeOf)
	})
}

// withRoutePattern lets middleware outside the chi router read the matched
// route pattern (metrics labels, logs). chi records the pattern in its route
// context, which it creates inside its own ServeHTTP unless the request already
// carries one: so one is created here, before wrap's middleware runs.
func withRoutePattern(router http.Handler, wrap func(http.Handler, func(*http.Request) string) http.Handler) http.Handler {
	routeOf := func(req *http.Request) string {
		if rc := chi.RouteContext(req.Context()); rc != nil && rc.RoutePattern() != "" {
			if p := strings.TrimSuffix(rc.RoutePattern(), "/"); p != "" {
				return p
			}
			return "/"
		}
		return "unmatched"
	}
	h := wrap(router, routeOf)
	return http.HandlerFunc(func(w http.ResponseWriter, req *http.Request) {
		ctx := context.WithValue(req.Context(), chi.RouteCtxKey, chi.NewRouteContext())
		h.ServeHTTP(w, req.WithContext(ctx))
	})
}

func (a *App) ready(w http.ResponseWriter, r *http.Request) error {
	ctx, cancel := context.WithTimeout(r.Context(), 2*time.Second)
	defer cancel()
	checks := map[string]string{"database": "ok", "redis": "ok"}
	status := http.StatusOK
	if err := a.DB.Ping(ctx); err != nil {
		checks["database"], status = "down", http.StatusServiceUnavailable
	}
	if err := a.Redis.Ping(ctx).Err(); err != nil {
		checks["redis"], status = "down", http.StatusServiceUnavailable
	}
	return httpx.JSON(w, status, map[string]any{"status": http.StatusText(status), "checks": checks, "version": Version})
}

// insertClient returns an insert-only River client (the API enqueues, the worker runs).
func (a *App) insertClient() (*river.Client[pgx.Tx], error) {
	if a.jobs == nil {
		c, err := river.NewClient(riverpgxv5.New(a.DB), &river.Config{})
		if err != nil {
			return nil, err
		}
		a.jobs = c
	}
	return a.jobs, nil
}

// RunAPI serves HTTP until ctx is cancelled, then drains connections.
func (a *App) RunAPI(ctx context.Context) error {
	if a.Cfg.MigrateOnStart {
		if err := db.Migrate(ctx, a.DB); err != nil {
			return err
		}
		slog.Info("migrations applied")
	}
	jobs, err := a.insertClient()
	if err != nil {
		return err
	}
	a.Payments.Jobs = jobs
	srv := &http.Server{
		Addr:              a.Cfg.HTTPAddr,
		Handler:           a.Router(),
		ReadHeaderTimeout: 5 * time.Second,
		ReadTimeout:       15 * time.Second,
		WriteTimeout:      30 * time.Second,
		IdleTimeout:       120 * time.Second,
		MaxHeaderBytes:    32 << 10,
	}
	// Internal listener for Prometheus; never published outside the private network.
	internal := &http.Server{Addr: ":8081", Handler: a.Metrics.Handler(), ReadHeaderTimeout: 5 * time.Second}
	go func() { _ = internal.ListenAndServe() }()
	defer func() { _ = internal.Close() }()

	errc := make(chan error, 1)
	go func() {
		slog.Info("api listening", "addr", a.Cfg.HTTPAddr, "version", Version)
		errc <- srv.ListenAndServe()
	}()
	select {
	case err := <-errc:
		return err
	case <-ctx.Done():
	}
	slog.Info("api shutting down")
	sctx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
	defer cancel()
	return srv.Shutdown(sctx)
}

// RunWorker processes background jobs until ctx is cancelled.
func (a *App) RunWorker(ctx context.Context) error {
	workers := river.NewWorkers()
	river.AddWorker(workers, &notifications.SendWorker{Sender: a.Sender})
	river.AddWorker(workers, &payments.ReconcileWorker{Service: a.Payments})
	client, err := river.NewClient(riverpgxv5.New(a.DB), &river.Config{
		Queues: map[string]river.QueueConfig{
			river.QueueDefault: {MaxWorkers: 10},
			"notifications":    {MaxWorkers: 20},
			"payments":         {MaxWorkers: 5},
		},
		Workers: workers,
		PeriodicJobs: []*river.PeriodicJob{
			river.NewPeriodicJob(river.PeriodicInterval(time.Minute),
				func() (river.JobArgs, *river.InsertOpts) { return payments.ReconcileArgs{}, nil },
				&river.PeriodicJobOpts{RunOnStart: true}),
		},
	})
	if err != nil {
		return err
	}
	a.Payments.Jobs = client
	if err := client.Start(ctx); err != nil {
		return err
	}
	// Job outcomes and timings, for dashboards and alerts.
	events, unsubscribe := client.Subscribe(river.EventKindJobCompleted, river.EventKindJobFailed,
		river.EventKindJobCancelled, river.EventKindJobSnoozed)
	defer unsubscribe()
	go a.countJobs(events)

	// Liveness for the container healthcheck, and the worker's metrics.
	mux := http.NewServeMux()
	mux.Handle("/metrics", a.Metrics.Handler())
	mux.HandleFunc("/", func(w http.ResponseWriter, _ *http.Request) { _, _ = w.Write([]byte("ok")) })
	hs := &http.Server{Addr: ":8081", ReadHeaderTimeout: 5 * time.Second, Handler: mux}
	go func() { _ = hs.ListenAndServe() }()
	slog.Info("worker started", "version", Version)
	<-ctx.Done()
	slog.Info("worker stopping")
	sctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
	defer cancel()
	_ = hs.Shutdown(sctx)
	if err := client.Stop(sctx); err != nil {
		return fmt.Errorf("stop worker: %w", err)
	}
	return nil
}

// countJobs turns River job events into metrics until the subscription closes.
func (a *App) countJobs(events <-chan *river.Event) {
	outcome := map[river.EventKind]string{
		river.EventKindJobCompleted: "completed",
		river.EventKindJobFailed:    "failed",
		river.EventKindJobCancelled: "cancelled",
		river.EventKindJobSnoozed:   "snoozed",
	}
	for ev := range events {
		if ev.Job == nil {
			continue
		}
		a.Metrics.Inc("jobs_total", "Background jobs by kind, queue and outcome.",
			"kind", ev.Job.Kind, "queue", ev.Job.Queue, "outcome", outcome[ev.Kind])
		if ev.JobStats != nil {
			a.Metrics.Observe("job_run_seconds", "Time a job spent running.", ev.JobStats.RunDuration.Seconds(), "kind", ev.Job.Kind)
			a.Metrics.Observe("job_queue_wait_seconds", "Time a job waited before it started.", ev.JobStats.QueueWaitDuration.Seconds(), "kind", ev.Job.Kind)
		}
	}
}
