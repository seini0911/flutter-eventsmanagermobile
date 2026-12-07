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
	counters map[string]float64 // series key -> value
	hist     map[string]*histogram
	help     map[string]string // metric name -> help text
	kind     map[string]string // metric name -> "counter" | "histogram"
}

// DurationBuckets suit request and job latencies (seconds).
var DurationBuckets = []float64{0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5, 10, 30}

type histogram struct {
	labels string // rendered label pairs without braces, may be empty
	counts []uint64
	sum    float64
	n      uint64
}

func NewMetrics() *Metrics {
	return &Metrics{counters: map[string]float64{}, hist: map[string]*histogram{}, help: map[string]string{}, kind: map[string]string{}}
}

// Inc adds 1 to counter name with the given label pairs ("k", "v", ...).
func (m *Metrics) Inc(name, help string, labels ...string) {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.help[name], m.kind[name] = help, "counter"
	m.counters[name+"{"+pairs(labels)+"}"]++
}

// Observe records one value (seconds) in histogram name, using DurationBuckets.
func (m *Metrics) Observe(name, help string, seconds float64, labels ...string) {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.help[name], m.kind[name] = help, "histogram"
	l := pairs(labels)
	key := name + "{" + l + "}"
	h := m.hist[key]
	if h == nil {
		h = &histogram{labels: l, counts: make([]uint64, len(DurationBuckets))}
		m.hist[key] = h
	}
	for i, b := range DurationBuckets {
		if seconds <= b {
			h.counts[i]++
		}
	}
	h.sum += seconds
	h.n++
}

// ObserveHTTP records one finished request.
func (m *Metrics) ObserveHTTP(method, route string, status int, d time.Duration) {
	m.Inc("http_requests_total", "HTTP requests by route and status.", "method", method, "route", route, "status", strconv.Itoa(status))
	m.Observe("http_request_duration_seconds", "Request latency.", d.Seconds(), "method", method, "route", route)
}

func (m *Metrics) Handler() http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		var b strings.Builder
		m.write(&b)
		w.Header().Set("Content-Type", "text/plain; version=0.0.4; charset=utf-8")
		_, _ = io.WriteString(w, b.String())
	})
}

// write renders every metric family, sorted by name; strings.Builder writes cannot fail.
func (m *Metrics) write(w *strings.Builder) {
	m.mu.Lock()
	defer m.mu.Unlock()
	names := make([]string, 0, len(m.help))
	for n := range m.help {
		names = append(names, n)
	}
	sort.Strings(names)
	for _, name := range names {
		_, _ = fmt.Fprintf(w, "# HELP %s %s\n# TYPE %s %s\n", name, m.help[name], name, m.kind[name])
		if m.kind[name] == "counter" {
			for _, k := range sortedKeys(m.counters, name) {
				_, _ = fmt.Fprintf(w, "%s %s\n", strings.TrimSuffix(k, "{}"), strconv.FormatFloat(m.counters[k], 'f', -1, 64))
			}
			continue
		}
		for _, k := range sortedKeys(m.hist, name) {
			h := m.hist[k]
			join := func(extra string) string {
				switch {
				case h.labels == "":
					return extra
				case extra == "":
					return h.labels
				}
				return h.labels + "," + extra
			}
			for i, b := range DurationBuckets {
				_, _ = fmt.Fprintf(w, "%s_bucket{%s} %d\n", name, join(`le="`+strconv.FormatFloat(b, 'g', -1, 64)+`"`), h.counts[i])
			}
			_, _ = fmt.Fprintf(w, "%s_bucket{%s} %d\n", name, join(`le="+Inf"`), h.n)
			_, _ = fmt.Fprintf(w, "%s_sum{%s} %s\n", name, join(""), strconv.FormatFloat(h.sum, 'f', -1, 64))
			_, _ = fmt.Fprintf(w, "%s_count{%s} %d\n", name, join(""), h.n)
		}
	}
}

// sortedKeys returns the series keys of metric name, sorted.
func sortedKeys[V any](m map[string]V, name string) []string {
	var keys []string
	for k := range m {
		if strings.HasPrefix(k, name+"{") {
			keys = append(keys, k)
		}
	}
	sort.Strings(keys)
	return keys
}

// Prometheus text format escaping for label values: backslash, quote, newline.
var escaper = strings.NewReplacer(`\`, `\\`, `"`, `\"`, "\n", `\n`)

// pairs renders label pairs as k1="v1",k2="v2".
func pairs(labels []string) string {
	var b strings.Builder
	for i := 0; i+1 < len(labels); i += 2 {
		if i > 0 {
			b.WriteByte(',')
		}
		b.WriteString(labels[i])
		b.WriteString(`="`)
		b.WriteString(escaper.Replace(labels[i+1]))
		b.WriteByte('"')
	}
	return b.String()
}
