import type { Metadata } from "next";
import Link from "next/link";
import { Suspense } from "react";
import { AuroraHeader, GlassStat, GlassTabs } from "@/components/aurora";
import { Empty } from "@/components/empty";
import { MyEventCard, ParticipationCard } from "@/components/event-cards";
import { Icon } from "@/components/icons";
import { Page } from "@/components/page";
import { api, type Event, type Participation } from "@/lib/api";
import { isUpcoming } from "@/lib/format";
import { requireUser } from "@/lib/session";

export const metadata: Metadata = { title: "Mes événements" };

export default function MyEventsPage({ searchParams }: PageProps<"/evenements">) {
  return (
    <Page>
      <Suspense fallback={<div className="mt-6 h-80 animate-pulse rounded-[2rem] bg-surface-high" aria-busy="true" />}>
        <MyEvents searchParams={searchParams} />
      </Suspense>
    </Page>
  );
}

async function MyEvents({ searchParams }: { searchParams: PageProps<"/evenements">["searchParams"] }) {
  const attending = (await searchParams).vue === "participe";
  const { user, token } = await requireUser(attending ? "/evenements?vue=participe" : "/evenements");
  const [events, participations] = await Promise.all([
    api<Event[]>("/v1/events", { token }),
    api<Participation[]>("/v1/participations", { token }),
  ]);
  const upcoming = isUpcoming;
  const mine = { next: events.filter(upcoming), past: events.filter((e) => !upcoming(e)) };
  const going = { next: participations.filter((p) => upcoming(p.event)), past: participations.filter((p) => !upcoming(p.event)) };
  const guests = mine.next.reduce((n, e) => n + e.stats.guests, 0);
  const first = user.name.split(" ")[0];

  return (
    <>
      <AuroraHeader eyebrow="Votre espace" title="Mes événements"
        subtitle={<p>{first ? `${first}, organisez` : "Organisez"}, invitez et suivez les réponses. Et retrouvez ceux où vous allez.</p>}
        actions={
          <>
            <Link href="/decouvrir" className="glass hidden h-10 items-center gap-2 px-4 text-sm font-semibold text-white transition hover:bg-white/20 sm:flex"><Icon name="explore" className="size-4" /> Découvrir</Link>
            <Link href="/evenements/nouveau" className="btn h-10 bg-gold px-4 text-sm text-ink shadow-[0_10px_24px_-10px_rgb(245_165_36/0.9)] hover:-translate-y-0.5 hover:bg-gold-fixed"><Icon name="plus" className="size-4" /> <span className="sm:hidden">Créer</span><span className="hidden sm:inline">Nouvel événement</span></Link>
          </>
        }>
        <div className="grid grid-cols-3 gap-2 sm:max-w-xl sm:gap-3">
          <GlassStat value={mine.next.length} label="À venir" />
          <GlassStat value={guests} label="Invités" />
          <GlassStat value={going.next.length} label="J'y vais" accent />
        </div>
        <div className="mt-4 sm:max-w-md">
          <GlassTabs tabs={[
            { href: "/evenements", label: "J'organise", active: !attending },
            { href: "/evenements?vue=participe", label: "J'y participe", active: attending },
          ]} />
        </div>
      </AuroraHeader>

      {attending ? (
        participations.length === 0 ? (
          <Empty title="Aucune participation pour l'instant" icon="ticket"
            text="Les événements publics que vous rejoignez et les invitations reçues sur votre numéro apparaissent ici."
            cta={{ href: "/decouvrir", label: "Trouver un événement près de moi" }} />
        ) : (
          <>
            <List title="À venir" items={going.next.map((p, i) => <ParticipationCard key={p.invite_code} item={p} delay={i * 50} />)} />
            <List title="Passés" items={going.past.map((p, i) => <ParticipationCard key={p.invite_code} item={p} delay={i * 50} />)} />
          </>
        )
      ) : events.length === 0 ? (
        <Empty title="Aucun événement pour l'instant" icon="event"
          text="Créez votre premier événement : programme, invités et réponses au même endroit."
          cta={{ href: "/evenements/nouveau", label: "Nouvel événement" }} />
      ) : (
        <>
          <List title="À venir" items={mine.next.map((e, i) => <MyEventCard key={e.id} event={e} delay={i * 50} />)} />
          <List title="Passés et annulés" items={mine.past.map((e, i) => <MyEventCard key={e.id} event={e} delay={i * 50} />)} />
        </>
      )}
    </>
  );
}

function List({ title, items }: { title: string; items: React.ReactNode[] }) {
  if (items.length === 0) return null;
  return (
    <section className="mt-10">
      <h2 className="font-display text-2xl font-extrabold tracking-tight">{title}</h2>
      <div className="mt-4 grid gap-4 lg:grid-cols-2">{items}</div>
    </section>
  );
}
