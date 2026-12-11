import type { Metadata } from "next";
import Link from "next/link";
import { Suspense } from "react";
import { Blobs } from "@/components/blobs";
import { GlassStat } from "@/components/aurora";
import { Icon, type IconName } from "@/components/icons";
import { Page } from "@/components/page";
import { api, type Event, type MyTenant, type Participation } from "@/lib/api";
import { initials } from "@/lib/format";
import { requireUser } from "@/lib/session";
import { signOut } from "./actions";

export const metadata: Metadata = { title: "Profil" };

const tenantTypes: Record<string, string> = {
  council: "Commune", ministry: "Ministère", church: "Église", company: "Entreprise",
  provider: "Prestataire", individual_owner: "Propriétaire",
};
const intents: Record<string, string> = {
  organise: "Organiser", rent_hall: "Louer une salle", provide_services: "Proposer mes services", institution: "Institution",
};

export default function ProfilePage() {
  return (
    <Page>
      <Suspense fallback={<div className="mt-6 h-96 animate-pulse rounded-[2rem] bg-surface-high" aria-busy="true" />}>
        <Profile />
      </Suspense>
    </Page>
  );
}

async function Profile() {
  const { user, token } = await requireUser("/profil");
  const [tenants, events, participations] = await Promise.all([
    api<MyTenant[]>("/v1/tenants", { token }).catch(() => [] as MyTenant[]),
    api<Event[]>("/v1/events", { token }).catch(() => [] as Event[]),
    api<Participation[]>("/v1/participations", { token }).catch(() => [] as Participation[]),
  ]);
  const since = new Intl.DateTimeFormat("fr-FR", { month: "long", year: "numeric" }).format(new Date(user.created_at));

  return (
    <div className="mx-auto max-w-4xl">
      <section className="relative mt-6 overflow-hidden rounded-[2rem] bg-gradient-to-br from-[#2D1B55] via-[#4A2A8F] to-primary-container px-6 pb-8 pt-10 text-center text-white sm:px-10">
        <Blobs />
        <div className="aurora-grid pointer-events-none absolute inset-0" aria-hidden />
        <div className="relative">
          <div className="ring-spin mx-auto grid size-28 animate-rise place-items-center rounded-full p-1 shadow-[0_0_40px_rgb(180_140_255/0.5)]">
            <span className="grid size-full place-items-center rounded-full bg-gradient-to-br from-primary-container to-[#2D1B55] font-display text-4xl font-extrabold">
              {initials(user.name) || <Icon name="person" className="size-12" />}
            </span>
          </div>
          <h1 className="mt-5 animate-rise font-display text-3xl font-extrabold tracking-tight [animation-delay:60ms] sm:text-4xl">{user.name || "Bienvenue"}</h1>
          <p className="mt-1 flex animate-rise flex-wrap items-center justify-center gap-x-3 gap-y-1 text-sm text-white/80 [animation-delay:100ms]">
            <span>{user.phone}</span>
            {user.city && <span className="flex items-center gap-1"><Icon name="place" className="size-4 text-gold" /> {user.city}</span>}
            <span>Membre depuis {since}</span>
          </p>
          {user.intents.length > 0 && (
            <div className="mt-4 flex animate-rise flex-wrap justify-center gap-2 [animation-delay:140ms]">
              {user.intents.map((i) => <span key={i} className="pill glass text-white">{intents[i] ?? i}</span>)}
              <span className="pill bg-gold text-ink">Participer</span>
            </div>
          )}
          <div className="mx-auto mt-6 grid max-w-md animate-rise grid-cols-3 gap-2 [animation-delay:180ms]">
            <GlassStat value={events.length} label="Organisés" />
            <GlassStat value={participations.length} label="Participations" accent />
            <GlassStat value={tenants.length} label="Institutions" />
          </div>
          {user.is_platform_admin && <p className="pill mx-auto mt-4 bg-gold-fixed text-gold-deep">JOSENT Control</p>}
        </div>
      </section>

      <div className="mt-6 grid gap-6 md:grid-cols-2">
        <section className="card animate-rise [animation-delay:120ms]">
          <h2 className="font-display text-lg font-bold">Raccourcis</h2>
          <ul className="mt-3 space-y-1">
            <Shortcut href="/decouvrir" icon="explore" title="Découvrir près de moi" text="Les événements publics autour de vous" />
            <Shortcut href="/evenements" icon="event" title="Mes événements" text="Ceux que j'organise" />
            <Shortcut href="/evenements?vue=participe" icon="ticket" title="J'y participe" text="Invitations et inscriptions" />
            <Shortcut href="/evenements/nouveau" icon="plus" title="Nouvel événement" text="Privé ou public" />
          </ul>
        </section>

        <section className="card animate-rise [animation-delay:180ms]">
          <h2 className="font-display text-lg font-bold">Mes institutions</h2>
          {tenants.length === 0 ? (
            <p className="mt-2 text-sm text-ink-muted">Vous n&apos;êtes membre d&apos;aucune institution pour le moment.</p>
          ) : (
            <ul className="mt-3 divide-y divide-black/5">
              {tenants.map((t) => (
                <li key={t.id} className="flex items-center justify-between gap-3 py-3">
                  <div className="min-w-0">
                    <p className="truncate font-semibold">{t.name}</p>
                    <p className="truncate text-xs text-ink-muted">{tenantTypes[t.type] ?? t.type} · {t.roles?.join(", ")}</p>
                  </div>
                  <span className={`pill ${t.status === "active" ? "bg-success-fixed/60 text-success" : "bg-gold-fixed text-gold-deep"}`}>
                    {t.status === "active" ? "Active" : t.status === "pending" ? "En vérification" : "Suspendue"}
                  </span>
                </li>
              ))}
            </ul>
          )}
          <div className="mt-6 border-t border-black/5 pt-5">
            <h2 className="font-display text-lg font-bold">Compte</h2>
            <p className="mt-1 text-sm text-ink-muted">Langue : français. L&apos;anglais arrive sur le web ; l&apos;application le propose déjà.</p>
            <form action={signOut} className="mt-4">
              <button className="btn w-full bg-danger-fixed/60 text-danger hover:bg-danger-fixed"><Icon name="logout" /> Se déconnecter</button>
            </form>
          </div>
        </section>
      </div>
    </div>
  );
}

function Shortcut({ href, icon, title, text }: { href: string; icon: IconName; title: string; text: string }) {
  return (
    <li>
      <Link href={href} className="group flex items-center gap-3 rounded-2xl p-2 transition hover:bg-surface-low">
        <span className="grid size-10 place-items-center rounded-xl bg-primary-fixed text-primary transition group-hover:scale-110 group-hover:rotate-[-6deg]"><Icon name={icon} /></span>
        <span className="min-w-0 flex-1">
          <span className="block font-semibold">{title}</span>
          <span className="block truncate text-xs text-ink-muted">{text}</span>
        </span>
        <Icon name="chevron" className="size-5 shrink-0 text-ink-muted transition group-hover:translate-x-1" />
      </Link>
    </li>
  );
}
