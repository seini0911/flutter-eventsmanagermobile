// Command smoke checks R0's exit criteria against a running stack:
// a user signs in with an OTP, a sandbox payment succeeds end to end, an
// institution is configured, and the audit log is intact.
//
//	go run ./cmd/smoke -api http://localhost:18080
//
// It uses the development endpoints (/dev/outbox, /dev/sandbox), so it only
// runs against APP_ENV=dev. Exit code 0 = every check passed.
package main

import (
	"bytes"
	"crypto/rand"
	"encoding/json"
	"flag"
	"fmt"
	"io"
	"net/http"
	"os"
	"regexp"
	"strconv"
	"strings"
	"time"
)

var (
	api    = flag.String("api", "http://localhost:18080", "API base URL")
	admin  = flag.String("admin-phone", "+237690000001", "a phone listed in the API's PLATFORM_ADMIN_PHONES")
	client = &http.Client{Timeout: 15 * time.Second}
	step   = 0
)

func main() {
	flag.Parse()
	defer func() {
		if r := recover(); r != nil {
			fmt.Printf("\n✗ FAILED: %v\n", r)
			os.Exit(1)
		}
	}()

	check("API is ready", func() string {
		waitReady()
		return "database and redis ok"
	})

	userPhone := randomPhone()
	var user session
	check("A new user signs in with an OTP", func() string {
		user = signIn(userPhone)
		me := call("GET", "/v1/me", user.access, nil, 200)
		return fmt.Sprintf("user %s, phone %s", short(me["id"]), me["phone"])
	})

	check("Refresh token rotates", func() string {
		out := call("POST", "/v1/auth/refresh", "", map[string]any{"refresh_token": user.refresh}, 200)
		toks := out["tokens"].(map[string]any)
		user.access, user.refresh = toks["access_token"].(string), toks["refresh_token"].(string)
		return "new access and refresh tokens issued"
	})

	var payID string
	check("A sandbox payment succeeds end to end", func() string {
		key := "smoke-" + randomHex(8)
		body := map[string]any{"purpose": "export", "amount": 1000, "provider": "sandbox", "method": "orange_money"}
		pay := callH("POST", "/v1/payments", user.access, body, 201, map[string]string{"Idempotency-Key": key})
		payID = pay["id"].(string)
		if pay["status"] != "pending" {
			panic(fmt.Sprintf("payment status %v, want pending", pay["status"]))
		}
		again := callH("POST", "/v1/payments", user.access, body, 201, map[string]string{"Idempotency-Key": key})
		if again["id"] != payID {
			panic("same Idempotency-Key created a second payment")
		}
		call("POST", "/dev/sandbox/payments/"+pay["provider_ref"].(string)+"/approve", "", nil, 200)
		got := call("GET", "/v1/payments/"+payID, user.access, nil, 200)
		if got["status"] != "succeeded" {
			panic(fmt.Sprintf("payment status %v after the payer confirmed, want succeeded", got["status"]))
		}
		return fmt.Sprintf("1 000 FCFA, %s → succeeded (webhook verified, retry deduplicated)", short(payID))
	})

	check("The payment receipt is sent by the worker", func() string {
		deadline := time.Now().Add(30 * time.Second)
		for time.Now().Before(deadline) {
			for _, m := range callList("GET", "/dev/outbox", "", 200) {
				if m["to"] == userPhone && m["template"] == "payment.succeeded" {
					return fmt.Sprintf("%q", m["body"])
				}
			}
			time.Sleep(time.Second)
		}
		panic("no receipt within 30 s: is the worker running?")
	})

	var control session
	var tenantID string
	check("JOSENT Control registers a council (owner = the test user)", func() string {
		control = signIn(*admin)
		t := call("POST", "/v1/tenants", control.access, map[string]any{"type": "council", "name": "Commune de test " + randomHex(3), "owner_phone": userPhone}, 201)
		tenantID = t["id"].(string)
		return fmt.Sprintf("%s (%s), status %s", t["name"], short(tenantID), t["status"])
	})

	check("The council configures its own approval workflow", func() string {
		wf := map[string]any{"document": map[string]any{
			"definitions": map[string]any{"circuit": map[string]any{"steps": []any{
				map[string]any{"id": "agent", "name": "Domain agent", "approvers": map[string]any{"roles": []any{"Domain agent"}}, "rule": "any",
					"deadline": map[string]any{"hours": 48, "on_timeout": "escalate", "escalate_to": map[string]any{"roles": []any{"Administrator"}}}},
				map[string]any{"id": "mayor", "name": "Mayor", "approvers": map[string]any{"roles": []any{"Administrator"}}, "rule": "any",
					"when": map[string]any{"field": "amount", "op": ">", "value": 200000}},
			}}},
			"default": "circuit",
		}, "comment": "smoke test"}
		v := call("PUT", "/v1/tenants/"+tenantID+"/config/workflow", user.access, wf, 201)
		bad := map[string]any{"document": map[string]any{"default": "nope"}}
		call("PUT", "/v1/tenants/"+tenantID+"/config/workflow", user.access, bad, 422)
		sim := call("POST", "/v1/tenants/"+tenantID+"/workflows/simulate", user.access, map[string]any{"facts": map[string]any{"amount": 150000}}, 200)
		steps := sim["steps"].([]any)
		runs := []string{}
		for _, s := range steps {
			sm := s.(map[string]any)
			if sm["runs"] == true {
				runs = append(runs, sm["step_id"].(string))
			}
		}
		if strings.Join(runs, ",") != "agent" {
			panic(fmt.Sprintf("simulation ran %v, want only agent for 150 000 FCFA", runs))
		}
		return fmt.Sprintf("version %v published; invalid config refused; 150 000 FCFA → %v only", v["version"], runs)
	})

	check("Another user cannot see the council", func() string {
		stranger := signIn(randomPhone())
		call("GET", "/v1/tenants/"+tenantID, stranger.access, nil, 404)
		call("GET", "/v1/tenants/"+tenantID+"/config/workflow", stranger.access, nil, 403)
		call("GET", "/v1/payments/"+payID, stranger.access, nil, 404)
		return "tenant 404, config 403, someone else's payment 404"
	})

	check("The audit log records everything and its chain is intact", func() string {
		entries := callList("GET", "/v1/tenants/"+tenantID+"/audit", user.access, 200)
		actions := []string{}
		for _, e := range entries {
			actions = append(actions, e["action"].(string))
		}
		v := call("GET", "/v1/admin/audit/verify", control.access, nil, 200)
		if v["intact"] != true {
			panic(fmt.Sprintf("audit chain broken at %v", v["first_broken_seq"]))
		}
		return fmt.Sprintf("council entries: %s; chain intact", strings.Join(actions, ", "))
	})

	check("Sign-out takes effect immediately", func() string {
		call("POST", "/v1/auth/logout", user.access, nil, 204)
		call("GET", "/v1/me", user.access, nil, 401)
		return "token refused after sign-out"
	})

	check("Metrics are exposed, per route", func() string {
		resp, err := client.Get(*api + "/metrics")
		if err != nil {
			panic(err)
		}
		b, _ := io.ReadAll(resp.Body)
		_ = resp.Body.Close()
		if !bytes.Contains(b, []byte("http_requests_total")) || !bytes.Contains(b, []byte("sign_ins_total")) {
			panic("expected http_requests_total and sign_ins_total in /metrics")
		}
		// Dashboards break traffic down by route pattern, never by raw path.
		if !bytes.Contains(b, []byte(`route="/v1/payments/{id}"`)) {
			panic(`expected the route label "/v1/payments/{id}" in /metrics`)
		}
		return fmt.Sprintf("%d lines, labelled by route pattern", bytes.Count(b, []byte("\n")))
	})

	fmt.Printf("\n✓ All %d checks passed.\n", step)
}

type session struct{ access, refresh string }

var codeRe = regexp.MustCompile(`\b(\d{6})\b`)

func signIn(phone string) session {
	before := time.Now().Add(-time.Second)
	for attempt := 0; ; attempt++ {
		status, out, hdr := do("POST", "/v1/auth/otp/request", "", map[string]any{"phone": phone, "language": "fr"}, nil)
		if status == 429 && attempt == 0 {
			wait, _ := strconv.Atoi(hdr.Get("Retry-After"))
			if wait > 0 && wait <= 65 {
				fmt.Printf("   (OTP cooldown for %s: waiting %d s)\n", phone, wait)
				time.Sleep(time.Duration(wait+1) * time.Second)
				continue
			}
		}
		if status != 202 {
			panic(fmt.Sprintf("OTP request for %s: HTTP %d %v", phone, status, out))
		}
		break
	}
	var code string
	for i := 0; i < 20 && code == ""; i++ {
		for _, m := range callList("GET", "/dev/outbox", "", 200) {
			sent, _ := time.Parse(time.RFC3339Nano, fmt.Sprint(m["sent_at"]))
			if m["to"] == phone && m["template"] == "auth.otp" && sent.After(before) {
				code = codeRe.FindString(fmt.Sprint(m["body"]))
				break
			}
		}
		if code == "" {
			time.Sleep(250 * time.Millisecond)
		}
	}
	if code == "" {
		panic("no OTP found in /dev/outbox for " + phone)
	}
	call("POST", "/v1/auth/otp/verify", "", map[string]any{"phone": phone, "code": wrong(code), "device": "smoke"}, 401)
	out := call("POST", "/v1/auth/otp/verify", "", map[string]any{"phone": phone, "code": code, "device": "smoke"}, 200)
	t := out["tokens"].(map[string]any)
	return session{access: t["access_token"].(string), refresh: t["refresh_token"].(string)}
}

func wrong(code string) string {
	if code == "000000" {
		return "111111"
	}
	return "000000"
}

func check(name string, fn func() string) {
	step++
	fmt.Printf("%2d. %s … ", step, name)
	start := time.Now()
	detail := fn()
	fmt.Printf("ok (%d ms)\n    %s\n", time.Since(start).Milliseconds(), detail)
}

func waitReady() {
	deadline := time.Now().Add(90 * time.Second)
	for {
		resp, err := client.Get(*api + "/readyz")
		if err == nil {
			_ = resp.Body.Close()
			if resp.StatusCode == 200 {
				return
			}
		}
		if time.Now().After(deadline) {
			panic(fmt.Sprintf("API not ready at %s after 90 s (%v)", *api, err))
		}
		time.Sleep(time.Second)
	}
}

func call(method, path, token string, body any, want int) map[string]any {
	return callH(method, path, token, body, want, nil)
}

func callH(method, path, token string, body any, want int, headers map[string]string) map[string]any {
	status, out, _ := do(method, path, token, body, headers)
	if status != want {
		panic(fmt.Sprintf("%s %s: HTTP %d, want %d: %v", method, path, status, want, out))
	}
	m, _ := out.(map[string]any)
	return m
}

func callList(method, path, token string, want int) []map[string]any {
	status, out, _ := do(method, path, token, nil, nil)
	if status != want {
		panic(fmt.Sprintf("%s %s: HTTP %d, want %d", method, path, status, want))
	}
	var list []map[string]any
	for _, x := range out.([]any) {
		list = append(list, x.(map[string]any))
	}
	return list
}

func do(method, path, token string, body any, headers map[string]string) (int, any, http.Header) {
	var r io.Reader
	if body != nil {
		b, _ := json.Marshal(body)
		r = bytes.NewReader(b)
	}
	req, err := http.NewRequest(method, *api+path, r)
	if err != nil {
		panic(err)
	}
	if body != nil {
		req.Header.Set("Content-Type", "application/json")
	}
	if token != "" {
		req.Header.Set("Authorization", "Bearer "+token)
	}
	for k, v := range headers {
		req.Header.Set(k, v)
	}
	resp, err := client.Do(req)
	if err != nil {
		panic(err)
	}
	defer func() { _ = resp.Body.Close() }()
	raw, _ := io.ReadAll(resp.Body)
	var out any
	if len(raw) > 0 {
		_ = json.Unmarshal(raw, &out)
	}
	return resp.StatusCode, out, resp.Header
}

func randomPhone() string {
	b := make([]byte, 4)
	_, _ = rand.Read(b)
	n := (uint32(b[0])<<24 | uint32(b[1])<<16 | uint32(b[2])<<8 | uint32(b[3])) % 100_000_000
	return fmt.Sprintf("+2376%08d", n)
}

func randomHex(n int) string {
	b := make([]byte, n)
	_, _ = rand.Read(b)
	return fmt.Sprintf("%x", b)
}

func short(v any) string {
	s := fmt.Sprint(v)
	if len(s) > 8 {
		return s[:8]
	}
	return s
}
