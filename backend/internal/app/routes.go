package app

import (
	"errors"
	"net/http"
	"strconv"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/jackc/pgx/v5"

	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/audit"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/identity"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/notifications"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/db"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/platform/httpx"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/tenantconfig"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/tenants"
	"github.com/seini0911/flutter-eventsmanagermobile/backend/internal/workflow"
)

// tenantRoutes: institutions, roles, members, configuration and audit.
func (a *App) tenantRoutes(r chi.Router) {
	r.Get("/v1/permissions", httpx.Handle(func(w http.ResponseWriter, _ *http.Request) error {
		return httpx.JSON(w, http.StatusOK, tenants.Catalogue)
	}))
	r.Get("/v1/tenants", httpx.Handle(a.listTenants))
	r.Post("/v1/tenants", httpx.Handle(a.createTenant))
	r.Route("/v1/tenants/{tid}", func(r chi.Router) {
		r.Get("/", httpx.Handle(a.getTenant))
		r.Post("/status", httpx.Handle(a.setTenantStatus))
		r.Get("/roles", httpx.Handle(a.listRoles))
		r.Put("/roles/{name}", httpx.Handle(a.saveRole))
		r.Get("/members", httpx.Handle(a.listMembers))
		r.Post("/members", httpx.Handle(a.addMember))
		r.Get("/config/{group}", httpx.Handle(a.getConfig))
		r.Put("/config/{group}", httpx.Handle(a.publishConfig))
		r.Get("/config/{group}/versions", httpx.Handle(a.configHistory))
		r.Post("/config/{group}/versions/{v}/restore", httpx.Handle(a.restoreConfig))
		r.Post("/workflows/simulate", httpx.Handle(a.simulateWorkflow))
		r.Get("/audit", httpx.Handle(a.tenantAudit))
	})
	r.Get("/v1/config/schemas/{group}", httpx.Handle(func(w http.ResponseWriter, r *http.Request) error {
		raw, err := tenantconfig.Schema(chi.URLParam(r, "group"))
		if err != nil {
			return httpx.ErrNotFound
		}
		w.Header().Set("Content-Type", "application/schema+json")
		_, err = w.Write(raw) //nolint:gosec // G705: an embedded schema file chosen from a fixed list, served as JSON
		return err
	}))
	// JOSENT Control
	r.Get("/v1/admin/audit", httpx.Handle(a.platformAudit))
	r.Get("/v1/admin/audit/verify", httpx.Handle(a.verifyAudit))
}

func tenantErr(err error) error {
	var inv *tenantconfig.InvalidError
	switch {
	case errors.Is(err, tenants.ErrForbidden):
		return httpx.ErrForbidden
	case errors.Is(err, tenants.ErrNotFound), errors.Is(err, tenantconfig.ErrNotFound), errors.Is(err, tenantconfig.ErrUnknownGroup):
		return httpx.ErrNotFound
	case errors.Is(err, tenants.ErrConflict):
		return httpx.E(http.StatusConflict, "conflict", "This already exists.")
	case errors.Is(err, tenants.ErrInvalid):
		return httpx.BadRequest(err.Error())
	case errors.As(err, &inv):
		e := httpx.E(http.StatusUnprocessableEntity, "invalid_configuration", err.Error())
		return e
	}
	return err
}

func ip(r *http.Request) string { return httpx.ClientIP(r.Context()) }

func (a *App) listTenants(w http.ResponseWriter, r *http.Request) error {
	p := identity.MustPrincipal(r)
	if r.URL.Query().Get("all") == "true" {
		all, err := a.Tenants.All(r.Context(), p)
		if err != nil {
			return tenantErr(err)
		}
		return httpx.JSON(w, http.StatusOK, all)
	}
	mine, err := a.Tenants.Mine(r.Context(), p.UserID)
	if err != nil {
		return err
	}
	return httpx.JSON(w, http.StatusOK, mine)
}

func (a *App) createTenant(w http.ResponseWriter, r *http.Request) error {
	var in struct {
		Type       string `json:"type"`
		Name       string `json:"name"`
		OwnerPhone string `json:"owner_phone"`
	}
	if err := httpx.Decode(r, &in); err != nil {
		return err
	}
	t, err := a.Tenants.Create(r.Context(), identity.MustPrincipal(r), in.Type, in.Name, in.OwnerPhone, ip(r))
	if err != nil {
		return tenantErr(err)
	}
	return httpx.JSON(w, http.StatusCreated, t)
}

func (a *App) getTenant(w http.ResponseWriter, r *http.Request) error {
	t, err := a.Tenants.Get(r.Context(), identity.MustPrincipal(r), chi.URLParam(r, "tid"))
	if err != nil {
		return tenantErr(err)
	}
	return httpx.JSON(w, http.StatusOK, t)
}

func (a *App) setTenantStatus(w http.ResponseWriter, r *http.Request) error {
	var in struct{ Status, Reason string }
	if err := httpx.Decode(r, &in); err != nil {
		return err
	}
	if err := a.Tenants.SetStatus(r.Context(), identity.MustPrincipal(r), chi.URLParam(r, "tid"), in.Status, in.Reason, ip(r)); err != nil {
		return tenantErr(err)
	}
	w.WriteHeader(http.StatusNoContent)
	return nil
}

func (a *App) listRoles(w http.ResponseWriter, r *http.Request) error {
	roles, err := a.Tenants.Roles(r.Context(), identity.MustPrincipal(r), chi.URLParam(r, "tid"))
	if err != nil {
		return tenantErr(err)
	}
	return httpx.JSON(w, http.StatusOK, roles)
}

func (a *App) saveRole(w http.ResponseWriter, r *http.Request) error {
	var in struct {
		Permissions []string `json:"permissions"`
	}
	if err := httpx.Decode(r, &in); err != nil {
		return err
	}
	role, err := a.Tenants.SaveRole(r.Context(), identity.MustPrincipal(r), chi.URLParam(r, "tid"), chi.URLParam(r, "name"), in.Permissions, ip(r))
	if err != nil {
		return tenantErr(err)
	}
	return httpx.JSON(w, http.StatusOK, role)
}

func (a *App) listMembers(w http.ResponseWriter, r *http.Request) error {
	m, err := a.Tenants.Members(r.Context(), identity.MustPrincipal(r), chi.URLParam(r, "tid"))
	if err != nil {
		return tenantErr(err)
	}
	return httpx.JSON(w, http.StatusOK, m)
}

func (a *App) addMember(w http.ResponseWriter, r *http.Request) error {
	var in struct {
		Phone   string     `json:"phone"`
		Role    string     `json:"role"`
		ValidTo *time.Time `json:"valid_to"`
	}
	if err := httpx.Decode(r, &in); err != nil {
		return err
	}
	m, err := a.Tenants.AddMember(r.Context(), identity.MustPrincipal(r), chi.URLParam(r, "tid"), in.Phone, in.Role, in.ValidTo, ip(r))
	if err != nil {
		return tenantErr(err)
	}
	return httpx.JSON(w, http.StatusCreated, m)
}

// scope reads ?hall=<id> (hall-level settings) or nothing (institution level).
func scope(r *http.Request) string {
	if h := r.URL.Query().Get("hall"); h != "" {
		return "hall:" + h
	}
	return ""
}

func (a *App) getConfig(w http.ResponseWriter, r *http.Request) error {
	tid, group := chi.URLParam(r, "tid"), chi.URLParam(r, "group")
	if err := a.Tenants.Authorize(r.Context(), identity.MustPrincipal(r), tid, "config.view"); err != nil {
		return tenantErr(err)
	}
	doc, versions, err := a.Config.Effective(r.Context(), tid, group, scope(r))
	if err != nil {
		return tenantErr(err)
	}
	return httpx.JSON(w, http.StatusOK, map[string]any{"group": group, "scope": scope(r), "effective": doc, "versions": versions})
}

func (a *App) publishConfig(w http.ResponseWriter, r *http.Request) error {
	tid, group := chi.URLParam(r, "tid"), chi.URLParam(r, "group")
	p := identity.MustPrincipal(r)
	if err := a.Tenants.Authorize(r.Context(), p, tid, "config."+group+".edit"); err != nil {
		return tenantErr(err)
	}
	var in struct {
		Document map[string]any `json:"document"`
		Comment  string         `json:"comment"`
	}
	if err := httpx.Decode(r, &in); err != nil {
		return err
	}
	v, err := a.Config.Publish(r.Context(), tid, group, scope(r), in.Document, in.Comment, p.UserID, ip(r))
	if err != nil {
		return tenantErr(err)
	}
	return httpx.JSON(w, http.StatusCreated, v)
}

func (a *App) configHistory(w http.ResponseWriter, r *http.Request) error {
	tid, group := chi.URLParam(r, "tid"), chi.URLParam(r, "group")
	if err := a.Tenants.Authorize(r.Context(), identity.MustPrincipal(r), tid, "config.view"); err != nil {
		return tenantErr(err)
	}
	h, err := a.Config.History(r.Context(), tid, group, scope(r))
	if err != nil {
		return tenantErr(err)
	}
	return httpx.JSON(w, http.StatusOK, h)
}

func (a *App) restoreConfig(w http.ResponseWriter, r *http.Request) error {
	tid, group := chi.URLParam(r, "tid"), chi.URLParam(r, "group")
	p := identity.MustPrincipal(r)
	if err := a.Tenants.Authorize(r.Context(), p, tid, "config."+group+".edit"); err != nil {
		return tenantErr(err)
	}
	ver, err := strconv.Atoi(chi.URLParam(r, "v"))
	if err != nil {
		return httpx.BadRequest("version must be a number")
	}
	v, err := a.Config.Restore(r.Context(), tid, group, scope(r), ver, p.UserID, ip(r))
	if err != nil {
		return tenantErr(err)
	}
	return httpx.JSON(w, http.StatusCreated, v)
}

// simulateWorkflow shows which steps a sample request would go through, using
// the given (unpublished) definition or the active configuration.
func (a *App) simulateWorkflow(w http.ResponseWriter, r *http.Request) error {
	tid := chi.URLParam(r, "tid")
	if err := a.Tenants.Authorize(r.Context(), identity.MustPrincipal(r), tid, "config.view"); err != nil {
		return tenantErr(err)
	}
	var in struct {
		Definition *workflow.Definition `json:"definition"`
		Facts      map[string]any       `json:"facts"`
	}
	if err := httpx.Decode(r, &in); err != nil {
		return err
	}
	name := "draft"
	def := in.Definition
	if def == nil {
		wc, err := a.Config.Workflows(r.Context(), tid, scope(r))
		if err != nil {
			return tenantErr(err)
		}
		n, d, ok := wc.Pick(in.Facts)
		if !ok {
			return httpx.E(http.StatusUnprocessableEntity, "no_workflow", "No workflow applies to this request.")
		}
		name, def = n, &d
	}
	if err := def.Validate(); err != nil {
		return httpx.E(http.StatusUnprocessableEntity, "invalid_workflow", err.Error())
	}
	return httpx.JSON(w, http.StatusOK, map[string]any{"workflow": name, "steps": workflow.Simulate(*def, in.Facts, time.Now())})
}

func (a *App) tenantAudit(w http.ResponseWriter, r *http.Request) error {
	tid := chi.URLParam(r, "tid")
	if err := a.Tenants.Authorize(r.Context(), identity.MustPrincipal(r), tid, "audit.view"); err != nil {
		return tenantErr(err)
	}
	return a.listAudit(w, r, tid)
}

func (a *App) platformAudit(w http.ResponseWriter, r *http.Request) error {
	if !identity.MustPrincipal(r).IsPlatformAdmin {
		return httpx.ErrForbidden
	}
	return a.listAudit(w, r, "")
}

func (a *App) listAudit(w http.ResponseWriter, r *http.Request, tenantID string) error {
	before, _ := strconv.ParseInt(r.URL.Query().Get("before"), 10, 64)
	limit, _ := strconv.Atoi(r.URL.Query().Get("limit"))
	var recs []audit.Record
	err := db.InPlatform(r.Context(), a.DB, func(tx pgx.Tx) error {
		var err error
		recs, err = audit.List(r.Context(), tx, tenantID, before, limit)
		return err
	})
	if err != nil {
		return err
	}
	return httpx.JSON(w, http.StatusOK, recs)
}

func (a *App) verifyAudit(w http.ResponseWriter, r *http.Request) error {
	if !identity.MustPrincipal(r).IsPlatformAdmin {
		return httpx.ErrForbidden
	}
	var broken int64
	err := db.InPlatform(r.Context(), a.DB, func(tx pgx.Tx) error {
		var err error
		broken, err = audit.Verify(r.Context(), tx)
		return err
	})
	if err != nil {
		return err
	}
	return httpx.JSON(w, http.StatusOK, map[string]any{"intact": broken == 0, "first_broken_seq": broken, "checked_at": time.Now().UTC()})
}

// devRoutes exist only when APP_ENV=dev: read sent messages (e.g. OTP codes)
// and play the payer's part in sandbox payments.
func (a *App) devRoutes(r chi.Router) {
	r.Get("/dev/outbox", httpx.Handle(func(w http.ResponseWriter, r *http.Request) error {
		msgs, err := notifications.Outbox(r.Context(), a.Redis)
		if err != nil {
			return err
		}
		return httpx.JSON(w, http.StatusOK, msgs)
	}))
	if a.Sandbox == nil {
		return
	}
	r.Post("/dev/sandbox/payments/{ref}/{decision}", httpx.Handle(func(w http.ResponseWriter, r *http.Request) error {
		d := chi.URLParam(r, "decision")
		if d != "approve" && d != "decline" {
			return httpx.BadRequest("decision must be approve or decline")
		}
		if err := a.Sandbox.Complete(r.Context(), chi.URLParam(r, "ref"), d == "approve"); err != nil {
			return httpx.BadRequest(err.Error())
		}
		return httpx.JSON(w, http.StatusOK, map[string]any{"ok": true})
	}))
}
