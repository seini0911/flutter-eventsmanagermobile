"use client";

import { useActionState, useState } from "react";
import { Icon } from "@/components/icons";
import type { City, EventType } from "@/lib/api-types-lite";
import { typeLabel } from "@/lib/format";
import { createEvent, type NewEventState } from "./actions";

const types = Object.keys(typeLabel) as EventType[];
type Part = { key: number; name: string; place: string; at: string };

export function NewEventForm({ cities, defaultCity }: { cities: City[]; defaultCity: string }) {
  const [state, action, pending] = useActionState(createEvent, {} as NewEventState);
  const [isPublic, setPublic] = useState(false);
  const [parts, setParts] = useState<Part[]>([{ key: 0, name: "", place: "", at: "" }]);
  const [spot, setSpot] = useState<{ lat: string; lng: string } | "asking" | "failed" | null>(null);

  const update = (key: number, change: Partial<Part>) => setParts((ps) => ps.map((p) => (p.key === key ? { ...p, ...change } : p)));
  const here = () => {
    if (!("geolocation" in navigator)) return setSpot("failed");
    setSpot("asking");
    navigator.geolocation.getCurrentPosition(
      (p) => setSpot({ lat: p.coords.latitude.toFixed(5), lng: p.coords.longitude.toFixed(5) }),
      () => setSpot("failed"),
      { enableHighAccuracy: true, timeout: 15_000 },
    );
  };
  const err = (f: string) => (state.field === f ? state.error : undefined);

  return (
    <form action={action} className="mx-auto mt-8 max-w-3xl space-y-6" noValidate>
      <section className="card animate-rise space-y-5">
        <fieldset>
          <legend className="text-sm font-semibold">Genre d&apos;événement</legend>
          <div className="mt-2 flex flex-wrap gap-2">
            {types.map((t) => (
              <label key={t} className="flex cursor-pointer items-center gap-1.5 rounded-full bg-white px-4 py-2 text-sm font-semibold text-ink-muted ring-1 ring-black/10 transition hover:ring-primary/40 has-checked:bg-primary has-checked:text-white has-checked:ring-primary has-focus-visible:outline-2 has-focus-visible:outline-primary">
                <input type="radio" name="type" value={t} defaultChecked={(state.values?.type || types[0]) === t} className="sr-only" />
                <Icon name={t} className="size-4" /> {typeLabel[t]}
              </label>
            ))}
          </div>
        </fieldset>
        <Field label="Titre" error={err("title")}>
          <input name="title" defaultValue={state.values?.title} required maxLength={120} placeholder="Ex. Mariage de Brenda et Junior" className="field" aria-invalid={!!err("title")} />
        </Field>
        <Field label="Un mot pour les invités" hint="facultatif">
          <textarea name="message" defaultValue={state.values?.message} maxLength={600} rows={3} className="field h-auto py-3" placeholder="Nous serions heureux de vous compter parmi nous…" />
        </Field>
      </section>

      <section className="card animate-rise space-y-4 [animation-delay:60ms]">
        <h2 className="font-display text-lg font-bold">Qui peut le voir ?</h2>
        <div className="grid gap-3 sm:grid-cols-2" role="radiogroup">
          {([
            [false, "lock", "Privé", "Seuls vos invités reçoivent l'invitation."],
            [true, "globe", "Public", "Proposé aux gens près de la ville choisie ; chacun peut s'inscrire."],
          ] as const).map(([pub, icon, title, text]) => (
            <label key={title} className="relative flex cursor-pointer flex-col gap-1 rounded-2xl bg-surface-low p-4 ring-1 ring-black/10 transition hover:ring-primary/40 has-checked:bg-primary-fixed/60 has-checked:ring-2 has-checked:ring-primary">
              <input type="radio" name="visibility" value={pub ? "public" : "private"} checked={isPublic === pub} onChange={() => setPublic(pub)} className="peer sr-only" />
              <Icon name={icon} className="size-6 text-primary" />
              <span className="font-display font-bold">{title}</span>
              <span className="text-sm text-ink-muted">{text}</span>
              <Icon name="check" className="absolute right-4 top-4 hidden size-5 text-primary peer-checked:block" />
            </label>
          ))}
        </div>
        {isPublic && (
          <div className="grid animate-rise gap-4 sm:grid-cols-2">
            <Field label="Ville" error={err("city")}>
              <select name="city" defaultValue={state.values?.city || defaultCity} className="field" aria-invalid={!!err("city")}>
                <option value="" disabled>Choisissez une ville</option>
                {cities.map((c) => <option key={c.slug} value={c.slug}>{c.name} · {c.region}</option>)}
              </select>
            </Field>
            <Field label="Nombre de places" hint="facultatif" error={err("capacity")}>
              <input name="capacity" defaultValue={state.values?.capacity} inputMode="numeric" pattern="\d*" placeholder="Illimité" className="field" aria-invalid={!!err("capacity")} />
            </Field>
            <div className="sm:col-span-2">
              {typeof spot === "object" && spot ? (
                <p className="flex items-center gap-2 rounded-2xl bg-success-fixed/50 px-4 py-3 text-sm font-semibold text-success">
                  <Icon name="check" /> Position du lieu enregistrée : les gens verront la distance exacte.
                  <button type="button" onClick={() => setSpot(null)} className="ml-auto text-ink-muted underline">Retirer</button>
                  <input type="hidden" name="lat" value={spot.lat} /><input type="hidden" name="lng" value={spot.lng} />
                </p>
              ) : (
                <button type="button" onClick={here} disabled={spot === "asking"} className="btn-ghost w-full">
                  <Icon name="locate" className={spot === "asking" ? "animate-spin" : ""} />
                  {spot === "asking" ? "Localisation…" : "Je suis sur le lieu : utiliser ma position"}
                </button>
              )}
              {spot === "failed" && <p className="mt-2 text-sm text-ink-muted">Position indisponible : le centre de la ville sera utilisé.</p>}
            </div>
          </div>
        )}
      </section>

      <section className="card animate-rise space-y-4 [animation-delay:120ms]">
        <div>
          <h2 className="font-display text-lg font-bold">Programme</h2>
          <p className="text-sm text-ink-muted">Chaque moment a son lieu et son heure : dot, mairie, église, réception… (heure du Cameroun)</p>
        </div>
        <ol className="space-y-3">
          {parts.map((p, i) => (
            <li key={p.key} className="animate-rise rounded-2xl bg-surface-low p-4 ring-1 ring-black/5">
              <div className="flex items-center justify-between">
                <span className="grid size-7 place-items-center rounded-full bg-primary text-xs font-bold text-white">{i + 1}</span>
                {parts.length > 1 && (
                  <button type="button" onClick={() => setParts((ps) => ps.filter((x) => x.key !== p.key))} aria-label={`Retirer le moment ${i + 1}`} className="grid size-8 place-items-center rounded-full text-ink-muted hover:bg-white hover:text-danger">
                    <Icon name="close" className="size-4" />
                  </button>
                )}
              </div>
              <div className="mt-3 grid gap-3 sm:grid-cols-3">
                <Field label="Moment"><input name="part_name" value={p.name} onChange={(e) => update(p.key, { name: e.target.value })} maxLength={80} placeholder="Ex. Réception" className="field" /></Field>
                <Field label="Lieu"><input name="part_place" value={p.place} onChange={(e) => update(p.key, { place: e.target.value })} maxLength={120} placeholder="Ex. Hôtel Akwa Palace" className="field" /></Field>
                <Field label="Date et heure"><input name="part_at" type="datetime-local" value={p.at} onChange={(e) => update(p.key, { at: e.target.value })} className="field" /></Field>
              </div>
            </li>
          ))}
        </ol>
        {state.field === "parts" && <p role="alert" className="text-sm font-medium text-danger">{state.error}</p>}
        {parts.length < 10 && (
          <button type="button" onClick={() => setParts((ps) => [...ps, { key: Date.now(), name: "", place: "", at: ps.at(-1)?.at ?? "" }])} className="btn-ghost">
            <Icon name="plus" /> Ajouter un moment
          </button>
        )}
      </section>

      {state.error && !state.field && <p role="alert" className="rounded-2xl bg-danger-fixed px-4 py-3 text-sm font-semibold text-danger">{state.error}</p>}
      <div className="sticky bottom-24 z-10 md:bottom-4">
        <button disabled={pending} className="btn-primary h-14 w-full text-base">{pending ? "Création…" : "Créer l'événement"}</button>
      </div>
    </form>
  );
}

function Field({ label, hint, error, children }: { label: string; hint?: string; error?: string; children: React.ReactNode }) {
  return (
    <label className="block">
      <span className="mb-1.5 block text-sm font-semibold">{label} {hint && <span className="font-normal text-ink-muted">({hint})</span>}</span>
      {children}
      {error && <span role="alert" className="mt-1.5 block text-sm font-medium text-danger">{error}</span>}
    </label>
  );
}
