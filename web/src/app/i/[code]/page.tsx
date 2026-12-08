import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { Suspense } from "react";
import { connection } from "next/server";
import { Page } from "@/components/page";
import { api, ApiError, type EventPart, type Invitation } from "@/lib/api";
import { RsvpForm } from "./rsvp-form";

// A personal page: never indexed, never shared through caches.
export const metadata: Metadata = { title: "Votre invitation · JOSENT", robots: { index: false, follow: false } };

const typeLabel: Record<Invitation["event"]["type"], string> = {
  wedding: "Mariage", dot: "Dot", birthday: "Anniversaire", baptism: "Baptême",
  funeral: "Obsèques", corporate: "Événement d'entreprise", other: "Invitation",
};

// Event times are shown in Cameroon time, whatever the visitor's device says.
const day = new Intl.DateTimeFormat("fr-FR", { timeZone: "Africa/Douala", weekday: "long", day: "numeric", month: "long", year: "numeric" });
const time = new Intl.DateTimeFormat("fr-FR", { timeZone: "Africa/Douala", hour: "2-digit", minute: "2-digit" });

export default function InvitationPage({ params }: PageProps<"/i/[code]">) {
  return (
    <Page>
      <div className="mx-auto max-w-lg pt-8">
        <Suspense fallback={<div className="h-[32rem] animate-pulse rounded-[2rem] bg-surface-low" aria-busy="true" />}>
          <InvitationCard params={params} />
        </Suspense>
      </div>
    </Page>
  );
}

async function InvitationCard({ params }: { params: PageProps<"/i/[code]">["params"] }) {
  await connection();
  const { code } = await params;
  if (!/^[a-z2-9]{12}$/.test(code)) notFound();
  let inv: Invitation;
  try {
    inv = await api<Invitation>(`/v1/invitations/${code}`);
  } catch (e) {
    if (e instanceof ApiError && e.status === 404) notFound();
    throw e;
  }
  const { event, guest } = inv;
  const cancelled = event.status === "cancelled";

  return (
    <article className="animate-rise overflow-hidden rounded-[2rem] bg-white shadow-[0_30px_70px_-35px_rgb(98_51_188/0.55)] ring-1 ring-black/5">
      <header className="relative overflow-hidden bg-gradient-to-br from-[#2D1B55] via-[#4A2A8F] to-primary-container px-6 pb-10 pt-8 text-center text-white">
        <span className="pointer-events-none absolute -left-16 -top-16 size-56 rounded-full bg-[#B48CFF]/35 blur-3xl" aria-hidden />
        <span className="pointer-events-none absolute -right-10 bottom-0 size-44 rounded-full bg-gold/25 blur-3xl" aria-hidden />
        <p className="relative text-xs font-bold uppercase tracking-[0.3em] text-white/75">{typeLabel[event.type]}</p>
        <h1 className="relative mt-3 font-display text-4xl font-semibold italic leading-tight text-gold-fixed">{event.title}</h1>
        <p className="relative mt-4 text-sm text-white/85">
          {guest.name}, {event.host ? <><strong className="font-semibold text-white">{event.host}</strong> vous invite</> : "vous êtes invité(e)"}
          {guest.places > 1 ? ` (${guest.places} personnes).` : "."}
        </p>
      </header>

      <div className="space-y-7 px-6 py-7">
        {cancelled && (
          <p role="alert" className="rounded-2xl bg-danger-fixed px-4 py-3 text-center text-sm font-semibold text-danger">
            Cet événement a été annulé par les hôtes.
          </p>
        )}
        {event.message && <p className="text-center leading-relaxed text-ink-muted">« {event.message} »</p>}

        <section aria-labelledby="programme">
          <h2 id="programme" className="text-xs font-bold uppercase tracking-[0.14em] text-primary">Programme</h2>
          <ol className="mt-3 space-y-3">
            {event.parts.map((p, i) => <Part key={i} part={p} />)}
          </ol>
          {guest.table && <p className="mt-3 text-sm text-ink-muted">Votre table : <strong className="text-ink">{guest.table}</strong></p>}
        </section>

        {!cancelled && (
          <section aria-labelledby="rsvp" className="border-t border-black/5 pt-6">
            <h2 id="rsvp" className="sr-only">Votre réponse</h2>
            <RsvpForm code={code} maxPlaces={guest.places}
              initial={{ status: guest.rsvp_status, places: guest.rsvp_places, note: guest.rsvp_note }} />
          </section>
        )}
      </div>
    </article>
  );
}

function Part({ part }: { part: EventPart }) {
  const start = new Date(part.starts_at);
  return (
    <li className="flex gap-4 rounded-2xl bg-surface-low p-4">
      <div className="w-14 shrink-0 text-center">
        <p className="font-display text-lg font-bold text-primary">{time.format(start)}</p>
      </div>
      <div className="min-w-0">
        <p className="font-semibold">{part.name}</p>
        <p className="text-sm text-ink-muted">{day.format(start)}</p>
        {part.place && <p className="mt-0.5 text-sm text-ink-muted">{part.place}</p>}
      </div>
    </li>
  );
}
