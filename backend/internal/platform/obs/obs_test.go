package obs

import (
	"strings"
	"testing"
	"time"
)

func render(m *Metrics) string {
	var b strings.Builder
	m.write(&b)
	return b.String()
}

func TestCountersAndEscaping(t *testing.T) {
	m := NewMetrics()
	m.Inc("sign_ins_total", "Successful sign-ins.")
	m.Inc("sign_ins_total", "Successful sign-ins.")
	m.Inc("security_events_total", "Security events by type.", "type", `a"b\c`+"\n")
	out := render(m)
	for _, want := range []string{
		"# TYPE sign_ins_total counter\nsign_ins_total 2\n",
		`security_events_total{type="a\"b\\c\n"} 1`,
	} {
		if !strings.Contains(out, want) {
			t.Errorf("missing %q in\n%s", want, out)
		}
	}
}

func TestHistograms(t *testing.T) {
	m := NewMetrics()
	m.ObserveHTTP("GET", "/v1/me", 200, 30*time.Millisecond)
	m.ObserveHTTP("GET", "/v1/me", 500, 2*time.Second)
	m.Observe("job_duration_seconds", "Job run time.", 0.2, "kind", "send")
	out := render(m)
	for _, want := range []string{
		"# TYPE http_request_duration_seconds histogram\n",
		`http_request_duration_seconds_bucket{method="GET",route="/v1/me",le="0.05"} 1`,
		`http_request_duration_seconds_bucket{method="GET",route="/v1/me",le="+Inf"} 2`,
		`http_request_duration_seconds_count{method="GET",route="/v1/me"} 2`,
		`http_requests_total{method="GET",route="/v1/me",status="500"} 1`,
		"# TYPE job_duration_seconds histogram\n",
		`job_duration_seconds_bucket{kind="send",le="0.25"} 1`,
	} {
		if !strings.Contains(out, want) {
			t.Errorf("missing %q in\n%s", want, out)
		}
	}
	// Each family's HELP/TYPE appears exactly once.
	if strings.Count(out, "# TYPE http_request_duration_seconds") != 1 {
		t.Error("duplicate TYPE line")
	}
}
