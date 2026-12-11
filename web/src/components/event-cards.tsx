import Link from "next/link";
import type { Event, Participation, PublicEvent } from "@/lib/api";
import { badgeDay, badgeMonth, distance, plural, rsvpLabel, rsvpTone, typeGradient, typeLabel, when } from "@/lib/format";
import type { EventType } from "@/lib/api-types-lite";
import { Icon } from "./icons";

/** A gradient tile with the kind's icon and soft light circles. */
export function TypeCover({ type, className = "h-32", children, big = false }: { type: EventType; className?: string; children?: React.ReactNode; big?: boolean }) {
  return (
    <div className={`relative overflow-hidden bg-gradient-to-br ${typeGradient[type]} ${className}`}>
      <span className="absolute -right-8 -top-8 size-32 rounded-full bg-white/15" aria-hidden />
      <span className="absolute -bottom-10 -left-6 size-28 rounded-full bg-white/10" aria-hidden />
      <Icon name={type} className={`absolute bottom-3 right-4 text-white/90 ${big ? "size-16" : "size-10"}`} />
      {children}
    </div>
  );
}

function DateBadge({ iso, muted = false }: { iso: string | null; muted?: boolean }) {
  return (
    <div className={`grid w-16 shrink-0 place-items-center rounded-2xl py-2 ${muted ? "bg-surface-high text-ink-muted" : "bg-gradient-to-br from-[#7B4BD6] to-[#4A2A8F] text-white shadow-[0_10px_20px_-12px_rgb(98_51_188/0.9)]"}`}>
      <span className="font-display text-2xl font-extrabold leading-none">{iso ? badgeDay(iso) : "–"}</span>
      {iso && <span className="mt-1 text-[11px] font-bold tracking-wide opacity-85">{badgeMonth(iso)}</span>}
    </div>
  );
}

/** A public event in a list: cover with its date, then title, place, attendance. */
export function PublicEventCard({ event, delay = 0 }: { event: PublicEvent; delay?: number }) {
  const place = event.parts[0]?.place;
  const full = event.spots_left === 0;
  return (
    <Link href={`/e/${event.id}`} style={{ animationDelay: `${delay}ms` }}
      className="group block animate-rise overflow-hidden rounded-[var(--radius-card)] bg-white shadow-[var(--shadow-card)] ring-1 ring-black/5 transition duration-300 hover:-translate-y-1 hover:shadow-[0_22px_44px_-20px_rgb(98_51_188/0.5)]">
      <TypeCover type={event.type} className="h-32 transition duration-500 group-hover:saturate-150">
        {event.starts_at && (
          <span className="glass absolute left-3 top-3 px-2.5 py-1 text-[11px] font-extrabold uppercase tracking-wide text-white">{when(event.starts_at)}</span>
        )}
      </TypeCover>
      <div className="p-4">
        <h3 className="line-clamp-2 font-display text-lg font-bold leading-snug">{event.title}</h3>
        <p className="mt-1 flex items-center gap-1 truncate text-sm text-ink-muted">
          <Icon name="place" className="size-4 shrink-0 text-primary" />
          <span className="truncate">{[place, event.city.name, distance(event.distance_km)].filter(Boolean).join(" · ")}</span>
        </p>
        <div className="mt-3 flex items-center justify-between gap-2">
          <span className="flex items-center gap-1 text-xs font-semibold text-ink-muted">
            <Icon name="people" className="size-4" /> {event.going === 0 ? "Soyez le premier" : plural(event.going, "participant", "participants")}
          </span>
          {event.spots_left != null && (
            <span className={`pill ${full ? "bg-danger-fixed text-danger" : "bg-gold-fixed text-gold-deep"}`}>
              {full ? "Complet" : plural(event.spots_left, "place restante", "places restantes")}
            </span>
          )}
        </div>
      </div>
    </Link>
  );
}

/** One of my events: date, title, first place and reply progress. */
export function MyEventCard({ event, delay = 0 }: { event: Event; delay?: number }) {
  const s = event.stats;
  const rate = s.guests ? Math.round(((s.attending + s.declined) / s.guests) * 100) : 0;
  const cancelled = event.status === "cancelled";
  return (
    <Link href={`/evenements/${event.id}`} style={{ animationDelay: `${delay}ms` }}
      className="group flex animate-rise gap-4 rounded-[var(--radius-card)] bg-white p-4 shadow-[var(--shadow-card)] ring-1 ring-black/5 transition duration-300 hover:-translate-y-0.5 hover:shadow-[0_18px_40px_-18px_rgb(98_51_188/0.45)]">
      <DateBadge iso={event.starts_at} muted={cancelled} />
      <div className="min-w-0 flex-1">
        <div className="flex flex-wrap gap-1.5">
          <span className="pill bg-primary-fixed text-primary">{typeLabel[event.type]}</span>
          {event.visibility === "public" && <span className="pill bg-success-fixed/70 text-success">Public{event.city ? ` · ${event.city.name}` : ""}</span>}
          {cancelled && <span className="pill bg-danger-fixed text-danger">Annulé</span>}
        </div>
        <h3 className="mt-1.5 truncate font-display text-lg font-bold">{event.title}</h3>
        {event.starts_at && (
          <p className="truncate text-sm text-ink-muted">{[when(event.starts_at), event.parts[0]?.place].filter(Boolean).join(" · ")}</p>
        )}
        <div className="mt-3 h-1.5 overflow-hidden rounded-full bg-surface-high">
          <div className="h-full rounded-full bg-gradient-to-r from-primary to-primary-container transition-[width] duration-700" style={{ width: `${rate}%` }} />
        </div>
        <p className="mt-1.5 text-xs font-semibold text-ink-muted">
          {s.guests === 0 ? "Aucun invité" : plural(s.guests, "invité", "invités")} · {s.attending === 0 ? "aucune confirmation" : plural(s.attending, "confirmé", "confirmés")}
        </p>
      </div>
    </Link>
  );
}

/** An event I attend: public events open their page, invitations the guest page. */
export function ParticipationCard({ item, delay = 0 }: { item: Participation; delay?: number }) {
  const e = item.event;
  const cancelled = e.status === "cancelled";
  const href = e.visibility === "public" ? `/e/${e.id}` : `/i/${item.invite_code}`;
  return (
    <Link href={href} style={{ animationDelay: `${delay}ms` }}
      className="group flex animate-rise gap-4 rounded-[var(--radius-card)] bg-white p-4 shadow-[var(--shadow-card)] ring-1 ring-black/5 transition duration-300 hover:-translate-y-0.5 hover:shadow-[0_18px_40px_-18px_rgb(98_51_188/0.45)]">
      <TypeCover type={e.type} className="h-16 w-16 shrink-0 rounded-2xl [&>svg]:bottom-auto [&>svg]:right-auto [&>svg]:left-1/2 [&>svg]:top-1/2 [&>svg]:size-7 [&>svg]:-translate-x-1/2 [&>svg]:-translate-y-1/2" />
      <div className="min-w-0 flex-1">
        <div className="flex flex-wrap gap-1.5">
          <span className="pill bg-primary-fixed text-primary">{e.visibility === "public" ? "Public" : "Invitation"}</span>
          <span className={`pill ${cancelled ? "bg-danger-fixed text-danger" : rsvpTone[item.rsvp_status]}`}>{cancelled ? "Annulé" : rsvpLabel[item.rsvp_status]}</span>
        </div>
        <h3 className="mt-1.5 truncate font-display text-lg font-bold">{e.title}</h3>
        <p className="truncate text-sm text-ink-muted">{[e.starts_at && when(e.starts_at), `Par ${e.host}`, e.city?.name].filter(Boolean).join(" · ")}</p>
      </div>
    </Link>
  );
}
