package workflow

import (
	"encoding/json"
	"errors"
	"fmt"
	"slices"
)

// Condition decides whether a step runs, from the request's facts.
// Either a comparison (field, op, value) or a combination (all / any).
//
//	{"field": "amount", "op": ">", "value": 200000}
//	{"any": [{"field": "end_time", "op": ">", "value": "22:00"}, {"field": "guests", "op": ">", "value": 300}]}
//
// Numbers compare numerically; strings compare as text, which works for
// "HH:MM" times and ISO dates. "in" and "not_in" take a list.
type Condition struct {
	All   []Condition `json:"all,omitempty"`
	Any   []Condition `json:"any,omitempty"`
	Field string      `json:"field,omitempty"`
	Op    string      `json:"op,omitempty"`
	Value any         `json:"value,omitempty"`
}

var ops = []string{"==", "!=", ">", ">=", "<", "<=", "in", "not_in", "exists"}

func (c Condition) validate() error {
	n := 0
	if len(c.All) > 0 {
		n++
	}
	if len(c.Any) > 0 {
		n++
	}
	if c.Field != "" {
		n++
	}
	if n != 1 {
		return errors.New("use exactly one of all, any, or field/op/value")
	}
	for _, sub := range append(slices.Clone(c.All), c.Any...) {
		if err := sub.validate(); err != nil {
			return err
		}
	}
	if c.Field != "" {
		if !slices.Contains(ops, c.Op) {
			return fmt.Errorf("unknown operator %q", c.Op)
		}
		if c.Op == "in" || c.Op == "not_in" {
			if _, ok := c.Value.([]any); !ok {
				return fmt.Errorf("%s needs a list value", c.Op)
			}
		}
	}
	return nil
}

// Eval reports whether the condition holds for facts. A missing fact makes a
// comparison false (except != and not_in, which are then true).
func (c Condition) Eval(facts map[string]any) bool {
	switch {
	case len(c.All) > 0:
		for _, s := range c.All {
			if !s.Eval(facts) {
				return false
			}
		}
		return true
	case len(c.Any) > 0:
		for _, s := range c.Any {
			if s.Eval(facts) {
				return true
			}
		}
		return false
	}
	v, ok := facts[c.Field]
	if c.Op == "exists" {
		return ok && v != nil
	}
	if !ok || v == nil {
		return c.Op == "!=" || c.Op == "not_in"
	}
	switch c.Op {
	case "in", "not_in":
		list, _ := c.Value.([]any)
		found := slices.ContainsFunc(list, func(x any) bool { return compare(v, x) == 0 })
		return found == (c.Op == "in")
	}
	r := compare(v, c.Value)
	if r == incomparable {
		return c.Op == "!="
	}
	switch c.Op {
	case "==":
		return r == 0
	case "!=":
		return r != 0
	case ">":
		return r > 0
	case ">=":
		return r >= 0
	case "<":
		return r < 0
	case "<=":
		return r <= 0
	}
	return false
}

const incomparable = 2

func compare(a, b any) int {
	if x, ok := num(a); ok {
		if y, ok := num(b); ok {
			switch {
			case x < y:
				return -1
			case x > y:
				return 1
			}
			return 0
		}
		return incomparable
	}
	if x, ok := a.(string); ok {
		if y, ok := b.(string); ok {
			switch {
			case x < y:
				return -1
			case x > y:
				return 1
			}
			return 0
		}
		return incomparable
	}
	if x, ok := a.(bool); ok {
		if y, ok := b.(bool); ok && x == y {
			return 0
		}
		return incomparable
	}
	return incomparable
}

func num(v any) (float64, bool) {
	switch n := v.(type) {
	case int:
		return float64(n), true
	case int64:
		return float64(n), true
	case float64:
		return n, true
	case json.Number:
		f, err := n.Float64()
		return f, err == nil
	}
	return 0, false
}
