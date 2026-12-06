import { Suspense } from "react";
import Link from "next/link";
import { connection } from "next/server";
import { api, type Ready } from "@/lib/api";

const features = [
  { icon: "✦", title: "Invitations qui s'ouvrent partout", text: "Un lien WhatsApp ou SMS, sans application ni compte. Léger, même en 3G." },
  { icon: "⌂", title: "Salles des communes et privées", text: "Disponibilités en temps réel, demande en ligne, circuit d'approbation de chaque mairie." },
  { icon: "◎", title: "Paiement Mobile Money", text: "MTN MoMo et Orange Money via des agrégateurs agréés. JOSENT ne détient jamais vos fonds." },
];

export default function Home() {
  return (
    <div className="space-y-12 pt-6">
      <section className="animate-rise overflow-hidden rounded-[2rem] bg-gradient-to-br from-primary to-primary-container px-6 py-12 text-white sm:px-12">
        <p className="pill bg-white/15 text-white">Join, Share &amp; Enjoy Events</p>
        <h1 className="mt-5 max-w-2xl font-display text-4xl font-extrabold leading-tight sm:text-5xl">
          Vos événements, du premier faire-part au dernier invité.
        </h1>
        <p className="mt-4 max-w-xl text-white/85">
          Organisez, réservez une salle, invitez et accueillez vos proches, partout au Cameroun.
        </p>
        <div className="mt-8 flex flex-wrap gap-3">
          <Link href="/connexion" className="btn bg-gold text-ink hover:bg-gold-fixed">Se connecter</Link>
        </div>
      </section>

      <section className="grid gap-4 sm:grid-cols-3">
        {features.map((f, i) => (
          <article key={f.title} className="card animate-rise" style={{ animationDelay: `${80 * (i + 1)}ms` }}>
            <span className="grid size-10 place-items-center rounded-xl bg-primary-fixed text-lg text-primary" aria-hidden>{f.icon}</span>
            <h2 className="mt-4 font-display text-lg font-bold">{f.title}</h2>
            <p className="mt-1 text-sm text-ink-muted">{f.text}</p>
          </article>
        ))}
      </section>

      <section aria-labelledby="status" className="card">
        <h2 id="status" className="font-display text-lg font-bold">État de la plateforme</h2>
        <Suspense fallback={<p className="mt-3 text-sm text-ink-muted">Vérification…</p>}>
          <PlatformStatus />
        </Suspense>
      </section>
    </div>
  );
}

// Live check of the API, rendered per request (behind Suspense, so the rest
// of the page is served instantly from the static shell).
async function PlatformStatus() {
  await connection();
  let ready: Ready | null = null;
  try {
    ready = await api<Ready>("/readyz", { timeoutMs: 3000 });
  } catch {
    ready = null;
  }
  const rows: [string, string | undefined][] = [
    ["API", ready ? "ok" : "down"],
    ["Base de données", ready?.checks.database],
    ["Cache", ready?.checks.redis],
  ];
  return (
    <ul className="mt-4 grid gap-2 sm:grid-cols-3">
      {rows.map(([name, s]) => (
        <li key={name} className="flex items-center justify-between rounded-xl bg-surface-low px-4 py-3 text-sm">
          <span className="font-medium">{name}</span>
          <span className={`pill ${s === "ok" ? "bg-success-fixed/60 text-success" : "bg-danger-fixed text-danger"}`}>
            {s === "ok" ? "Opérationnel" : "Indisponible"}
          </span>
        </li>
      ))}
      {ready && <li className="text-xs text-ink-muted sm:col-span-3">Version {ready.version}</li>}
    </ul>
  );
}
