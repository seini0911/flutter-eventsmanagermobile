import type { Metadata } from "next";
import { Suspense } from "react";
import { AuroraHeader } from "@/components/aurora";
import { Page } from "@/components/page";
import { api, type City } from "@/lib/api";
import { requireUser } from "@/lib/session";
import { NewEventForm } from "./form";

export const metadata: Metadata = { title: "Nouvel événement" };

export default function NewEventPage() {
  return (
    <Page>
      <AuroraHeader eyebrow="Mes événements" title="Nouvel événement"
        subtitle={<p>Un titre, le programme, et qui peut le voir. Vous ajouterez les invités ensuite.</p>} />
      <Suspense fallback={<div className="mx-auto mt-8 h-[40rem] max-w-3xl animate-pulse rounded-[var(--radius-card)] bg-surface-low" aria-busy="true" />}>
        <Form />
      </Suspense>
    </Page>
  );
}

async function Form() {
  const { user } = await requireUser("/evenements/nouveau");
  const cities = await api<City[]>("/v1/cities").catch(() => [] as City[]);
  const fold = (s: string) => s.normalize("NFD").replace(/[̀-ͯ]/g, "").trim().toLowerCase();
  const home = cities.find((c) => fold(c.name) === fold(user.city))?.slug ?? "";
  return <NewEventForm cities={cities} defaultCity={home} />;
}
