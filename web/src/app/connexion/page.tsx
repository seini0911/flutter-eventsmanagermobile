import type { Metadata } from "next";
import { Suspense } from "react";
import { connection } from "next/server";
import { redirect } from "next/navigation";
import { Blobs } from "@/components/blobs";
import { Icon } from "@/components/icons";
import { Page } from "@/components/page";
import { currentUser, safeNext } from "@/lib/session";
import { SignInForm } from "./sign-in-form";

export const metadata: Metadata = { title: "Connexion" };

const perks = [
  { icon: "explore", text: "Les événements publics près de chez vous" },
  { icon: "event", text: "Vos événements, vos invités, leurs réponses" },
  { icon: "ticket", text: "Les invitations reçues sur votre numéro" },
] as const;

export default function SignInPage({ searchParams }: PageProps<"/connexion">) {
  return (
    <Page>
      <div className="mt-6 grid overflow-hidden rounded-[2rem] bg-white shadow-[0_30px_80px_-40px_rgb(98_51_188/0.6)] ring-1 ring-black/5 lg:grid-cols-2">
        <section className="relative overflow-hidden bg-gradient-to-br from-[#2D1B55] via-[#4A2A8F] to-primary-container px-6 py-10 text-white sm:px-10 lg:py-14">
          <Blobs />
          <div className="aurora-grid pointer-events-none absolute inset-0" aria-hidden />
          <div className="relative">
            <p className="pill animate-rise bg-white/10 text-[11px] uppercase tracking-[0.16em] ring-1 ring-white/20"><span className="pulse-dot" aria-hidden /> Join, Share &amp; Enjoy</p>
            <h1 className="mt-5 animate-rise font-display text-4xl font-extrabold leading-tight tracking-tight [animation-delay:60ms] sm:text-5xl">
              Bon retour sur{" "}
              <span className="bg-[linear-gradient(90deg,#F9D77E,#E8B54A,#F9D77E)] bg-[length:200%_auto] bg-clip-text text-transparent [animation:shimmer_6s_linear_infinite]">JOSENT</span>
            </h1>
            <p className="mt-3 max-w-md animate-rise text-white/80 [animation-delay:100ms]">Organisez et participez : un seul compte pour les deux.</p>
            <ul className="mt-8 space-y-3">
              {perks.map((p, i) => (
                <li key={p.text} style={{ animationDelay: `${160 + i * 70}ms` }} className="glass flex animate-rise items-center gap-3 px-4 py-3 text-sm font-semibold">
                  <span className="grid size-9 place-items-center rounded-xl bg-white/15 text-gold"><Icon name={p.icon} /></span> {p.text}
                </li>
              ))}
            </ul>
          </div>
        </section>
        <section className="px-6 py-10 sm:px-12 lg:py-14">
          <span className="grid size-12 animate-rise place-items-center rounded-2xl bg-gradient-to-br from-primary-container to-primary text-white shadow-[0_10px_24px_-10px_rgb(98_51_188/0.8)]" aria-hidden>
            <Icon name="lock" className="size-6" />
          </span>
          <h2 className="mt-5 font-display text-2xl font-extrabold">Connexion</h2>
          <p className="mt-1 text-sm text-ink-muted">Pas de mot de passe : un code vous est envoyé par SMS. Nouveau ? Votre compte est créé au passage.</p>
          <div className="mt-6 max-w-sm">
            <Suspense fallback={<SignInForm />}>
              <FormWithNext searchParams={searchParams} />
            </Suspense>
          </div>
          <Suspense fallback={null}>
            <DevHint />
          </Suspense>
        </section>
      </div>
    </Page>
  );
}

async function FormWithNext({ searchParams }: { searchParams: PageProps<"/connexion">["searchParams"] }) {
  const { next } = await searchParams;
  const target = typeof next === "string" ? next : undefined;
  // Already signed in: straight to where they were going.
  const user = await currentUser();
  if (user && user !== "stale") redirect(safeNext(target));
  return <SignInForm next={target} />;
}

// Read at request time: the same image runs with or without SHOW_DEV_HINTS,
// so this must not be baked into the prerendered shell.
async function DevHint() {
  await connection();
  if (process.env.NODE_ENV === "production" && process.env.SHOW_DEV_HINTS !== "1") return null;
  return (
    <p className="mt-6 text-xs text-ink-muted">
      Développement : les SMS envoyés sont visibles sur <code>/dev/outbox</code> de l&apos;API.
    </p>
  );
}
