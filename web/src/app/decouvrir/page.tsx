import type { Metadata } from "next";
import Link from "next/link";
import { Suspense } from "react";
import { connection } from "next/server";
import { AuroraHeader } from "@/components/aurora";
import { PublicEventCard } from "@/components/event-cards";
import { Empty } from "@/components/empty";
import { Icon } from "@/components/icons";
import { Page } from "@/components/page";
import { api, type City, type PublicEvent } from "@/lib/api";
import type { EventType } from "@/lib/api-types-lite";
import { typeLabel } from "@/lib/format";
import { currentUser } from "@/lib/session";
import { LocateButton } from "./locate";

export const metadata: Metadata = { title: "Découvrir", description: "Les événements publics près de chez vous, partout au Cameroun." };

const NEAR_KM = 50;
const types = Object.keys(typeLabel) as EventType[];

type Query = { lat?: number; lng?: number; city?: string; q?: string; type?: EventType };

function parse(sp: Record<string, string | string[] | undefined>): Query {
  const one = (k: string) => (typeof sp[k] === "string" ? (sp[k] as string) : undefined);
  const num = (k: string, lim: number) => {
    const v = Number(one(k));
    return one(k) && Number.isFinite(v) && Math.abs(v) <= lim ? v : undefined;
  };
  const type = one("type");
  return {
    lat: num("lat", 90), lng: num("lng", 180),
    city: one("ville")?.slice(0, 40), q: one("q")?.trim().slice(0, 60) || undefined,
    type: types.includes(type as EventType) ? (type as EventType) : undefined,
  };
}

export default function DiscoverPage({ searchParams }: PageProps<"/decouvrir">) {
  return (
    <Page>
      <Suspense fallback={<Skeleton />}>
        <Discover searchParams={searchParams} />
      </Suspense>
    </Page>
  );
}

async function Discover({ searchParams }: { searchParams: PageProps<"/decouvrir">["searchParams"] }) {
  await connection();
  const query = parse(await searchParams);
  const [cities, user] = await Promise.all([api<City[]>("/v1/cities").catch(() => [] as City[]), currentUser()]);

  // Where from: the browser's position, else a chosen city, else the profile's city.
  const located = query.lat != null && query.lng != null;
  const profileCity = typeof user === "object" && user ? cities.find((c) => fold(c.name) === fold(user.city)) : undefined;
  const city = located ? undefined : cities.find((c) => c.slug === query.city) ?? profileCity;

  const params = new URLSearchParams();
  if (located) { params.set("lat", String(query.lat)); params.set("lng", String(query.lng)); }
  else if (city) params.set("city", city.slug);
  if (query.q) params.set("q", query.q);
  if (query.type) params.set("type", query.type);
  let events: PublicEvent[] = [];
  let failed = false;
  try {
    events = await api<PublicEvent[]>(`/v1/discover?${params}`);
  } catch {
    failed = true;
  }
  const measured = located || !!city;
  const near = measured ? events.filter((e) => e.distance_km != null && e.distance_km <= NEAR_KM) : events;
  const elsewhere = measured ? events.filter((e) => !near.includes(e)) : [];
  const where = located ? "votre position" : city?.name;

  // Links keep the other filters.
  const href = (change: Partial<Record<"type" | "ville", string | undefined>>) => {
    const p = new URLSearchParams();
    if (located) { p.set("lat", String(query.lat)); p.set("lng", String(query.lng)); }
    const ville = "ville" in change ? change.ville : query.city;
    if (!located && ville) p.set("ville", ville);
    if (query.q) p.set("q", query.q);
    const type = "type" in change ? change.type : query.type;
    if (type) p.set("type", type);
    const s = p.toString();
    return s ? `/decouvrir?${s}` : "/decouvrir";
  };

  return (
    <>
      <AuroraHeader eyebrow="Près de vous" title="Découvrir"
        subtitle={<p>Les événements publics autour de vous : concerts, fêtes, cultes, conférences… Participez en un geste.</p>}>
        <form action="/decouvrir" className="flex flex-col gap-2 sm:flex-row" role="search">
          {located && <><input type="hidden" name="lat" value={query.lat} /><input type="hidden" name="lng" value={query.lng} /></>}
          {query.type && <input type="hidden" name="type" value={query.type} />}
          <label className="glass flex h-12 min-h-12 items-center sm:flex-1 gap-2 px-4 focus-within:ring-2 focus-within:ring-white/60">
            <Icon name="search" className="size-5 text-white/70" />
            <span className="sr-only">Rechercher</span>
            <input name="q" defaultValue={query.q} placeholder="Un titre, un quartier, une ville…" maxLength={60}
              className="h-full w-full bg-transparent text-white outline-none placeholder:text-white/55" />
          </label>
          {!located && (
            <label className="glass flex h-12 items-center px-3">
              <span className="sr-only">Ville</span>
              <select name="ville" defaultValue={city?.slug ?? ""} className="h-full bg-transparent pr-2 font-semibold text-white outline-none [&>option]:text-ink">
                <option value="">Tout le Cameroun</option>
                {cities.map((c) => <option key={c.slug} value={c.slug}>{c.name}</option>)}
              </select>
            </label>
          )}
          <button className="btn h-12 bg-gold text-ink hover:bg-gold-fixed">Rechercher</button>
        </form>
        <div className="mt-3 flex flex-wrap items-center gap-2 text-sm text-white/80">
          <Icon name="place" className="size-4 text-gold" />
          {located ? <span>Autour de votre position</span> : city ? <span>Autour de {city.name}{city === profileCity && !query.city ? " (votre ville)" : ""}</span> : <span>Partout au Cameroun</span>}
          <LocateButton located={located} />
        </div>
      </AuroraHeader>

      <nav aria-label="Genre d'événement" className="-mx-5 mt-6 flex gap-2 overflow-x-auto px-5 pb-1">
        <Chip href={href({ type: undefined })} active={!query.type}>Tout</Chip>
        {types.map((t) => (
          <Chip key={t} href={href({ type: t })} active={query.type === t}><Icon name={t} className="size-4" /> {typeLabel[t]}</Chip>
        ))}
      </nav>

      {failed ? (
        <Empty title="Impossible de charger les événements" text="Le service est momentanément indisponible. Réessayez dans un instant." />
      ) : events.length === 0 ? (
        <Empty title={query.q || query.type ? "Aucun événement ne correspond" : "Aucun événement public pour le moment"}
          text={query.q || query.type ? "Essayez d'autres mots ou un autre genre." : "Organisez le premier : un événement public est proposé aux gens de sa ville."}
          cta={{ href: "/evenements/nouveau", label: "Créer un événement public" }} />
      ) : (
        <>
          {measured && (
            <Section title={`Autour de ${where}`} hint={`Moins de ${NEAR_KM} km`} events={near}
              empty={`Rien à moins de ${NEAR_KM} km pour l'instant. Voici d'autres événements au Cameroun.`} />
          )}
          <Section title={measured ? "Ailleurs au Cameroun" : "Bientôt au Cameroun"} events={measured ? elsewhere : events} />
        </>
      )}
    </>
  );
}

function Section({ title, hint, events, empty }: { title: string; hint?: string; events: PublicEvent[]; empty?: string }) {
  if (events.length === 0 && !empty) return null;
  return (
    <section className="mt-10">
      <div className="flex items-baseline justify-between gap-3">
        <h2 className="font-display text-xl font-extrabold tracking-tight sm:text-2xl">{title}</h2>
        {hint && <span className="shrink-0 text-sm font-semibold text-ink-muted">{hint}</span>}
      </div>
      {events.length === 0 ? (
        <p className="mt-3 rounded-2xl bg-surface-low px-4 py-3 text-sm text-ink-muted">{empty}</p>
      ) : (
        <div className="mt-4 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          {events.map((e, i) => <PublicEventCard key={e.id} event={e} delay={Math.min(i, 8) * 50} />)}
        </div>
      )}
    </section>
  );
}

function Chip({ href, active, children }: { href: string; active: boolean; children: React.ReactNode }) {
  return (
    <Link href={href} scroll={false} aria-current={active ? "true" : undefined}
      className={`flex shrink-0 items-center gap-1.5 rounded-full px-4 py-2 text-sm font-semibold transition ${active ? "bg-primary text-white shadow-[0_8px_18px_-8px_rgb(98_51_188/0.8)]" : "bg-white text-ink-muted ring-1 ring-black/10 hover:text-primary hover:ring-primary/40"}`}>
      {children}
    </Link>
  );
}

function Skeleton() {
  return (
    <div aria-busy="true">
      <div className="mt-6 h-72 animate-pulse rounded-[2rem] bg-surface-high" />
      <div className="mt-10 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
        {[0, 1, 2].map((i) => <div key={i} className="h-64 animate-pulse rounded-[var(--radius-card)] bg-surface-low" />)}
      </div>
    </div>
  );
}

/** Case and accents ignored: "Yaoundé" is "yaounde". */
const fold = (s: string) => s.normalize("NFD").replace(/[̀-ͯ]/g, "").trim().toLowerCase();
