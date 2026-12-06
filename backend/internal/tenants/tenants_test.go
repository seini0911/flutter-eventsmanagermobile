package tenants_test

import (
	"context"
	"errors"
	"slices"
	"testing"
	"time"

	"github.com/jackc/pgx/v5"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/identity"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/db"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/testdb"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/tenants"
)

func TestMain(m *testing.M) { testdb.Main(m) }

func user(t *testing.T, s *tenants.Service, phone string, admin bool) identity.Principal {
	t.Helper()
	var id string
	err := db.InPlatform(context.Background(), s.DB, func(tx pgx.Tx) error {
		return tx.QueryRow(context.Background(), `INSERT INTO app_user (phone, is_platform_admin) VALUES ($1, $2)
			ON CONFLICT (phone) DO UPDATE SET is_platform_admin = EXCLUDED.is_platform_admin RETURNING id`, phone, admin).Scan(&id)
	})
	if err != nil {
		t.Fatal(err)
	}
	return identity.Principal{UserID: id, Phone: phone, IsPlatformAdmin: admin}
}

func TestInstitutionLifecycleAndPermissions(t *testing.T) {
	ctx := context.Background()
	s := &tenants.Service{DB: testdb.Pool(t)}
	control := user(t, s, testdb.Phone(), true)
	ownerPhone := testdb.Phone()

	// Only JOSENT Control can register an institution.
	nobody := user(t, s, testdb.Phone(), false)
	if _, err := s.Create(ctx, nobody, "council", "Douala V", ownerPhone, ""); !errors.Is(err, tenants.ErrForbidden) {
		t.Fatalf("non-admin created a tenant: %v", err)
	}
	tn, err := s.Create(ctx, control, "council", "Commune de Douala V", ownerPhone, "")
	if err != nil || tn.Status != "pending" {
		t.Fatalf("create: %+v %v", tn, err)
	}

	owner := user(t, s, ownerPhone, false)
	mine, err := s.Mine(ctx, owner.UserID)
	if err != nil || len(mine) != 1 || !slices.Contains(mine[0].Permissions, "config.workflow.edit") {
		t.Fatalf("owner memberships: %+v %v", mine, err)
	}

	// The owner builds a role from the catalogue and gives it to an agent.
	if _, err := s.SaveRole(ctx, owner, tn.ID, "Domain agent", []string{"booking.view", "booking.approve"}, ""); err != nil {
		t.Fatal(err)
	}
	if _, err := s.SaveRole(ctx, owner, tn.ID, "Hacker", []string{"everything"}, ""); !errors.Is(err, tenants.ErrInvalid) {
		t.Fatalf("unknown permission accepted: %v", err)
	}
	agentPhone := testdb.Phone()
	if _, err := s.AddMember(ctx, owner, tn.ID, agentPhone, "Domain agent", nil, ""); err != nil {
		t.Fatal(err)
	}
	agent := user(t, s, agentPhone, false)
	if err := s.Authorize(ctx, agent, tn.ID, "booking.approve"); err != nil {
		t.Fatalf("agent cannot approve: %v", err)
	}
	if err := s.Authorize(ctx, agent, tn.ID, "members.manage"); !errors.Is(err, tenants.ErrForbidden) {
		t.Fatalf("agent can manage members: %v", err)
	}
	if _, err := s.AddMember(ctx, agent, tn.ID, testdb.Phone(), "Administrator", nil, ""); !errors.Is(err, tenants.ErrForbidden) {
		t.Fatalf("agent escalated privileges: %v", err)
	}

	// JOSENT Control has no implicit access to the council's data.
	if err := s.Authorize(ctx, control, tn.ID, "booking.view"); !errors.Is(err, tenants.ErrForbidden) {
		t.Fatalf("platform admin read council data: %v", err)
	}
	// Someone from another institution cannot even learn it exists.
	if _, err := s.Get(ctx, nobody, tn.ID); !errors.Is(err, tenants.ErrNotFound) {
		t.Fatalf("outsider got the tenant: %v", err)
	}
}

func TestDelegationExpires(t *testing.T) {
	ctx := context.Background()
	s := &tenants.Service{DB: testdb.Pool(t)}
	control := user(t, s, testdb.Phone(), true)
	ownerPhone := testdb.Phone()
	tn, err := s.Create(ctx, control, "council", "Commune de Bafoussam", ownerPhone, "")
	if err != nil {
		t.Fatal(err)
	}
	owner := user(t, s, ownerPhone, false)
	deputyPhone := testdb.Phone()
	until := time.Now().Add(2 * time.Second)
	if _, err := s.AddMember(ctx, owner, tn.ID, deputyPhone, tenants.AdminRole, &until, ""); err != nil {
		t.Fatal(err)
	}
	deputy := user(t, s, deputyPhone, false)
	if err := s.Authorize(ctx, deputy, tn.ID, "booking.approve"); err != nil {
		t.Fatalf("delegate cannot act during the delegation: %v", err)
	}
	time.Sleep(time.Until(until) + 200*time.Millisecond)
	if err := s.Authorize(ctx, deputy, tn.ID, "booking.approve"); !errors.Is(err, tenants.ErrForbidden) {
		t.Fatalf("delegation still active after it ended: %v", err)
	}
}
