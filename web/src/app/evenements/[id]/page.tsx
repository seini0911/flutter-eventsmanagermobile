import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { Suspense } from "react";
import { headers } from "next/headers";
import { GlassStat } from "@/components/aurora";
import { TypeCover } from "@/components/event-cards";
import { Icon } from "@/components/icons";
import { Page } from "@/components/page";
import { api, ApiError, type Event, type Guest } from "@/lib/api";
import { hour, longDay, plural, rsvpLabel, rsvpTone, typeLabel } from "@/lib/format";
import { requireUser } from "@/lib/session";
import { cancelEvent, removeGuest } from "./actions";
import { AddGuest, CancelButton, CopyLink } from "./client";

export const metadata: Metadata = { title: "Mon événement", robots: { index: false } };

export default function EventPage({ params }: PageProps<"/evenements/[id]">) {
  return (
    <Page>
      <Suspense fallback={<div className="mt-6 h-[36rem] animate-pulse rounded-[2rem] bg-surface-low" aria-busy="true" />}>
        <EventView params={params} />
      </Suspense>
    </Page>
  );
}

async function EventView({ params }: { params: PageProps<"/evenements/[id]">["params"] }) {
  const { id } = await params;
  if (!/^[0-9a-f-]{36}$/.test(id)) notFound();
  const { token } = await requireUser(`/evenements/${id}`);
  let event: Event, guests: Guest[];
  try {
    [event, guests] = await Promise.all([api<Event>(`/v1/events/${id}`, { token }), api<Guest[]>(`/v1/events/${id}/guests`, { token })]);
  } catch (e) {
    if (e instanceof ApiError && (e.status === 404 || e.status === 400)) notFound();
    throw e;
  }
  // Links are built on the address the organiser is using.
  const h = await headers();
  const origin = `${h.get("x-forwarded-proto") ?? "http"}://${h.get("x-forwarded-host") ?? h.get("host")}`;
  const s = event.stats;
  const cancelled = event.status === "cancelled";

  return (
    <div className="mt-6">
      <TypeCover type={event.type} big className="animate-rise rounded-[2rem] px-5 pb-6 pt-5 sm:px-10 sm:pb-9">
        <div className="aurora-grid absolute inset-0" aria-hidden />
        <div className="relative">
          <div className="flex items-center justify-between gap-3">
            <Link href="/evenements" className="glass grid size-11 place-items-center text-white transition hover:bg-white/25" aria-label="Retour à mes événements"><Icon name="back" /></Link>
            <div className="flex flex-wrap justify-end gap-2">
              <span className="pill glass text-white">{typeLabel[event.type]}</span>
              <span className="pill glass text-white"><Icon name={event.visibility === "public" ? "globe" : "lock"} className="size-3.5" /> {event.visibility === "public" ? `Public${event.city ? ` · ${event.city.name}` : ""}` : "Privé"}</span>
              {cancelled && <span className="pill bg-danger-fixed text-danger">Annulé</span>}
            </div>
          </div>
          <h1 className="mt-10 max-w-[85%] font-display text-3xl font-extrabold leading-tight text-white drop-shadow sm:text-5xl">{event.title}</h1>
          {event.starts_at && <p className="mt-2 font-semibold text-white/85 first-letter:uppercase">{longDay.format(new Date(event.starts_at))} · {hour.format(new Date(event.starts_at))}</p>}
          <div className="mt-6 grid grid-cols-2 gap-2 sm:grid-cols-4 sm:gap-3">
            <GlassStat value={s.guests} label="Invités" />
            <GlassStat value={s.attending_places} label="Places confirmées" accent />
            <GlassStat value={s.pending} label="En attente" />
            <GlassStat value={s.declined} label="Déclinés" />
          </div>
        </div>
      </TypeCover>

      <div className="mt-6 grid gap-6 lg:grid-cols-[1fr_360px]">
        <section className="animate-rise [animation-delay:80ms]" aria-labelledby="guests">
          <div className="flex items-baseline justify-between">
            <h2 id="guests" className="font-display text-2xl font-extrabold">Invités</h2>
            <span className="text-sm font-semibold text-ink-muted">{plural(s.places, "place", "places")} prévues</span>
          </div>
          {guests.length === 0 ? (
            <p className="mt-4 rounded-2xl bg-surface-low px-4 py-6 text-center text-ink-muted">Pas encore d&apos;invités. Ajoutez-les : chacun reçoit son lien personnel pour répondre.</p>
          ) : (
            <ul className="mt-4 space-y-2">
              {guests.map((g, i) => (
                <li key={g.id} style={{ animationDelay: `${Math.min(i, 10) * 30}ms` }} className="flex animate-rise flex-wrap items-center gap-3 rounded-2xl bg-white p-3 shadow-[var(--shadow-card)] ring-1 ring-black/5">
                  <span className="grid size-10 shrink-0 place-items-center rounded-full bg-primary-fixed font-display text-sm font-bold text-primary">{g.name.slice(0, 1).toUpperCase()}</span>
                  <div className="min-w-0 flex-1 basis-[calc(100%-3.25rem)] sm:basis-0">
                    <p className="truncate font-semibold">{g.name}</p>
                    <p className="truncate text-xs text-ink-muted">{[g.phone, g.category, plural(g.places, "place", "places")].filter(Boolean).join(" · ")}</p>
                  </div>
                  <span className={`pill ml-[3.25rem] sm:ml-0 ${rsvpTone[g.rsvp_status]}`}>{rsvpLabel[g.rsvp_status]}{g.rsvp_status === "attending" && g.rsvp_places > 1 ? ` · ${g.rsvp_places}` : ""}</span>
                  <div className="ml-auto flex items-center gap-1">
                    <CopyLink url={`${origin}/i/${g.invite_code}`} name={g.name} title={event.title} phone={g.phone} />
                    {!cancelled && (
                      <form action={removeGuest}>
                        <input type="hidden" name="id" value={id} /><input type="hidden" name="gid" value={g.id} />
                        <button aria-label={`Retirer ${g.name}`} className="grid size-9 place-items-center rounded-full text-ink-muted transition hover:bg-danger-fixed hover:text-danger"><Icon name="close" className="size-4" /></button>
                      </form>
                    )}
                  </div>
                </li>
              ))}
            </ul>
          )}
        </section>

        <aside className="space-y-6 lg:sticky lg:top-24 lg:self-start">
          {!cancelled && <AddGuest id={id} />}
          <section className="card animate-rise [animation-delay:160ms]">
            <h2 className="font-display text-lg font-bold">Programme</h2>
            <ol className="mt-3 space-y-3">
              {event.parts.map((p, i) => (
                <li key={i} className="flex gap-3">
                  <span className="w-12 shrink-0 font-display font-bold text-primary">{hour.format(new Date(p.starts_at))}</span>
                  <div className="min-w-0">
                    <p className="font-semibold">{p.name}</p>
                    <p className="text-xs text-ink-muted first-letter:uppercase">{longDay.format(new Date(p.starts_at))}{p.place ? ` · ${p.place}` : ""}</p>
                  </div>
                </li>
              ))}
            </ol>
            {event.visibility === "public" && !cancelled && (
              <Link href={`/e/${event.id}`} className="btn-ghost mt-5 w-full"><Icon name="globe" /> Voir la page publique</Link>
            )}
          </section>
          {!cancelled && (
            <form action={cancelEvent} className="text-center">
              <input type="hidden" name="id" value={id} />
              <CancelButton />
            </form>
          )}
        </aside>
      </div>
    </div>
  );
}
