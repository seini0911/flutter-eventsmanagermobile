package notifications

import (
	"context"

	"github.com/riverqueue/river"
)

// SendArgs is the job that sends one templated message. Never put secrets
// (OTP codes, tokens) in job arguments: they are stored in the jobs table.
type SendArgs struct {
	To       string         `json:"to"`
	Channel  Channel        `json:"channel"`
	Template string         `json:"template"`
	Language string         `json:"language"`
	Data     map[string]any `json:"data"`
}

func (SendArgs) Kind() string { return "notifications.send" }

func (SendArgs) InsertOpts() river.InsertOpts {
	return river.InsertOpts{Queue: "notifications", MaxAttempts: 8}
}

// SendWorker renders and sends; River retries with backoff on error.
type SendWorker struct {
	river.WorkerDefaults[SendArgs]
	Sender Sender
}

func (w *SendWorker) Work(ctx context.Context, job *river.Job[SendArgs]) error {
	a := job.Args
	body, err := Render(a.Template, a.Language, a.Data)
	if err != nil {
		return river.JobCancel(err) // a broken template will not fix itself by retrying
	}
	return w.Sender.Send(ctx, Message{To: a.To, Channel: a.Channel, Template: a.Template, Language: a.Language, Body: body})
}
