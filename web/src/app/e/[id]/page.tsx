import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { Suspense } from "react";
import { connection } from "next/server";
import { TypeCover } from "@/components/event-cards";
import { Icon } from "@/components/icons";
import { Page } from "@/components/page";
import { api, ApiError, type Participation, type PublicEvent } from "@/lib/api";
import { hour, longDay, plural, typeLabel } from "@/lib/format";
import { accessToken, currentUser } from "@/lib/session";
import { JoinPanel } from "./join";

export const metadata: Metadata = { title: "Événement" };

export default function PublicEventPage({ params }: PageProps<"/e/[id]">) {
  return (
    <Page>
      <Suspense fallback={<div className="mt-6 h-[36rem] animate-pulse rounded-[2rem] bg-surface-low" aria-busy="true" />}>
        <PublicEventView params={params} />
      </Suspense>
    </Page>
  );
}

async function PublicEventView({ params }: { params: PageProps<"/e/[id]">["params"] }) {
  await connection();
  const { id } = await params;
  if (!/^[0-9a-f-]{36}$/.test(id)) notFound();
  let event: PublicEvent;
  try {
    event = await api<PublicEvent>(`/v1/discover/${id}`);
  } catch (e) {
    if (e instanceof ApiError && (e.status === 404 || e.status === 400)) notFound();
    throw e;
  }
  const user = await currentUser();
  const token = user ? await accessToken() : undefined;
  // Am I going? My participations say so (public events joined, invitations).
  const mine = token
    ? (await api<Participation[]>("/v1/participations", { token }).catch(() => [] as Participation[])).find((p) => p.event.id === id)
    : undefined;
  const going = mine?.rsvp_status === "attending" ? mine.rsvp_places : 0;
  const cancelled = event.status === "cancelled";
  const first = event.parts[0];
  const filled = event.capacity ? Math.min(100, Math.round((event.going / event.capacity) * 100)) : 0;

  return (
    <article className="mx-auto mt-6 max-w-4xl">
      <TypeCover type={event.type} big className="h-64 animate-rise rounded-[2rem] sm:h-80">
        <div className="aurora-grid absolute inset-0" aria-hidden />
        <Link href="/decouvrir" className="glass absolute left-4 top-4 grid size-11 place-items-center text-white transition hover:bg-white/25" aria-label="Retour à Découvrir">
          <Icon name="back" />
        </Link>
        <div className="absolute inset-x-6 bottom-6 sm:inset-x-10 sm:bottom-9">
          <p className="pill glass text-[11px] uppercase tracking-[0.16em] text-white"><span className="pulse-dot" aria-hidden /> {typeLabel[event.type]}</p>
          <h1 className="mt-3 max-w-[80%] font-display text-3xl font-extrabold leading-tight text-white drop-shadow sm:text-5xl">{event.title}</h1>
        </div>
      </TypeCover>

      {/* Phones: facts, then joining, then the rest. Wide screens: joining in a side column. */}
      <div className="mt-6 grid gap-6 lg:grid-cols-[1fr_340px] lg:items-start">
        <div className="space-y-6 lg:col-start-1">
          {cancelled && <p role="alert" className="rounded-2xl bg-danger-fixed px-4 py-3 font-semibold text-danger">Cet événement a été annulé par ses organisateurs.</p>}
          <section className="card animate-rise space-y-4 [animation-delay:60ms]">
            {first && <Info icon="calendar" title={longDay.format(new Date(first.starts_at))} text={hour.format(new Date(first.starts_at))} />}
            <Info icon="place" title={first?.place || event.city.name} text={[first?.place ? event.city.name : "", event.distance_km != null ? `à ${Math.round(event.distance_km)} km` : ""].filter(Boolean).join(" · ")} />
            <Info icon="person" title={`Par ${event.host}`} />
          </section>
        </div>

        <aside className="lg:sticky lg:top-24 lg:col-start-2 lg:row-span-2 lg:row-start-1">
          <div className="card animate-rise [animation-delay:100ms]">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <p className="flex items-center gap-2 whitespace-nowrap font-display text-lg font-bold">
                <Icon name="people" className="size-5 text-primary" />
                {event.going === 0 ? "Soyez le premier" : plural(event.going, "participant", "participants")}
              </p>
              {event.spots_left != null && (
                <span className={`pill ${event.spots_left === 0 ? "bg-danger-fixed text-danger" : "bg-gold-fixed text-gold-deep"}`}>
                  {event.spots_left === 0 ? "Complet" : plural(event.spots_left, "place restante", "places restantes")}
                </span>
              )}
            </div>
            {event.capacity != null && (
              <div className="mt-3 h-2 overflow-hidden rounded-full bg-surface-high">
                <div className="h-full rounded-full bg-gradient-to-r from-primary to-primary-container" style={{ width: `${filled}%` }} />
              </div>
            )}
            <div className="mt-5">
              {cancelled ? null : user ? (
                <JoinPanel id={id} going={going} full={event.spots_left === 0} max={Math.min(10, (event.spots_left ?? 10) + going)} />
              ) : (
                <Link href={`/connexion?next=${encodeURIComponent(`/e/${id}`)}`} className="btn-primary w-full">Se connecter pour participer</Link>
              )}
            </div>
          </div>
        </aside>

        <div className="space-y-6 lg:col-start-1">
          {event.message && (
            <section className="animate-rise [animation-delay:120ms]">
              <h2 className="font-display text-xl font-bold">Le mot des organisateurs</h2>
              <p className="mt-2 whitespace-pre-line leading-relaxed text-ink-muted">{event.message}</p>
            </section>
          )}

          {event.parts.length > 1 && (
            <section className="animate-rise [animation-delay:160ms]">
              <h2 className="font-display text-xl font-bold">Programme</h2>
              <ol className="relative mt-4 space-y-4 border-l-2 border-primary-fixed pl-6">
                {event.parts.map((p, i) => (
                  <li key={i} className="relative">
                    <span className="absolute -left-[33px] top-1 size-4 rounded-full border-4 border-surface bg-primary" aria-hidden />
                    <p className="font-display font-bold text-primary">{hour.format(new Date(p.starts_at))} · {longDay.format(new Date(p.starts_at))}</p>
                    <p className="font-semibold">{p.name}</p>
                    {p.place && <p className="text-sm text-ink-muted">{p.place}</p>}
                  </li>
                ))}
              </ol>
            </section>
          )}
        </div>

      </div>
    </article>
  );
}

function Info({ icon, title, text }: { icon: "calendar" | "place" | "person"; title: string; text?: string }) {
  return (
    <div className="flex items-center gap-4">
      <span className="grid size-11 shrink-0 place-items-center rounded-2xl bg-primary-fixed text-primary"><Icon name={icon} /></span>
      <div className="min-w-0">
        <p className="font-semibold first-letter:uppercase">{title}</p>
        {text && <p className="text-sm text-ink-muted">{text}</p>}
      </div>
    </div>
  );
}
