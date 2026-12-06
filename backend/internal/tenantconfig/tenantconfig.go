// Package tenantconfig stores each institution's settings as versioned JSON
// documents validated by JSON Schema (docs/spec/02-configuration.md).
//
// Layers, most specific last: platform defaults (embedded) → institution
// (scope "") → hall (scope "hall:<id>"). The effective configuration is the
// deep merge of the layers: objects merge key by key, anything else replaces.
// Every change is a new version; restoring copies an old version forward.
package tenantconfig

import (
	"bytes"
	"context"
	"embed"
	"encoding/json"
	"errors"
	"fmt"
	"regexp"
	"slices"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/santhosh-tekuri/jsonschema/v6"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/audit"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/db"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/workflow"
)

//go:embed schemas/*.json defaults/*.json
var files embed.FS

// Groups are the setting groups, each with a schema and platform defaults.
var Groups = []string{"branding", "booking", "payment", "workflow", "notifications"}

var (
	ErrUnknownGroup = errors.New("unknown configuration group")
	ErrNotFound     = errors.New("version not found")
	scopeRe         = regexp.MustCompile(`^(|hall:[0-9a-f-]{36})$`)
)

// InvalidError lists every problem found in a document.
type InvalidError struct{ Problems []string }

func (e *InvalidError) Error() string {
	return "invalid configuration: " + strings.Join(e.Problems, "; ")
}

type Store struct {
	DB       *pgxpool.Pool
	schemas  map[string]*jsonschema.Schema
	defaults map[string]map[string]any
}

func New(pool *pgxpool.Pool) (*Store, error) {
	s := &Store{DB: pool, schemas: map[string]*jsonschema.Schema{}, defaults: map[string]map[string]any{}}
	for _, g := range Groups {
		raw, err := files.ReadFile("schemas/" + g + ".json")
		if err != nil {
			return nil, err
		}
		doc, err := jsonschema.UnmarshalJSON(bytes.NewReader(raw))
		if err != nil {
			return nil, fmt.Errorf("schema %s: %w", g, err)
		}
		c := jsonschema.NewCompiler()
		c.AssertFormat()
		if err := c.AddResource(g+".json", doc); err != nil {
			return nil, err
		}
		if s.schemas[g], err = c.Compile(g + ".json"); err != nil {
			return nil, fmt.Errorf("schema %s: %w", g, err)
		}
		def, err := files.ReadFile("defaults/" + g + ".json")
		if err != nil {
			return nil, err
		}
		var m map[string]any
		if err := json.Unmarshal(def, &m); err != nil {
			return nil, fmt.Errorf("defaults %s: %w", g, err)
		}
		if err := s.validate(g, m, true); err != nil {
			return nil, fmt.Errorf("platform defaults for %s are invalid: %w", g, err)
		}
		s.defaults[g] = m
	}
	return s, nil
}

// Schema returns the JSON Schema of a group (for admin forms).
func Schema(group string) (json.RawMessage, error) {
	if !slices.Contains(Groups, group) {
		return nil, ErrUnknownGroup
	}
	raw, err := files.ReadFile("schemas/" + group + ".json")
	if err != nil {
		return nil, ErrUnknownGroup
	}
	return raw, nil
}

// validate checks doc against the group schema and, for the effective
// configuration (effective = true), the group's own semantic rules.
func (s *Store) validate(group string, doc map[string]any, effective bool) error {
	sch, ok := s.schemas[group]
	if !ok {
		return ErrUnknownGroup
	}
	// Round-trip through the schema library's decoder (numbers as json.Number).
	raw, _ := json.Marshal(doc)
	inst, err := jsonschema.UnmarshalJSON(bytes.NewReader(raw))
	if err != nil {
		return &InvalidError{Problems: []string{err.Error()}}
	}
	if err := sch.Validate(inst); err != nil {
		var ve *jsonschema.ValidationError
		if errors.As(err, &ve) {
			return &InvalidError{Problems: problems(ve)}
		}
		return err
	}
	if effective && group == "workflow" {
		return validateWorkflows(doc)
	}
	return nil
}

func problems(ve *jsonschema.ValidationError) []string {
	var out []string
	for _, u := range ve.BasicOutput().Errors {
		if u.Error == nil {
			continue
		}
		loc := u.InstanceLocation
		if loc == "" {
			loc = "/"
		}
		out = append(out, loc+": "+u.Error.String())
	}
	if len(out) == 0 {
		out = []string{ve.Error()}
	}
	slices.Sort(out)
	return slices.Compact(out)
}

// WorkflowConfig is the typed form of the "workflow" group.
type WorkflowConfig struct {
	Definitions map[string]workflow.Definition `json:"definitions"`
	Triggers    []struct {
		When     *workflow.Condition `json:"when"`
		Workflow string              `json:"workflow"`
	} `json:"triggers"`
	Default string `json:"default"`
}

func validateWorkflows(doc map[string]any) error {
	raw, _ := json.Marshal(doc)
	var wc WorkflowConfig
	dec := json.NewDecoder(bytes.NewReader(raw))
	dec.DisallowUnknownFields()
	if err := dec.Decode(&wc); err != nil {
		return &InvalidError{Problems: []string{err.Error()}}
	}
	var probs []string
	for name, d := range wc.Definitions {
		if err := d.Validate(); err != nil {
			for _, line := range strings.Split(err.Error(), "\n") {
				probs = append(probs, "definitions/"+name+": "+line)
			}
		}
	}
	if wc.Default != "" {
		if _, ok := wc.Definitions[wc.Default]; !ok {
			probs = append(probs, fmt.Sprintf("default: no workflow named %q", wc.Default))
		}
	}
	for i, t := range wc.Triggers {
		if _, ok := wc.Definitions[t.Workflow]; !ok {
			probs = append(probs, fmt.Sprintf("triggers/%d: no workflow named %q", i, t.Workflow))
		}
	}
	if len(probs) > 0 {
		slices.Sort(probs)
		return &InvalidError{Problems: probs}
	}
	return nil
}

// Pick returns the workflow for a request: the first trigger whose condition
// holds for facts, else the default. ok is false if none applies.
func (wc WorkflowConfig) Pick(facts map[string]any) (name string, d workflow.Definition, ok bool) {
	for _, t := range wc.Triggers {
		if t.When == nil || t.When.Eval(facts) {
			d, ok = wc.Definitions[t.Workflow]
			return t.Workflow, d, ok
		}
	}
	d, ok = wc.Definitions[wc.Default]
	return wc.Default, d, ok
}

// Version is one stored version of a group at one scope.
type Version struct {
	Version   int            `json:"version"`
	Scope     string         `json:"scope"`
	Document  map[string]any `json:"document"`
	AuthorID  *string        `json:"author_id"`
	Comment   string         `json:"comment"`
	Active    bool           `json:"active"`
	CreatedAt time.Time      `json:"created_at"`
}

// Publish stores doc as the new active version of group at scope.
func (s *Store) Publish(ctx context.Context, tenantID, group, scope string, doc map[string]any, comment, authorID, ip string) (Version, error) {
	if !slices.Contains(Groups, group) {
		return Version{}, ErrUnknownGroup
	}
	if !scopeRe.MatchString(scope) {
		return Version{}, &InvalidError{Problems: []string{"scope must be empty or hall:<id>"}}
	}
	if doc == nil {
		doc = map[string]any{}
	}
	if err := s.validate(group, doc, false); err != nil {
		return Version{}, err
	}
	var v Version
	err := db.InTenant(ctx, s.DB, tenantID, func(tx pgx.Tx) error {
		// Serialise publishers of the same group so version numbers never collide.
		if _, err := tx.Exec(ctx, "SELECT pg_advisory_xact_lock(hashtext($1))", tenantID+"/"+group+"/"+scope); err != nil {
			return err
		}
		// The effective result must also be valid (e.g. a hall override that
		// points to a workflow the institution does not define).
		eff, err := s.effectiveTx(ctx, tx, group, scope, map[string]map[string]any{scope: doc})
		if err != nil {
			return err
		}
		if err := s.validate(group, eff, true); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `UPDATE config_version SET active = false WHERE grp = $1 AND scope = $2 AND active`, group, scope); err != nil {
			return err
		}
		raw, _ := json.Marshal(doc)
		if err := tx.QueryRow(ctx, `
			INSERT INTO config_version (tenant_id, grp, scope, version, document, author_id, comment, active)
			SELECT $1, $2, $3, coalesce(max(version), 0) + 1, $4, nullif($5, '')::uuid, $6, true
			FROM config_version WHERE grp = $2 AND scope = $3
			RETURNING version, scope, document, author_id, comment, active, created_at`,
			tenantID, group, scope, raw, authorID, comment).
			Scan(&v.Version, &v.Scope, &v.Document, &v.AuthorID, &v.Comment, &v.Active, &v.CreatedAt); err != nil {
			return err
		}
		return audit.Append(ctx, tx, audit.Entry{TenantID: tenantID, ActorUserID: authorID, Action: "config.published",
			SubjectType: "config", SubjectID: group + "@" + scope, IP: ip,
			Data: map[string]any{"group": group, "scope": scope, "version": v.Version, "comment": comment}})
	})
	return v, err
}

// Restore publishes a copy of an older version as the newest version.
func (s *Store) Restore(ctx context.Context, tenantID, group, scope string, version int, authorID, ip string) (Version, error) {
	old, err := s.Get(ctx, tenantID, group, scope, version)
	if err != nil {
		return Version{}, err
	}
	return s.Publish(ctx, tenantID, group, scope, old.Document, fmt.Sprintf("Restored version %d", version), authorID, ip)
}

func (s *Store) Get(ctx context.Context, tenantID, group, scope string, version int) (Version, error) {
	var v Version
	err := db.InTenant(ctx, s.DB, tenantID, func(tx pgx.Tx) error {
		err := tx.QueryRow(ctx, `SELECT version, scope, document, author_id, comment, active, created_at
			FROM config_version WHERE grp = $1 AND scope = $2 AND version = $3`, group, scope, version).
			Scan(&v.Version, &v.Scope, &v.Document, &v.AuthorID, &v.Comment, &v.Active, &v.CreatedAt)
		if errors.Is(err, pgx.ErrNoRows) {
			return ErrNotFound
		}
		return err
	})
	return v, err
}

// History lists the versions of group at scope, newest first.
func (s *Store) History(ctx context.Context, tenantID, group, scope string) ([]Version, error) {
	if !slices.Contains(Groups, group) {
		return nil, ErrUnknownGroup
	}
	out := []Version{}
	err := db.InTenant(ctx, s.DB, tenantID, func(tx pgx.Tx) error {
		rows, err := tx.Query(ctx, `SELECT version, scope, document, author_id, comment, active, created_at
			FROM config_version WHERE grp = $1 AND scope = $2 ORDER BY version DESC LIMIT 100`, group, scope)
		if err != nil {
			return err
		}
		out, err = pgx.CollectRows(rows, func(r pgx.CollectableRow) (Version, error) {
			var v Version
			return v, r.Scan(&v.Version, &v.Scope, &v.Document, &v.AuthorID, &v.Comment, &v.Active, &v.CreatedAt)
		})
		return err
	})
	return out, err
}

// Effective returns the merged configuration of group for scope, and the
// version numbers it was built from (to pin on a booking).
func (s *Store) Effective(ctx context.Context, tenantID, group, scope string) (doc map[string]any, versions map[string]int, err error) {
	if !slices.Contains(Groups, group) {
		return nil, nil, ErrUnknownGroup
	}
	err = db.InTenant(ctx, s.DB, tenantID, func(tx pgx.Tx) error {
		versions, err = activeVersions(ctx, tx, group, scope)
		if err != nil {
			return err
		}
		doc, err = s.effectiveTx(ctx, tx, group, scope, nil)
		return err
	})
	return doc, versions, err
}

func activeVersions(ctx context.Context, tx pgx.Tx, group, scope string) (map[string]int, error) {
	rows, err := tx.Query(ctx, `SELECT scope, version FROM config_version WHERE grp = $1 AND active AND scope IN ('', $2)`, group, scope)
	if err != nil {
		return nil, err
	}
	out := map[string]int{}
	for rows.Next() {
		var sc string
		var v int
		if err := rows.Scan(&sc, &v); err != nil {
			return nil, err
		}
		if sc == "" {
			sc = "institution"
		}
		out[sc] = v
	}
	return out, rows.Err()
}

// effectiveTx merges defaults → institution → scope. override replaces the
// stored document of the given scope (used to validate before publishing).
func (s *Store) effectiveTx(ctx context.Context, tx pgx.Tx, group, scope string, override map[string]map[string]any) (map[string]any, error) {
	layers := []string{""}
	if scope != "" {
		layers = append(layers, scope)
	}
	out := clone(s.defaults[group])
	for _, sc := range layers {
		doc, ok := override[sc]
		if !ok {
			err := tx.QueryRow(ctx, `SELECT document FROM config_version WHERE grp = $1 AND scope = $2 AND active`, group, sc).Scan(&doc)
			if errors.Is(err, pgx.ErrNoRows) {
				continue
			}
			if err != nil {
				return nil, err
			}
		}
		out = Merge(out, doc)
	}
	return out, nil
}

// Merge deep-merges over onto base: objects merge key by key; arrays,
// scalars and null replace. Neither input is modified.
func Merge(base, over map[string]any) map[string]any {
	out := clone(base)
	for k, v := range over {
		if vm, ok := v.(map[string]any); ok {
			if bm, ok := out[k].(map[string]any); ok {
				out[k] = Merge(bm, vm)
				continue
			}
		}
		out[k] = v
	}
	return out
}

func clone(m map[string]any) map[string]any {
	if m == nil {
		return map[string]any{}
	}
	raw, _ := json.Marshal(m)
	var out map[string]any
	_ = json.Unmarshal(raw, &out)
	return out
}

// Workflows returns the typed effective workflow configuration.
func (s *Store) Workflows(ctx context.Context, tenantID, scope string) (WorkflowConfig, error) {
	doc, _, err := s.Effective(ctx, tenantID, "workflow", scope)
	if err != nil {
		return WorkflowConfig{}, err
	}
	raw, _ := json.Marshal(doc)
	var wc WorkflowConfig
	return wc, json.Unmarshal(raw, &wc)
}
