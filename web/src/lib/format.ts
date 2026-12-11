import type { EventType } from "./api-types-lite";

// Event times are shown in Cameroon time, whatever the visitor's device says.
const tz = "Africa/Douala";
export const longDay = new Intl.DateTimeFormat("fr-FR", { timeZone: tz, weekday: "long", day: "numeric", month: "long", year: "numeric" });
export const hour = new Intl.DateTimeFormat("fr-FR", { timeZone: tz, hour: "2-digit", minute: "2-digit" });
export const shortDay = new Intl.DateTimeFormat("fr-FR", { timeZone: tz, weekday: "short", day: "numeric", month: "short" });
const dayNum = new Intl.DateTimeFormat("fr-FR", { timeZone: tz, day: "numeric" });
const monthShort = new Intl.DateTimeFormat("fr-FR", { timeZone: tz, month: "short" });

/** "sam. 14 févr. · 18:00". */
export const when = (iso: string) => `${shortDay.format(new Date(iso))} · ${hour.format(new Date(iso))}`;
export const badgeDay = (iso: string) => dayNum.format(new Date(iso));
export const badgeMonth = (iso: string) => monthShort.format(new Date(iso)).replace(".", "").toUpperCase();

export const typeLabel: Record<EventType, string> = {
  wedding: "Mariage", dot: "Dot", birthday: "Anniversaire", baptism: "Baptême",
  funeral: "Obsèques", corporate: "Entreprise", other: "Autre",
};

/** The cover colours of each kind of event (as in the app). */
export const typeGradient: Record<EventType, string> = {
  wedding: "from-[#7B4FD6] to-[#E0569B]",
  dot: "from-[#5B34B5] to-[#F5A524]",
  birthday: "from-[#F26B5B] to-[#F5A524]",
  baptism: "from-[#2F80ED] to-[#56CCF2]",
  funeral: "from-[#3B3355] to-[#6E6490]",
  corporate: "from-[#1F3B73] to-[#2FB5A3]",
  other: "from-[#2D1B55] to-[#7B4FD6]",
};

export const rsvpLabel = { pending: "En attente", attending: "Confirmé", declined: "Décliné" } as const;
export const rsvpTone = {
  pending: "bg-gold-fixed text-gold-deep",
  attending: "bg-success-fixed/70 text-success",
  declined: "bg-danger-fixed text-danger",
} as const;

/** "à 3 km", "tout près", or nothing. */
export function distance(km: number | null | undefined) {
  if (km == null) return "";
  if (km < 1) return "tout près";
  return `à ${km < 10 ? String(Math.round(km * 10) / 10).replace(".", ",") : Math.round(km)} km`;
}

/** Not over yet: active, and started less than 6 hours ago (or later). */
export function isUpcoming(e: { starts_at: string | null; status: string }) {
  return e.status === "active" && (!e.starts_at || Date.parse(e.starts_at) > Date.now() - 6 * 3600_000);
}

export const plural = (n: number, one: string, many: string) => `${n} ${n > 1 ? many : one}`;

/** "BA" for "Brenda Ateba". */
export function initials(name: string) {
  return name.trim().split(/\s+/).slice(0, 2).map((w) => w[0]?.toUpperCase() ?? "").join("");
}

/**
 * A datetime-local value ("2027-02-14T10:00", typed as Cameroon time) as an
 * instant. Cameroon is UTC+1 all year (no daylight saving).
 */
export const fromCameroonLocal = (v: string) => new Date(`${v}:00+01:00`).toISOString();
