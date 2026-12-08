import type { Metadata } from "next";
import { Suspense } from "react";
import { api, type MyTenant } from "@/lib/api";
import { requireUser } from "@/lib/session";
import { Page } from "@/components/page";
import { signOut } from "./actions";

export const metadata: Metadata = { title: "Mon compte" };

const tenantTypes: Record<string, string> = {
  council: "Commune", ministry: "Ministère", church: "Église", company: "Entreprise",
  provider: "Prestataire", individual_owner: "Propriétaire",
};

export default function AccountPage() {
  return (
    <Page>
      <div className="mx-auto max-w-2xl pt-8">
        <Suspense fallback={<div className="card h-48 animate-pulse" aria-busy="true" />}>
          <Account />
        </Suspense>
      </div>
    </Page>
  );
}

async function Account() {
  const { user, token } = await requireUser("/compte");
  const tenants = await api<MyTenant[]>("/v1/tenants", { token });
  return (
    <div className="space-y-6">
      <section className="card animate-rise">
        <div className="flex items-start justify-between gap-4">
          <div>
            <p className="text-sm text-ink-muted">Connecté avec</p>
            <h1 className="font-display text-2xl font-extrabold">{user.name || user.phone}</h1>
            {user.name && <p className="text-sm text-ink-muted">{user.phone}</p>}
          </div>
          {user.is_platform_admin && <span className="pill bg-gold-fixed text-gold-deep">JOSENT Control</span>}
        </div>
        <form action={signOut} className="mt-6">
          <button className="btn-ghost">Se déconnecter</button>
        </form>
      </section>

      <section className="card animate-rise [animation-delay:80ms]">
        <h2 className="font-display text-lg font-bold">Mes institutions</h2>
        {tenants.length === 0 ? (
          <p className="mt-2 text-sm text-ink-muted">Vous n&apos;êtes membre d&apos;aucune institution pour le moment.</p>
        ) : (
          <ul className="mt-4 divide-y divide-black/5">
            {tenants.map((t) => (
              <li key={t.id} className="flex items-center justify-between py-3">
                <div>
                  <p className="font-semibold">{t.name}</p>
                  <p className="text-xs text-ink-muted">{tenantTypes[t.type] ?? t.type} · {t.roles?.join(", ")}</p>
                </div>
                <span className={`pill ${t.status === "active" ? "bg-success-fixed/60 text-success" : "bg-gold-fixed text-gold-deep"}`}>
                  {t.status === "active" ? "Active" : t.status === "pending" ? "En vérification" : "Suspendue"}
                </span>
              </li>
            ))}
          </ul>
        )}
      </section>
    </div>
  );
}
