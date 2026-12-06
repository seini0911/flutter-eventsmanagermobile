package tenantconfig_test

import (
	"context"
	"errors"
	"reflect"
	"strings"
	"testing"

	"github.com/jackc/pgx/v5"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/db"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/testdb"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/tenantconfig"
)

func TestMain(m *testing.M) { testdb.Main(m) }

func setup(t *testing.T) (*tenantconfig.Store, string) {
	t.Helper()
	pool := testdb.Pool(t)
	s, err := tenantconfig.New(pool)
	if err != nil {
		t.Fatal(err)
	}
	var id string
	err = db.InPlatform(context.Background(), pool, func(tx pgx.Tx) error {
		return tx.QueryRow(context.Background(), `INSERT INTO tenant (type, name) VALUES ('council', 'Douala I') RETURNING id`).Scan(&id)
	})
	if err != nil {
		t.Fatal(err)
	}
	return s, id
}

func TestInvalidDocumentsAreRefusedWithEveryProblem(t *testing.T) {
	s, tid := setup(t)
	_, err := s.Publish(context.Background(), tid, "branding", "", map[string]any{
		"primary_color": "purple", "colour": "#fff", "modules": map[string]any{"halls": "yes"},
	}, "", "", "")
	var inv *tenantconfig.InvalidError
	if !errors.As(err, &inv) {
		t.Fatalf("got %v, want InvalidError", err)
	}
	msg := strings.Join(inv.Problems, "\n")
	for _, want := range []string{"/primary_color", "colour", "/modules/halls"} {
		if !strings.Contains(msg, want) {
			t.Errorf("problems do not mention %s:\n%s", want, msg)
		}
	}
}

func TestVersionsHistoryAndRestore(t *testing.T) {
	ctx := context.Background()
	s, tid := setup(t)
	v1, err := s.Publish(ctx, tid, "branding", "", map[string]any{"display_name": "Mairie de Douala Ier", "primary_color": "#6B21A8"}, "first", "", "")
	if err != nil || v1.Version != 1 {
		t.Fatalf("v1: %+v %v", v1, err)
	}
	if _, err := s.Publish(ctx, tid, "branding", "", map[string]any{"display_name": "Commune de Douala 1er"}, "rename", "", ""); err != nil {
		t.Fatal(err)
	}
	v3, err := s.Restore(ctx, tid, "branding", "", 1, "", "")
	if err != nil || v3.Version != 3 || !reflect.DeepEqual(v3.Document, v1.Document) {
		t.Fatalf("restore: %+v %v", v3, err)
	}
	hist, err := s.History(ctx, tid, "branding", "")
	if err != nil || len(hist) != 3 || !hist[0].Active || hist[1].Active || hist[2].Active {
		t.Fatalf("history: %+v %v", hist, err)
	}
	doc, versions, err := s.Effective(ctx, tid, "branding", "")
	if err != nil || doc["display_name"] != "Mairie de Douala Ier" || versions["institution"] != 3 {
		t.Fatalf("effective: %v %v %v", doc, versions, err)
	}
	// Platform defaults still fill what the institution did not set.
	if mods, _ := doc["modules"].(map[string]any); mods["halls"] != true {
		t.Fatalf("defaults lost: %v", doc)
	}
}

func TestHallOverridesInstitution(t *testing.T) {
	ctx := context.Background()
	s, tid := setup(t)
	hall := "hall:" + "0f0e7c4a-1111-4222-8333-944455556666"
	if _, err := s.Publish(ctx, tid, "booking", "", map[string]any{"buffer_minutes": 60, "hold": map[string]any{"hours": 24}}, "", "", ""); err != nil {
		t.Fatal(err)
	}
	if _, err := s.Publish(ctx, tid, "booking", hall, map[string]any{"hold": map[string]any{"hours": 72}}, "", "", ""); err != nil {
		t.Fatal(err)
	}
	doc, versions, err := s.Effective(ctx, tid, "booking", hall)
	if err != nil {
		t.Fatal(err)
	}
	hold := doc["hold"].(map[string]any)
	if hold["hours"] != 72.0 || hold["enabled"] != true || doc["buffer_minutes"] != 60.0 {
		t.Fatalf("merge: hold=%v buffer=%v", hold, doc["buffer_minutes"])
	}
	if versions["institution"] != 1 || versions[hall] != 1 {
		t.Fatalf("pinned versions %v", versions)
	}
}

func TestWorkflowRulesAreCheckedBeforePublishing(t *testing.T) {
	ctx := context.Background()
	s, tid := setup(t)
	bad := map[string]any{
		"definitions": map[string]any{"circuit": map[string]any{"steps": []any{
			map[string]any{"id": "agent", "rule": "any"}, // no approvers
		}}},
		"default": "missing",
	}
	_, err := s.Publish(ctx, tid, "workflow", "", bad, "", "", "")
	var inv *tenantconfig.InvalidError
	if !errors.As(err, &inv) || !strings.Contains(err.Error(), "approver") || !strings.Contains(err.Error(), `"missing"`) {
		t.Fatalf("got %v", err)
	}
	good := map[string]any{
		"definitions": map[string]any{
			"standard": map[string]any{"steps": []any{
				map[string]any{"id": "agent", "approvers": map[string]any{"roles": []any{"Domain agent"}}, "rule": "any"},
				map[string]any{"id": "mayor", "approvers": map[string]any{"roles": []any{"Mayor"}}, "rule": "any",
					"when": map[string]any{"field": "amount", "op": ">", "value": 200000}},
			}},
			"instant": map[string]any{"steps": []any{}},
		},
		"triggers": []any{map[string]any{"when": map[string]any{"field": "requester_type", "op": "==", "value": "ministry"}, "workflow": "instant"}},
		"default":  "standard",
	}
	if _, err := s.Publish(ctx, tid, "workflow", "", good, "", "", ""); err != nil {
		t.Fatal(err)
	}
	wc, err := s.Workflows(ctx, tid, "")
	if err != nil {
		t.Fatal(err)
	}
	if name, _, _ := wc.Pick(map[string]any{"requester_type": "ministry"}); name != "instant" {
		t.Errorf("ministry → %s", name)
	}
	if name, d, _ := wc.Pick(map[string]any{"requester_type": "person"}); name != "standard" || len(d.Steps) != 2 {
		t.Errorf("person → %s", name)
	}
}

func TestTenantsCannotSeeEachOthersConfiguration(t *testing.T) {
	ctx := context.Background()
	s, a := setup(t)
	_, b := setup(t)
	if _, err := s.Publish(ctx, a, "branding", "", map[string]any{"display_name": "Secret council"}, "", "", ""); err != nil {
		t.Fatal(err)
	}
	doc, _, err := s.Effective(ctx, b, "branding", "")
	if err != nil || doc["display_name"] != nil {
		t.Fatalf("tenant B sees %v (%v)", doc["display_name"], err)
	}
	if _, err := s.Get(ctx, b, "branding", "", 1); !errors.Is(err, tenantconfig.ErrNotFound) {
		t.Fatalf("tenant B read A's version: %v", err)
	}
}

func TestMerge(t *testing.T) {
	base := map[string]any{"a": map[string]any{"x": 1, "y": 2}, "list": []any{1, 2}, "keep": true}
	over := map[string]any{"a": map[string]any{"y": 3}, "list": []any{9}}
	got := tenantconfig.Merge(base, over)
	want := map[string]any{"a": map[string]any{"x": 1.0, "y": 3}, "list": []any{9}, "keep": true}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("Merge = %#v", got)
	}
	if base["a"].(map[string]any)["y"] != 2 {
		t.Fatal("Merge modified its input")
	}
}
