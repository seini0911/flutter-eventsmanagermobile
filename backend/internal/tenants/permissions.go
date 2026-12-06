package tenants

import "slices"

// Catalogue is the fixed list of permissions. Institutions build their own
// roles from it (docs/spec/02-configuration.md, "Roles & permissions").
// Adding a permission is a code change; combining them into roles is not.
var Catalogue = []Permission{
	{"tenant.settings.edit", "Edit the institution's profile and modules"},
	{"members.manage", "Invite people, assign roles and delegations"},
	{"roles.manage", "Create and edit roles"},
	{"config.view", "View configuration and its history"},
	{"config.branding.edit", "Edit branding"},
	{"config.booking.edit", "Edit booking rules"},
	{"config.pricing.edit", "Edit pricing"},
	{"config.payment.edit", "Edit payment routing"},
	{"config.workflow.edit", "Edit approval workflows"},
	{"config.notifications.edit", "Edit notification settings"},
	{"hall.edit", "Create and edit halls"},
	{"booking.view", "View booking requests"},
	{"booking.approve", "Act on approval steps"},
	{"payment.view", "View payments and receipts"},
	{"report.export", "Export reports"},
	{"audit.view", "View the institution's audit log"},
}

type Permission struct {
	Key         string `json:"key"`
	Description string `json:"description"`
}

func validPermission(p string) bool {
	return slices.ContainsFunc(Catalogue, func(c Permission) bool { return c.Key == p })
}

func allPermissions() []string {
	out := make([]string, len(Catalogue))
	for i, p := range Catalogue {
		out[i] = p.Key
	}
	return out
}
