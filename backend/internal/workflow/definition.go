// Package workflow is the generic approval engine. No institution's rules are
// written in code: a Definition (stored as configuration) lists the steps, and
// the engine runs any definition. See docs/spec/02-configuration.md.
//
// The engine is pure: it takes the definition, the request's facts, the
// current instance state and the time, and returns the new state plus events.
// Storage, notifications and scheduling are the caller's job.
package workflow

import (
	"errors"
	"fmt"
	"slices"
	"time"
)

type Definition struct {
	Steps []Step `json:"steps"`
	// Holidays (YYYY-MM-DD) are skipped when counting working days.
	Holidays []string `json:"holidays,omitempty"`
}

type Step struct {
	ID   string `json:"id"`
	Name string `json:"name"`
	// ParallelGroup: consecutive steps with the same non-empty group run at the
	// same time; the workflow continues when all of them are approved.
	ParallelGroup string     `json:"parallel_group,omitempty"`
	Approvers     Approvers  `json:"approvers"`
	Rule          Rule       `json:"rule"`
	N             int        `json:"n,omitempty"` // for RuleNOfM
	When          *Condition `json:"when,omitempty"`
	Deadline      *Deadline  `json:"deadline,omitempty"`
	Signature     string     `json:"signature,omitempty"` // none | pin | otp (checked by the caller)
}

type Approvers struct {
	Roles []string `json:"roles,omitempty"`
	Users []string `json:"users,omitempty"`
}

func (a Approvers) empty() bool { return len(a.Roles) == 0 && len(a.Users) == 0 }

type Rule string

const (
	RuleAny  Rule = "any"    // one approval from anyone eligible
	RuleAll  Rule = "all"    // one approval from each listed role and each listed user
	RuleNOfM Rule = "n_of_m" // N approvals from distinct eligible people
)

type Deadline struct {
	Hours       int         `json:"hours,omitempty"`
	WorkingDays int         `json:"working_days,omitempty"`
	OnTimeout   TimeoutRule `json:"on_timeout"`
	EscalateTo  *Approvers  `json:"escalate_to,omitempty"`
}

type TimeoutRule string

const (
	TimeoutNone     TimeoutRule = "none"
	TimeoutRemind   TimeoutRule = "remind"
	TimeoutEscalate TimeoutRule = "escalate"
	TimeoutApprove  TimeoutRule = "approve"
	TimeoutReject   TimeoutRule = "reject"
)

// Validate reports every problem in d, so an admin can fix them all at once.
func (d Definition) Validate() error {
	var errs []error
	seen := map[string]bool{}
	closedGroups := map[string]bool{}
	prevGroup := ""
	for i, s := range d.Steps {
		at := fmt.Sprintf("step %d (%s)", i+1, s.ID)
		if s.ID == "" {
			errs = append(errs, fmt.Errorf("step %d: id is required", i+1))
		} else if seen[s.ID] {
			errs = append(errs, fmt.Errorf("%s: duplicate id", at))
		}
		seen[s.ID] = true
		if s.Approvers.empty() {
			errs = append(errs, fmt.Errorf("%s: at least one approver role or user is required", at))
		}
		switch s.Rule {
		case RuleAny, RuleAll:
		case RuleNOfM:
			if s.N < 1 {
				errs = append(errs, fmt.Errorf("%s: n must be at least 1", at))
			}
			if len(s.Approvers.Roles) == 0 && s.N > len(s.Approvers.Users) {
				errs = append(errs, fmt.Errorf("%s: n (%d) is more than the %d listed users", at, s.N, len(s.Approvers.Users)))
			}
		default:
			errs = append(errs, fmt.Errorf("%s: rule must be any, all or n_of_m", at))
		}
		if s.When != nil {
			if err := s.When.validate(); err != nil {
				errs = append(errs, fmt.Errorf("%s: condition: %w", at, err))
			}
		}
		if dl := s.Deadline; dl != nil {
			if (dl.Hours > 0) == (dl.WorkingDays > 0) {
				errs = append(errs, fmt.Errorf("%s: deadline needs exactly one of hours or working_days", at))
			}
			if dl.Hours < 0 || dl.WorkingDays < 0 {
				errs = append(errs, fmt.Errorf("%s: deadline must be positive", at))
			}
			switch dl.OnTimeout {
			case TimeoutNone, TimeoutRemind, TimeoutApprove, TimeoutReject:
			case TimeoutEscalate:
				if dl.EscalateTo == nil || dl.EscalateTo.empty() {
					errs = append(errs, fmt.Errorf("%s: escalate needs escalate_to", at))
				}
			default:
				errs = append(errs, fmt.Errorf("%s: on_timeout must be none, remind, escalate, approve or reject", at))
			}
		}
		if !slices.Contains([]string{"", "none", "pin", "otp"}, s.Signature) {
			errs = append(errs, fmt.Errorf("%s: signature must be none, pin or otp", at))
		}
		// A parallel group must be one contiguous block.
		if s.ParallelGroup != prevGroup {
			if prevGroup != "" {
				closedGroups[prevGroup] = true
			}
			if s.ParallelGroup != "" && closedGroups[s.ParallelGroup] {
				errs = append(errs, fmt.Errorf("%s: parallel group %q must be contiguous", at, s.ParallelGroup))
			}
		}
		prevGroup = s.ParallelGroup
	}
	for _, h := range d.Holidays {
		if _, err := time.Parse(time.DateOnly, h); err != nil {
			errs = append(errs, fmt.Errorf("holiday %q: use YYYY-MM-DD", h))
		}
	}
	return errors.Join(errs...)
}

// stages groups the steps that run together, in order.
func (d Definition) stages() [][]Step {
	var out [][]Step
	for i, s := range d.Steps {
		if i > 0 && s.ParallelGroup != "" && s.ParallelGroup == d.Steps[i-1].ParallelGroup {
			out[len(out)-1] = append(out[len(out)-1], s)
			continue
		}
		out = append(out, []Step{s})
	}
	return out
}

func (d Definition) step(id string) (Step, bool) {
	for _, s := range d.Steps {
		if s.ID == id {
			return s, true
		}
	}
	return Step{}, false
}

// dueAt computes a step deadline from start, skipping weekends and holidays
// for working days (a working day ends at the same clock time).
func (d Definition) dueAt(dl *Deadline, start time.Time) *time.Time {
	if dl == nil {
		return nil
	}
	if dl.Hours > 0 {
		t := start.Add(time.Duration(dl.Hours) * time.Hour)
		return &t
	}
	t := start
	for left := dl.WorkingDays; left > 0; {
		t = t.AddDate(0, 0, 1)
		if t.Weekday() == time.Saturday || t.Weekday() == time.Sunday || slices.Contains(d.Holidays, t.Format(time.DateOnly)) {
			continue
		}
		left--
	}
	return &t
}
