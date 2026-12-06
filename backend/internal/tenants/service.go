// Package tenants manages institutions (councils, ministries, churches,
// companies, providers, individual owners), their roles and their members.
package tenants

import (
	"context"
	"errors"
	"fmt"
	"slices"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/audit"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/identity"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/db"
)

var (
	ErrForbidden = errors.New("forbidden")
	ErrNotFound  = errors.New("not found")
	ErrConflict  = errors.New("already exists")
	ErrInvalid   = errors.New("invalid")
)

// Types follows the tenant.type check constraint.
var Types = []string{"council", "ministry", "church", "company", "provider", "individual_owner"}

const AdminRole = "Administrator"

type Service struct{ DB *pgxpool.Pool }

type Tenant struct {
	ID        string    `json:"id"`
	Type      string    `json:"type"`
	Name      string    `json:"name"`
	Country   string    `json:"country"`
	Status    string    `json:"status"`
	CreatedAt time.Time `json:"created_at"`
}

type Role struct {
	ID          string   `json:"id"`
	Name        string   `json:"name"`
	Permissions []string `json:"permissions"`
}

type Member struct {
	UserID    string     `json:"user_id"`
	Phone     string     `json:"phone"`
	Name      string     `json:"name"`
	Role      string     `json:"role"`
	ValidTo   *time.Time `json:"valid_to,omitempty"`
	CreatedAt time.Time  `json:"created_at"`
}

// MyTenant is one institution the user belongs to, with what they may do there.
type MyTenant struct {
	Tenant
	Roles       []string `json:"roles"`
	Permissions []string `json:"permissions"`
}

// Create registers an institution (JOSENT Control only) with an Administrator
// role held by ownerPhone. It starts "pending" until its legal documents are
// verified (RCCM/NIU for companies, deliberation for councils...).
func (s *Service) Create(ctx context.Context, p identity.Principal, typ, name, ownerPhone, ip string) (Tenant, error) {
	if !p.IsPlatformAdmin {
		return Tenant{}, ErrForbidden
	}
	name = strings.TrimSpace(name)
	if !slices.Contains(Types, typ) || len(name) < 2 || len(name) > 200 {
		return Tenant{}, fmt.Errorf("%w: type must be one of %v and name 2-200 characters", ErrInvalid, Types)
	}
	phone, err := identity.NormalizePhone(ownerPhone)
	if err != nil {
		return Tenant{}, fmt.Errorf("%w: owner phone", ErrInvalid)
	}
	var t Tenant
	err = db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		if err := tx.QueryRow(ctx, `INSERT INTO tenant (type, name) VALUES ($1, $2)
			RETURNING id, type, name, country, status, created_at`, typ, name).
			Scan(&t.ID, &t.Type, &t.Name, &t.Country, &t.Status, &t.CreatedAt); err != nil {
			return err
		}
		var roleID, ownerID string
		if err := tx.QueryRow(ctx, `INSERT INTO role (tenant_id, name, permissions) VALUES ($1, $2, $3) RETURNING id`,
			t.ID, AdminRole, allPermissions()).Scan(&roleID); err != nil {
			return err
		}
		if ownerID, err = upsertUser(ctx, tx, phone); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `INSERT INTO membership (tenant_id, user_id, role_id) VALUES ($1, $2, $3)`, t.ID, ownerID, roleID); err != nil {
			return err
		}
		return audit.Append(ctx, tx, audit.Entry{TenantID: t.ID, ActorUserID: p.UserID, Action: "tenant.created",
			SubjectType: "tenant", SubjectID: t.ID, IP: ip, Data: map[string]any{"type": typ, "name": name, "owner_user_id": ownerID}})
	})
	return t, err
}

// SetStatus activates or suspends an institution (JOSENT Control only).
func (s *Service) SetStatus(ctx context.Context, p identity.Principal, tenantID, status, reason, ip string) error {
	if !p.IsPlatformAdmin {
		return ErrForbidden
	}
	if !slices.Contains([]string{"pending", "active", "suspended"}, status) || strings.TrimSpace(reason) == "" {
		return fmt.Errorf("%w: status must be pending, active or suspended, with a reason", ErrInvalid)
	}
	return db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		tag, err := tx.Exec(ctx, `UPDATE tenant SET status = $2, updated_at = now() WHERE id = $1`, tenantID, status)
		if err != nil {
			return err
		}
		if tag.RowsAffected() == 0 {
			return ErrNotFound
		}
		return audit.Append(ctx, tx, audit.Entry{TenantID: tenantID, ActorUserID: p.UserID, Action: "tenant.status_changed",
			SubjectType: "tenant", SubjectID: tenantID, IP: ip, Data: map[string]any{"status": status, "reason": reason}})
	})
}

// Mine lists the institutions the user is a member of, with effective permissions.
func (s *Service) Mine(ctx context.Context, userID string) ([]MyTenant, error) {
	out := []MyTenant{}
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		rows, err := tx.Query(ctx, `
			SELECT t.id, t.type, t.name, t.country, t.status, t.created_at,
			       array_agg(DISTINCT r.name ORDER BY r.name),
			       coalesce(array_agg(DISTINCT p ORDER BY p) FILTER (WHERE p IS NOT NULL), '{}')
			FROM membership m
			JOIN tenant t ON t.id = m.tenant_id
			JOIN role r ON r.id = m.role_id
			LEFT JOIN LATERAL unnest(r.permissions) p ON true
			WHERE m.user_id = $1 AND m.valid_from <= now() AND (m.valid_to IS NULL OR m.valid_to > now())
			GROUP BY t.id ORDER BY t.name`, userID)
		if err != nil {
			return err
		}
		out, err = pgx.CollectRows(rows, func(r pgx.CollectableRow) (MyTenant, error) {
			var m MyTenant
			err := r.Scan(&m.ID, &m.Type, &m.Name, &m.Country, &m.Status, &m.CreatedAt, &m.Roles, &m.Permissions)
			return m, err
		})
		return err
	})
	return out, err
}

// All lists every institution (JOSENT Control only).
func (s *Service) All(ctx context.Context, p identity.Principal) ([]Tenant, error) {
	if !p.IsPlatformAdmin {
		return nil, ErrForbidden
	}
	var out []Tenant
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		rows, err := tx.Query(ctx, `SELECT id, type, name, country, status, created_at FROM tenant ORDER BY created_at DESC LIMIT 500`)
		if err != nil {
			return err
		}
		out, err = pgx.CollectRows(rows, scanTenant)
		return err
	})
	return out, err
}

func scanTenant(r pgx.CollectableRow) (Tenant, error) {
	var t Tenant
	err := r.Scan(&t.ID, &t.Type, &t.Name, &t.Country, &t.Status, &t.CreatedAt)
	return t, err
}

// Permissions returns what userID may do in tenantID right now, and their role names.
func (s *Service) Permissions(ctx context.Context, tenantID, userID string) (perms, roles []string, err error) {
	err = db.InTenant(ctx, s.DB, tenantID, func(tx pgx.Tx) error {
		return tx.QueryRow(ctx, `
			SELECT coalesce(array_agg(DISTINCT p) FILTER (WHERE p IS NOT NULL), '{}'), coalesce(array_agg(DISTINCT r.name), '{}')
			FROM membership m JOIN role r ON r.id = m.role_id
			LEFT JOIN LATERAL unnest(r.permissions) p ON true
			WHERE m.user_id = $1 AND m.valid_from <= now() AND (m.valid_to IS NULL OR m.valid_to > now())`,
			userID).Scan(&perms, &roles)
	})
	return perms, roles, err
}

// Authorize returns ErrForbidden unless the user holds perm in the tenant.
// Platform admins do not get implicit access to institution data.
func (s *Service) Authorize(ctx context.Context, p identity.Principal, tenantID, perm string) error {
	perms, _, err := s.Permissions(ctx, tenantID, p.UserID)
	if err != nil {
		return err
	}
	if !slices.Contains(perms, perm) {
		return ErrForbidden
	}
	return nil
}

func (s *Service) Get(ctx context.Context, p identity.Principal, tenantID string) (Tenant, error) {
	if !p.IsPlatformAdmin {
		perms, _, err := s.Permissions(ctx, tenantID, p.UserID)
		if err != nil {
			return Tenant{}, err
		}
		if len(perms) == 0 {
			return Tenant{}, ErrNotFound // do not reveal that the tenant exists
		}
	}
	var t Tenant
	err := db.InPlatform(ctx, s.DB, func(tx pgx.Tx) error {
		err := tx.QueryRow(ctx, `SELECT id, type, name, country, status, created_at FROM tenant WHERE id = $1`, tenantID).
			Scan(&t.ID, &t.Type, &t.Name, &t.Country, &t.Status, &t.CreatedAt)
		if errors.Is(err, pgx.ErrNoRows) {
			return ErrNotFound
		}
		return err
	})
	return t, err
}

func (s *Service) Roles(ctx context.Context, p identity.Principal, tenantID string) ([]Role, error) {
	if err := s.Authorize(ctx, p, tenantID, "members.manage"); err != nil {
		if err2 := s.Authorize(ctx, p, tenantID, "roles.manage"); err2 != nil {
			return nil, err
		}
	}
	var out []Role
	err := db.InTenant(ctx, s.DB, tenantID, func(tx pgx.Tx) error {
		rows, err := tx.Query(ctx, `SELECT id, name, permissions FROM role ORDER BY name`)
		if err != nil {
			return err
		}
		out, err = pgx.CollectRows(rows, func(r pgx.CollectableRow) (Role, error) {
			var x Role
			return x, r.Scan(&x.ID, &x.Name, &x.Permissions)
		})
		return err
	})
	return out, err
}

// SaveRole creates or replaces a role's permissions.
func (s *Service) SaveRole(ctx context.Context, p identity.Principal, tenantID, name string, perms []string, ip string) (Role, error) {
	if err := s.Authorize(ctx, p, tenantID, "roles.manage"); err != nil {
		return Role{}, err
	}
	name = strings.TrimSpace(name)
	if len(name) < 2 || len(name) > 80 {
		return Role{}, fmt.Errorf("%w: role name must be 2-80 characters", ErrInvalid)
	}
	for _, x := range perms {
		if !validPermission(x) {
			return Role{}, fmt.Errorf("%w: unknown permission %q", ErrInvalid, x)
		}
	}
	slices.Sort(perms)
	perms = slices.Compact(perms)
	if name == AdminRole && len(perms) != len(Catalogue) {
		return Role{}, fmt.Errorf("%w: the %s role always has every permission", ErrInvalid, AdminRole)
	}
	r := Role{Name: name, Permissions: perms}
	err := db.InTenant(ctx, s.DB, tenantID, func(tx pgx.Tx) error {
		if err := tx.QueryRow(ctx, `INSERT INTO role (tenant_id, name, permissions) VALUES ($1, $2, $3)
			ON CONFLICT (tenant_id, name) DO UPDATE SET permissions = EXCLUDED.permissions RETURNING id`,
			tenantID, name, perms).Scan(&r.ID); err != nil {
			return err
		}
		return audit.Append(ctx, tx, audit.Entry{TenantID: tenantID, ActorUserID: p.UserID, Action: "role.saved",
			SubjectType: "role", SubjectID: r.ID, IP: ip, Data: map[string]any{"name": name, "permissions": perms}})
	})
	return r, err
}

// AddMember gives a person (by phone) a role, optionally until validTo (delegation).
func (s *Service) AddMember(ctx context.Context, p identity.Principal, tenantID, phone, roleName string, validTo *time.Time, ip string) (Member, error) {
	if err := s.Authorize(ctx, p, tenantID, "members.manage"); err != nil {
		return Member{}, err
	}
	norm, err := identity.NormalizePhone(phone)
	if err != nil {
		return Member{}, fmt.Errorf("%w: phone", ErrInvalid)
	}
	if validTo != nil && !validTo.After(time.Now()) {
		return Member{}, fmt.Errorf("%w: valid_to must be in the future", ErrInvalid)
	}
	m := Member{Phone: norm, Role: roleName, ValidTo: validTo}
	err = db.InTenant(ctx, s.DB, tenantID, func(tx pgx.Tx) error {
		var roleID string
		if err := tx.QueryRow(ctx, `SELECT id FROM role WHERE name = $1`, roleName).Scan(&roleID); err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return fmt.Errorf("%w: unknown role %q", ErrInvalid, roleName)
			}
			return err
		}
		// Users are global (one account per phone), so app_user has no RLS.
		uid, err := upsertUser(ctx, tx, norm)
		if err != nil {
			return err
		}
		m.UserID = uid
		err = tx.QueryRow(ctx, `INSERT INTO membership (tenant_id, user_id, role_id, valid_to) VALUES ($1, $2, $3, $4)
			RETURNING created_at`, tenantID, uid, roleID, validTo).Scan(&m.CreatedAt)
		var pgErr *pgconn.PgError
		if errors.As(err, &pgErr) && pgErr.Code == "23505" {
			return ErrConflict
		}
		if err != nil {
			return err
		}
		action := "member.added"
		if validTo != nil {
			action = "member.delegated"
		}
		return audit.Append(ctx, tx, audit.Entry{TenantID: tenantID, ActorUserID: p.UserID, Action: action,
			SubjectType: "user", SubjectID: uid, IP: ip, Data: map[string]any{"role": roleName, "valid_to": validTo}})
	})
	return m, err
}

func (s *Service) Members(ctx context.Context, p identity.Principal, tenantID string) ([]Member, error) {
	if err := s.Authorize(ctx, p, tenantID, "members.manage"); err != nil {
		return nil, err
	}
	var out []Member
	err := db.InTenant(ctx, s.DB, tenantID, func(tx pgx.Tx) error {
		// app_user is not tenant data; the membership join keeps this to the tenant's members.
		rows, err := tx.Query(ctx, `SELECT u.id, u.phone, u.name, r.name, m.valid_to, m.created_at
			FROM membership m JOIN role r ON r.id = m.role_id JOIN app_user u ON u.id = m.user_id
			ORDER BY r.name, u.name`)
		if err != nil {
			return err
		}
		out, err = pgx.CollectRows(rows, func(r pgx.CollectableRow) (Member, error) {
			var x Member
			return x, r.Scan(&x.UserID, &x.Phone, &x.Name, &x.Role, &x.ValidTo, &x.CreatedAt)
		})
		return err
	})
	return out, err
}

func upsertUser(ctx context.Context, tx pgx.Tx, phone string) (string, error) {
	var id string
	err := tx.QueryRow(ctx, `INSERT INTO app_user (phone) VALUES ($1)
		ON CONFLICT (phone) DO UPDATE SET phone = EXCLUDED.phone RETURNING id`, phone).Scan(&id)
	return id, err
}
