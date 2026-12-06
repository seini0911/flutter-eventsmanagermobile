package workflow

import (
	"encoding/json"
	"errors"
	"strings"
	"testing"
	"time"
)

var t0 = time.Date(2027, 2, 1, 9, 0, 0, 0, time.UTC) // a Monday

// The example council circuit from the spec (7.2): agent → head of service →
// mayor only above 200 000 FCFA. An example only; councils define their own.
const councilJSON = `{
  "steps": [
    {"id": "agent", "name": "Domain agent", "approvers": {"roles": ["domain_agent"]}, "rule": "any",
     "deadline": {"hours": 48, "on_timeout": "escalate", "escalate_to": {"roles": ["head_of_service"]}}},
    {"id": "head", "name": "Head of service", "approvers": {"roles": ["head_of_service"]}, "rule": "any"},
    {"id": "mayor", "name": "Mayor", "approvers": {"roles": ["mayor"]}, "rule": "any",
     "when": {"field": "amount", "op": ">", "value": 200000}, "signature": "otp"}
  ]
}`

func council(t *testing.T) Definition {
	t.Helper()
	var d Definition
	dec := json.NewDecoder(strings.NewReader(councilJSON))
	dec.DisallowUnknownFields()
	if err := dec.Decode(&d); err != nil {
		t.Fatal(err)
	}
	if err := d.Validate(); err != nil {
		t.Fatal(err)
	}
	return d
}

var (
	agent = Actor{UserID: "u-agent", Roles: []string{"domain_agent"}}
	head  = Actor{UserID: "u-head", Roles: []string{"head_of_service"}}
	mayor = Actor{UserID: "u-mayor", Roles: []string{"mayor"}}
)

func types(ev []Event) string {
	var s []string
	for _, e := range ev {
		s = append(s, e.Type+":"+e.StepID)
	}
	return strings.Join(s, " ")
}

func mustAct(t *testing.T, d Definition, in *Instance, a Actor, step string, act Action, reason string, now time.Time) []Event {
	t.Helper()
	ev, err := Act(d, in, a, step, act, reason, "", now)
	if err != nil {
		t.Fatalf("%s %s on %s: %v", a.UserID, act, step, err)
	}
	return ev
}

func TestInstantBookingHasZeroSteps(t *testing.T) {
	in, ev := Start(Definition{}, nil, t0)
	if in.Status != Approved || types(ev) != "workflow_approved:" {
		t.Fatalf("status %s, events %s", in.Status, types(ev))
	}
}

func TestCouncilCircuitBelowThresholdSkipsMayor(t *testing.T) {
	d := council(t)
	in, ev := Start(d, map[string]any{"amount": 150000}, t0)
	if types(ev) != "step_skipped:mayor step_activated:agent" {
		t.Fatalf("start events: %s", types(ev))
	}
	if due := in.Steps["agent"].DueAt; due == nil || !due.Equal(t0.Add(48*time.Hour)) {
		t.Fatalf("agent deadline %v", due)
	}
	mustAct(t, d, in, agent, "agent", Approve, "", t0.Add(time.Hour))
	ev = mustAct(t, d, in, head, "head", Approve, "", t0.Add(2*time.Hour))
	if in.Status != Approved || types(ev) != "step_approved:head workflow_approved:" {
		t.Fatalf("status %s events %s", in.Status, types(ev))
	}
}

func TestCouncilCircuitAboveThresholdNeedsMayor(t *testing.T) {
	d := council(t)
	in, _ := Start(d, map[string]any{"amount": 250000}, t0)
	mustAct(t, d, in, agent, "agent", Approve, "", t0)
	ev := mustAct(t, d, in, head, "head", Approve, "", t0)
	if in.Status != Running || types(ev) != "step_approved:head step_activated:mayor" {
		t.Fatalf("status %s events %s", in.Status, types(ev))
	}
	mustAct(t, d, in, mayor, "mayor", Approve, "", t0)
	if in.Status != Approved {
		t.Fatalf("status %s", in.Status)
	}
}

func TestOnlyEligibleApproversCanAct(t *testing.T) {
	d := council(t)
	in, _ := Start(d, nil, t0)
	if _, err := Act(d, in, mayor, "agent", Approve, "", "", t0); !errors.Is(err, ErrNotEligible) {
		t.Fatalf("mayor approved the agent step: %v", err)
	}
	if _, err := Act(d, in, head, "head", Approve, "", "", t0); !errors.Is(err, ErrUnknownStep) {
		t.Fatalf("a future step was approved early: %v", err)
	}
}

func TestRejectNeedsAReasonAndEndsTheWorkflow(t *testing.T) {
	d := council(t)
	in, _ := Start(d, nil, t0)
	if _, err := Act(d, in, agent, "agent", Reject, "", "", t0); !errors.Is(err, ErrReasonMissing) {
		t.Fatalf("reject without reason: %v", err)
	}
	ev := mustAct(t, d, in, agent, "agent", Reject, "Hall under maintenance", t0)
	if in.Status != Rejected || !strings.Contains(types(ev), "workflow_rejected") {
		t.Fatalf("status %s events %s", in.Status, types(ev))
	}
	if _, err := Act(d, in, agent, "agent", Approve, "", "", t0); !errors.Is(err, ErrNotRunning) {
		t.Fatalf("acted on a finished workflow: %v", err)
	}
}

func TestDeadlineEscalatesToAnotherRole(t *testing.T) {
	d := council(t)
	in, _ := Start(d, nil, t0)
	if ev := Tick(d, in, t0.Add(47*time.Hour)); len(ev) != 0 {
		t.Fatalf("early tick: %s", types(ev))
	}
	ev := Tick(d, in, t0.Add(48*time.Hour))
	if types(ev) != "escalated:agent" {
		t.Fatalf("events %s", types(ev))
	}
	if again := Tick(d, in, t0.Add(49*time.Hour)); len(again) != 0 {
		t.Fatalf("tick is not idempotent: %s", types(again))
	}
	// After escalation the head of service may decide the agent step.
	mustAct(t, d, in, head, "agent", Approve, "", t0.Add(50*time.Hour))
	if in.Steps["agent"].Status != StepApproved {
		t.Fatal("escalated step not approved")
	}
}

func TestRequestInfoPausesTheClock(t *testing.T) {
	d := council(t)
	in, _ := Start(d, nil, t0)
	mustAct(t, d, in, agent, "agent", RequestInfo, "Please upload the association statutes", t0.Add(10*time.Hour))
	if ev := Tick(d, in, t0.Add(100*time.Hour)); len(ev) != 0 {
		t.Fatalf("deadline ran while paused: %s", types(ev))
	}
	if _, err := Act(d, in, agent, "agent", ProvideInfo, "", "", t0); !errors.Is(err, ErrNotRunning) {
		t.Fatal("only the requester can provide information")
	}
	// The requester answers 24 h later: the 48 h deadline moves by 24 h.
	mustAct(t, d, in, Actor{UserID: "u-req", IsRequester: true}, "", ProvideInfo, "", t0.Add(34*time.Hour))
	if due := in.Steps["agent"].DueAt; !due.Equal(t0.Add(72 * time.Hour)) {
		t.Fatalf("deadline %v, want %v", due, t0.Add(72*time.Hour))
	}
}

func TestParallelBranchesJoin(t *testing.T) {
	d := Definition{Steps: []Step{
		{ID: "finance", Approvers: Approvers{Roles: []string{"finance"}}, Rule: RuleAny, ParallelGroup: "checks"},
		{ID: "technical", Approvers: Approvers{Roles: []string{"technical"}}, Rule: RuleAny, ParallelGroup: "checks"},
		{ID: "director", Approvers: Approvers{Roles: []string{"director"}}, Rule: RuleAny},
	}}
	if err := d.Validate(); err != nil {
		t.Fatal(err)
	}
	in, ev := Start(d, nil, t0)
	if types(ev) != "step_activated:finance step_activated:technical" {
		t.Fatalf("start %s", types(ev))
	}
	ev = mustAct(t, d, in, Actor{UserID: "f", Roles: []string{"finance"}}, "finance", Approve, "", t0)
	if types(ev) != "step_approved:finance" {
		t.Fatalf("joined too early: %s", types(ev))
	}
	ev = mustAct(t, d, in, Actor{UserID: "x", Roles: []string{"technical"}}, "technical", Approve, "", t0)
	if types(ev) != "step_approved:technical step_activated:director" {
		t.Fatalf("join: %s", types(ev))
	}
}

func TestNOfMAndAllRules(t *testing.T) {
	d := Definition{Steps: []Step{
		{ID: "committee", Approvers: Approvers{Users: []string{"a", "b", "c"}}, Rule: RuleNOfM, N: 2},
		{ID: "signoff", Approvers: Approvers{Roles: []string{"mayor", "treasurer"}}, Rule: RuleAll},
	}}
	if err := d.Validate(); err != nil {
		t.Fatal(err)
	}
	in, _ := Start(d, nil, t0)
	mustAct(t, d, in, Actor{UserID: "a"}, "committee", Approve, "", t0)
	if _, err := Act(d, in, Actor{UserID: "a"}, "committee", Approve, "", "", t0); !errors.Is(err, ErrAlreadyActed) {
		t.Fatalf("double vote counted: %v", err)
	}
	if in.Steps["committee"].Status != StepActive {
		t.Fatal("1 of 3 should not be enough")
	}
	mustAct(t, d, in, Actor{UserID: "c"}, "committee", Approve, "", t0)
	mustAct(t, d, in, Actor{UserID: "m", Roles: []string{"mayor"}}, "signoff", Approve, "", t0)
	if in.Status == Approved {
		t.Fatal("all rule approved without the treasurer")
	}
	mustAct(t, d, in, Actor{UserID: "t", Roles: []string{"treasurer"}}, "signoff", Approve, "", t0)
	if in.Status != Approved {
		t.Fatalf("status %s", in.Status)
	}
}

func TestAutoApproveAndAutoReject(t *testing.T) {
	for rule, want := range map[TimeoutRule]Status{TimeoutApprove: Approved, TimeoutReject: Rejected} {
		d := Definition{Steps: []Step{{ID: "s", Approvers: Approvers{Roles: []string{"r"}}, Rule: RuleAny,
			Deadline: &Deadline{Hours: 24, OnTimeout: rule}}}}
		in, _ := Start(d, nil, t0)
		Tick(d, in, t0.Add(24*time.Hour))
		if in.Status != want {
			t.Errorf("%s: status %s, want %s", rule, in.Status, want)
		}
	}
}

func TestWorkingDaysSkipWeekendsAndHolidays(t *testing.T) {
	d := Definition{Holidays: []string{"2027-02-11"}} // Youth Day (Thursday)
	friday := time.Date(2027, 2, 5, 15, 0, 0, 0, time.UTC)
	due := d.dueAt(&Deadline{WorkingDays: 1}, friday)
	if want := time.Date(2027, 2, 8, 15, 0, 0, 0, time.UTC); !due.Equal(want) {
		t.Fatalf("Friday + 1 working day = %v, want Monday %v", due, want)
	}
	wed := time.Date(2027, 2, 10, 9, 0, 0, 0, time.UTC)
	due = d.dueAt(&Deadline{WorkingDays: 1}, wed)
	if want := time.Date(2027, 2, 12, 9, 0, 0, 0, time.UTC); !due.Equal(want) {
		t.Fatalf("Wednesday + 1 working day over a holiday = %v, want Friday %v", due, want)
	}
}

func TestConditions(t *testing.T) {
	late := Condition{Any: []Condition{
		{Field: "end_time", Op: ">", Value: "22:00"},
		{Field: "guests", Op: ">", Value: 300.0},
	}}
	cases := []struct {
		facts map[string]any
		want  bool
	}{
		{map[string]any{"end_time": "23:30", "guests": 50}, true},
		{map[string]any{"end_time": "21:00", "guests": 350}, true},
		{map[string]any{"end_time": "21:00", "guests": 120}, false},
		{map[string]any{}, false},
	}
	for _, c := range cases {
		if got := late.Eval(c.facts); got != c.want {
			t.Errorf("late%v = %v, want %v", c.facts, got, c.want)
		}
	}
	company := Condition{All: []Condition{
		{Field: "requester_type", Op: "in", Value: []any{"company", "association"}},
		{Field: "resident", Op: "==", Value: false},
	}}
	if !company.Eval(map[string]any{"requester_type": "company", "resident": false}) {
		t.Error("in/all failed")
	}
	if company.Eval(map[string]any{"requester_type": "person", "resident": false}) {
		t.Error("in matched a value outside the list")
	}
	// A string can never be "greater" than a number: no surprise approvals.
	if (Condition{Field: "amount", Op: ">", Value: 200000.0}).Eval(map[string]any{"amount": "999999"}) {
		t.Error("string compared to a number")
	}
}

func TestValidateReportsEveryProblem(t *testing.T) {
	d := Definition{
		Holidays: []string{"11/02/2027"},
		Steps: []Step{
			{ID: "a", Rule: "most"},
			{ID: "a", Approvers: Approvers{Users: []string{"x"}}, Rule: RuleNOfM, N: 3},
			{ID: "b", Approvers: Approvers{Roles: []string{"r"}}, Rule: RuleAny, ParallelGroup: "g"},
			{ID: "c", Approvers: Approvers{Roles: []string{"r"}}, Rule: RuleAny},
			{ID: "d", Approvers: Approvers{Roles: []string{"r"}}, Rule: RuleAny, ParallelGroup: "g",
				Deadline: &Deadline{OnTimeout: TimeoutEscalate}, When: &Condition{Field: "x", Op: "~"}},
		},
	}
	err := d.Validate()
	if err == nil {
		t.Fatal("expected errors")
	}
	for _, want := range []string{"at least one approver", "rule must be", "duplicate id", "n (3) is more",
		"contiguous", "exactly one of hours", "escalate needs", "unknown operator", "YYYY-MM-DD"} {
		if !strings.Contains(err.Error(), want) {
			t.Errorf("missing %q in:\n%v", want, err)
		}
	}
}

func TestSimulate(t *testing.T) {
	d := council(t)
	sim := Simulate(d, map[string]any{"amount": 150000}, t0)
	if len(sim) != 3 || !sim[0].Runs || !sim[1].Runs || sim[2].Runs {
		t.Fatalf("simulation %+v", sim)
	}
}

// The instance must survive a JSON round trip (it is stored with the request).
func TestInstanceJSONRoundTrip(t *testing.T) {
	d := council(t)
	in, _ := Start(d, map[string]any{"amount": 250000}, t0)
	mustAct(t, d, in, agent, "agent", Approve, "", t0)
	raw, _ := json.Marshal(in)
	var back Instance
	if err := json.Unmarshal(raw, &back); err != nil {
		t.Fatal(err)
	}
	mustAct(t, d, &back, head, "head", Approve, "", t0)
	if back.Steps["mayor"].Status != StepActive {
		t.Fatalf("after round trip: %+v", back.Steps["mayor"])
	}
}
