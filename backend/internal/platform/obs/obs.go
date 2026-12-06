// Package obs sets up structured logging and a small Prometheus-format
// metrics registry (no external dependency). OpenTelemetry export comes later;
// metric and log names already follow its conventions.
package obs

import (
	"fmt"
	"io"
	"log/slog"
	"net/http"
	"os"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"
)

// NewLogger returns a JSON logger (text in dev for readability) and installs it as default.
func NewLogger(env, service string) *slog.Logger {
	var h slog.Handler
	opts := &slog.HandlerOptions{Level: slog.LevelInfo}
	if env == "dev" {
		h = slog.NewTextHandler(os.Stdout, opts)
	} else {
		h = slog.NewJSONHandler(os.Stdout, opts)
	}
	l := slog.New(h).With("service", service, "env", env)
	slog.SetDefault(l)
	return l
}

// Metrics is a minimal counter + histogram registry rendered in Prometheus text format.
type Metrics struct {
	mu       sync.Mutex
	counters map[string]float64 // full series name -> value
	help     map[string]string
	hist     map[string]*histogram
}

var durationBuckets = []float64{0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5}

type histogram struct {
	counts []uint64
	sum    float64
	n      uint64
}

func NewMetrics() *Metrics {
	return &Metrics{counters: map[string]float64{}, help: map[string]string{}, hist: map[string]*histogram{}}
}

// Inc adds 1 to counter name with the given label pairs ("k", "v", ...).
func (m *Metrics) Inc(name, help string, labels ...string) {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.help[name] = help
	m.counters[series(name, labels)]++
}

// ObserveHTTP records one finished request.
func (m *Metrics) ObserveHTTP(method, route string, status int, d time.Duration) {
	m.Inc("http_requests_total", "HTTP requests by route and status.", "method", method, "route", route, "status", strconv.Itoa(status))
	m.mu.Lock()
	defer m.mu.Unlock()
	key := series("http_request_duration_seconds", []string{"method", method, "route", route})
	h := m.hist[key]
	if h == nil {
		h = &histogram{counts: make([]uint64, len(durationBuckets))}
		m.hist[key] = h
	}
	s := d.Seconds()
	for i, b := range durationBuckets {
		if s <= b {
			h.counts[i]++
		}
	}
	h.sum += s
	h.n++
}

func (m *Metrics) Handler() http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		var b strings.Builder
		m.write(&b)
		w.Header().Set("Content-Type", "text/plain; version=0.0.4; charset=utf-8")
		_, _ = io.WriteString(w, b.String())
	})
}

// write renders every series; strings.Builder writes cannot fail.
func (m *Metrics) write(w *strings.Builder) {
	m.mu.Lock()
	defer m.mu.Unlock()
	keys := make([]string, 0, len(m.counters))
	for k := range m.counters {
		keys = append(keys, k)
	}
	sort.Strings(keys)
	seen := map[string]bool{}
	for _, k := range keys {
		name := k
		if i := strings.IndexByte(k, '{'); i >= 0 {
			name = k[:i]
		}
		if !seen[name] {
			_, _ = fmt.Fprintf(w, "# HELP %s %s\n# TYPE %s counter\n", name, m.help[name], name)
			seen[name] = true
		}
		_, _ = fmt.Fprintf(w, "%s %s\n", k, strconv.FormatFloat(m.counters[k], 'f', -1, 64))
	}
	hk := make([]string, 0, len(m.hist))
	for k := range m.hist {
		hk = append(hk, k)
	}
	sort.Strings(hk)
	if len(hk) > 0 {
		_, _ = fmt.Fprint(w, "# HELP http_request_duration_seconds Request latency.\n# TYPE http_request_duration_seconds histogram\n")
	}
	for _, k := range hk {
		h := m.hist[k]
		labels := strings.TrimSuffix(strings.TrimPrefix(k, "http_request_duration_seconds{"), "}")
		for i, b := range durationBuckets {
			_, _ = fmt.Fprintf(w, "http_request_duration_seconds_bucket{%s,le=\"%g\"} %d\n", labels, b, h.counts[i])
		}
		_, _ = fmt.Fprintf(w, "http_request_duration_seconds_bucket{%s,le=\"+Inf\"} %d\n", labels, h.n)
		_, _ = fmt.Fprintf(w, "http_request_duration_seconds_sum{%s} %s\n", labels, strconv.FormatFloat(h.sum, 'f', -1, 64))
		_, _ = fmt.Fprintf(w, "http_request_duration_seconds_count{%s} %d\n", labels, h.n)
	}
}

func series(name string, labels []string) string {
	if len(labels) == 0 {
		return name
	}
	var b strings.Builder
	b.WriteString(name)
	b.WriteByte('{')
	for i := 0; i+1 < len(labels); i += 2 {
		if i > 0 {
			b.WriteByte(',')
		}
		b.WriteString(labels[i])
		b.WriteString(`="`)
		b.WriteString(strings.NewReplacer(`\`, `\`, `"`, `\"`, "\n", `\n`).Replace(labels[i+1]))
		b.WriteByte('"')
	}
	b.WriteByte('}')
	return b.String()
}
