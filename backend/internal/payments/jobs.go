package payments

import (
	"context"
	"time"

	"github.com/riverqueue/river"
)

// ReconcileArgs is the periodic job that settles open payments.
type ReconcileArgs struct{}

func (ReconcileArgs) Kind() string { return "payments.reconcile" }

func (ReconcileArgs) InsertOpts() river.InsertOpts {
	return river.InsertOpts{Queue: "payments", UniqueOpts: river.UniqueOpts{ByPeriod: 30 * time.Second}}
}

type ReconcileWorker struct {
	river.WorkerDefaults[ReconcileArgs]
	Service *Service
}

func (w *ReconcileWorker) Work(ctx context.Context, _ *river.Job[ReconcileArgs]) error {
	_, err := w.Service.Reconcile(ctx)
	return err
}

func (w *ReconcileWorker) Timeout(*river.Job[ReconcileArgs]) time.Duration { return 2 * time.Minute }
