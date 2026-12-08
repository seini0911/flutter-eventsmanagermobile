import type { Metadata } from "next";
import { Suspense } from "react";
import { connection } from "next/server";
import { Page } from "@/components/page";
import { SignInForm } from "./sign-in-form";

export const metadata: Metadata = { title: "Connexion" };

export default function SignInPage({ searchParams }: PageProps<"/connexion">) {
  return (
    <Page>
      <div className="relative mx-auto max-w-md pt-12">
        <div className="pointer-events-none absolute -inset-x-20 -top-6 h-72 rounded-full bg-[radial-gradient(closest-side,rgb(180_140_255/0.35),transparent)] blur-2xl" aria-hidden />
        <div className="card relative animate-rise shadow-[0_24px_60px_-30px_rgb(98_51_188/0.5)]">
          <span className="grid size-11 place-items-center rounded-2xl bg-gradient-to-br from-primary-container to-primary text-lg text-white" aria-hidden>✉</span>
          <h1 className="mt-4 font-display text-2xl font-extrabold">Connexion</h1>
          <p className="mt-1 text-sm text-ink-muted">Pas de mot de passe : un code vous est envoyé par SMS.</p>
          <div className="mt-6">
            <Suspense fallback={<SignInForm />}>
              <FormWithNext searchParams={searchParams} />
            </Suspense>
          </div>
        </div>
        <Suspense fallback={null}>
          <DevHint />
        </Suspense>
      </div>
    </Page>
  );
}

async function FormWithNext({ searchParams }: { searchParams: PageProps<"/connexion">["searchParams"] }) {
  const { next } = await searchParams;
  return <SignInForm next={typeof next === "string" ? next : undefined} />;
}

// Read at request time: the same image runs with or without SHOW_DEV_HINTS,
// so this must not be baked into the prerendered shell.
async function DevHint() {
  await connection();
  if (process.env.NODE_ENV === "production" && process.env.SHOW_DEV_HINTS !== "1") return null;
  return (
    <p className="mt-4 text-center text-xs text-ink-muted">
      Développement : les SMS envoyés sont visibles sur <code>/dev/outbox</code> de l&apos;API.
    </p>
  );
}
