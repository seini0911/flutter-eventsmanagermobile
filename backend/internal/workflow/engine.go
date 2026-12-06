package workflow

import (
	"errors"
	"fmt"
	"slices"
	"time"
)

type Status string

const (
	Running     Status = "running"
	WaitingInfo Status = "waiting_info" // an approver asked for more information; deadlines pause
	Approved    Status = "approved"
	Rejected    Status = "rejected"
)

type StepStatus string

const (
	StepPending  StepStatus = "pending"
	StepActive   StepStatus = "active"
	StepApproved StepStatus = "approved"
	StepRejected StepStatus = "rejected"
	StepSkipped  StepStatus = "skipped"
)

// Instance is the state of one request going through a workflow. It is plain
// data: the caller stores it (as JSON) next to the request.
type Instance struct {
	Status Status                `json:"status"`
	Stage  int                   `json:"stage"`
	Steps  map[string]*StepState `json:"steps"`
	// PausedAt is set while waiting for information.
	PausedAt *time.Time `json:"paused_at,omitempty"`
	InfoStep string     `json:"info_step,omitempty"`
}

type StepState struct {
	Status    StepStatus `json:"status"`
	Decisions []Decision `json:"decisions,omitempty"`
	DueAt     *time.Time `json:"due_at,omitempty"`
	// Approvers replaces the definition's approvers after escalation or reassignment.
	Approvers *Approvers `json:"approvers,omitempty"`
	Reminded  bool       `json:"reminded,omitempty"`
	Escalated bool       `json:"escalated,omitempty"`
}

type Decision struct {
	UserID string    `json:"user_id"`
	Role   string    `json:"role,omitempty"` // the role the user acted under
	Action Action    `json:"action"`
	Reason string    `json:"reason,omitempty"`
	At     time.Time `json:"at"`
}

type Action string

const (
	Approve     Action = "approve"
	Reject      Action = "reject"
	RequestInfo Action = "request_info"
	ProvideInfo Action = "provide_info" // by the requester
	Reassign    Action = "reassign"
)

// Actor is the person acting, with the roles they hold for this request's scope.
type Actor struct {
	UserID string
	Roles  []string
	// IsRequester marks the person who made the request (for provide_info).
	IsRequester bool
}

// Event tells the caller what happened, so it can notify, schedule and audit.
type Event struct {
	Type   string     `json:"type"` // step_activated, step_approved, step_rejected, step_skipped, info_requested, info_provided, reminder_due, escalated, reassigned, auto_approved, auto_rejected, workflow_approved, workflow_rejected
	StepID string     `json:"step_id,omitempty"`
	DueAt  *time.Time `json:"due_at,omitempty"`
	Detail string     `json:"detail,omitempty"`
}

var (
	ErrNotRunning    = errors.New("the workflow is not waiting for this action")
	ErrNotEligible   = errors.New("you are not an approver for this step")
	ErrAlreadyActed  = errors.New("you have already decided on this step")
	ErrReasonMissing = errors.New("a reason is required")
	ErrUnknownStep   = errors.New("unknown or inactive step")
)

// Start creates the instance and activates the first stage. Steps whose
// condition does not hold for facts are skipped. Zero steps = instant approval.
func Start(d Definition, facts map[string]any, now time.Time) (*Instance, []Event) {
	in := &Instance{Status: Running, Steps: map[string]*StepState{}}
	var ev []Event
	for _, s := range d.Steps {
		st := &StepState{Status: StepPending}
		if s.When != nil && !s.When.Eval(facts) {
			st.Status = StepSkipped
			ev = append(ev, Event{Type: "step_skipped", StepID: s.ID, Detail: "condition not met"})
		}
		in.Steps[s.ID] = st
	}
	in.Stage = -1
	return in, append(ev, advance(d, in, now)...)
}

// advance moves to the next stage that has at least one non-skipped step.
func advance(d Definition, in *Instance, now time.Time) []Event {
	stages := d.stages()
	for in.Stage+1 < len(stages) {
		in.Stage++
		var ev []Event
		for _, s := range stages[in.Stage] {
			st := in.Steps[s.ID]
			if st.Status != StepPending {
				continue
			}
			st.Status = StepActive
			st.DueAt = d.dueAt(s.Deadline, now)
			ev = append(ev, Event{Type: "step_activated", StepID: s.ID, DueAt: st.DueAt})
		}
		if len(ev) > 0 {
			return ev
		}
	}
	in.Status = Approved
	return []Event{{Type: "workflow_approved"}}
}

// Act applies one action by actor on step stepID.
func Act(d Definition, in *Instance, actor Actor, stepID string, action Action, reason, reassignTo string, now time.Time) ([]Event, error) {
	if action == ProvideInfo {
		if in.Status != WaitingInfo || !actor.IsRequester {
			return nil, ErrNotRunning
		}
		// Resume: push active deadlines forward by the time spent waiting.
		paused := now.Sub(*in.PausedAt)
		for _, st := range in.Steps {
			if st.Status == StepActive && st.DueAt != nil {
				t := st.DueAt.Add(paused)
				st.DueAt = &t
			}
		}
		in.Status, in.PausedAt = Running, nil
		ev := Event{Type: "info_provided", StepID: in.InfoStep}
		in.InfoStep = ""
		return []Event{ev}, nil
	}
	if in.Status != Running {
		return nil, ErrNotRunning
	}
	s, ok := d.step(stepID)
	st := in.Steps[stepID]
	if !ok || st == nil || st.Status != StepActive {
		return nil, ErrUnknownStep
	}
	approvers := s.Approvers
	if st.Approvers != nil {
		approvers = *st.Approvers
	}
	role, eligible := eligibleAs(approvers, actor)
	if !eligible {
		return nil, ErrNotEligible
	}
	if action == Approve && slices.ContainsFunc(st.Decisions, func(x Decision) bool { return x.UserID == actor.UserID && x.Action == Approve }) {
		return nil, ErrAlreadyActed
	}
	dec := Decision{UserID: actor.UserID, Role: role, Action: action, Reason: reason, At: now}

	switch action {
	case Reject:
		if reason == "" {
			return nil, ErrReasonMissing
		}
		st.Decisions = append(st.Decisions, dec)
		st.Status = StepRejected
		in.Status = Rejected
		return []Event{{Type: "step_rejected", StepID: s.ID, Detail: reason}, {Type: "workflow_rejected", Detail: reason}}, nil
	case RequestInfo:
		if reason == "" {
			return nil, ErrReasonMissing
		}
		st.Decisions = append(st.Decisions, dec)
		in.Status, in.PausedAt, in.InfoStep = WaitingInfo, &now, s.ID
		return []Event{{Type: "info_requested", StepID: s.ID, Detail: reason}}, nil
	case Reassign:
		if reassignTo == "" {
			return nil, errors.New("reassign needs a user")
		}
		st.Decisions = append(st.Decisions, dec)
		st.Approvers = &Approvers{Users: []string{reassignTo}}
		return []Event{{Type: "reassigned", StepID: s.ID, Detail: reassignTo}}, nil
	case Approve:
		st.Decisions = append(st.Decisions, dec)
		if !satisfied(s, approvers, st) {
			return nil, nil // waiting for more approvals on this step
		}
		st.Status = StepApproved
		ev := []Event{{Type: "step_approved", StepID: s.ID}}
		return append(ev, finishStage(d, in, now)...), nil
	}
	return nil, fmt.Errorf("unknown action %q", action)
}

func finishStage(d Definition, in *Instance, now time.Time) []Event {
	for _, s := range d.stages()[in.Stage] {
		if in.Steps[s.ID].Status == StepActive {
			return nil // a parallel branch is still open
		}
	}
	return advance(d, in, now)
}

// eligibleAs reports whether actor may act, and under which role ("" for a named user).
func eligibleAs(a Approvers, actor Actor) (string, bool) {
	if slices.Contains(a.Users, actor.UserID) {
		return "", true
	}
	for _, r := range a.Roles {
		if slices.Contains(actor.Roles, r) {
			return r, true
		}
	}
	return "", false
}

func satisfied(s Step, a Approvers, st *StepState) bool {
	var approvals []Decision
	for _, d := range st.Decisions {
		if d.Action == Approve {
			approvals = append(approvals, d)
		}
	}
	switch s.Rule {
	case RuleAll:
		for _, r := range a.Roles {
			if !slices.ContainsFunc(approvals, func(d Decision) bool { return d.Role == r }) {
				return false
			}
		}
		for _, u := range a.Users {
			if !slices.ContainsFunc(approvals, func(d Decision) bool { return d.UserID == u }) {
				return false
			}
		}
		return true
	case RuleNOfM:
		return len(approvals) >= s.N
	default:
		return len(approvals) >= 1
	}
}

// Tick applies deadlines that have passed at now. Call it from a scheduled job
// at each due time (and safely at any other time: it is idempotent).
func Tick(d Definition, in *Instance, now time.Time) []Event {
	if in.Status != Running {
		return nil // finished, or paused while waiting for information
	}
	var ev []Event
	for _, s := range d.stages()[in.Stage] {
		st := in.Steps[s.ID]
		if st.Status != StepActive || st.DueAt == nil || now.Before(*st.DueAt) || s.Deadline == nil {
			continue
		}
		switch s.Deadline.OnTimeout {
		case TimeoutRemind:
			if !st.Reminded {
				st.Reminded = true
				ev = append(ev, Event{Type: "reminder_due", StepID: s.ID})
			}
		case TimeoutEscalate:
			if !st.Escalated {
				st.Approvers, st.Escalated = s.Deadline.EscalateTo, true
				next := d.dueAt(s.Deadline, now)
				st.DueAt = next
				ev = append(ev, Event{Type: "escalated", StepID: s.ID, DueAt: next})
			}
		case TimeoutApprove:
			st.Status = StepApproved
			ev = append(ev, Event{Type: "auto_approved", StepID: s.ID})
		case TimeoutReject:
			st.Status = StepRejected
			in.Status = Rejected
			return append(ev, Event{Type: "auto_rejected", StepID: s.ID}, Event{Type: "workflow_rejected", Detail: "deadline passed"})
		}
	}
	if in.Status == Running {
		ev = append(ev, finishStage(d, in, now)...)
	}
	return ev
}

// SimulatedStep is one line of a simulation result.
type SimulatedStep struct {
	StepID   string     `json:"step_id"`
	Name     string     `json:"name"`
	Stage    int        `json:"stage"`
	Runs     bool       `json:"runs"`
	Approver Approvers  `json:"approvers"`
	Rule     Rule       `json:"rule"`
	DueAt    *time.Time `json:"due_at,omitempty"`
}

// Simulate shows which steps a request with these facts would go through,
// so an admin can test a workflow before publishing it.
func Simulate(d Definition, facts map[string]any, now time.Time) []SimulatedStep {
	out := []SimulatedStep{}
	stage := 0
	for _, group := range d.stages() {
		stageRuns := false
		for _, s := range group {
			runs := s.When == nil || s.When.Eval(facts)
			stageRuns = stageRuns || runs
			sim := SimulatedStep{StepID: s.ID, Name: s.Name, Stage: stage, Runs: runs, Approver: s.Approvers, Rule: s.Rule}
			if runs {
				sim.DueAt = d.dueAt(s.Deadline, now)
			}
			out = append(out, sim)
		}
		if stageRuns {
			stage++
		}
	}
	return out
}
