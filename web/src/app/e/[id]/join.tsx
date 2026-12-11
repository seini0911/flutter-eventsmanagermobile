"use client";

import { useActionState, useState } from "react";
import { Icon } from "@/components/icons";
import { attend, type JoinState } from "./actions";

/** "Je participe" with a number of places; once going, change or give up. */
export function JoinPanel({ id, going, full, max }: { id: string; going: number; full: boolean; max: number }) {
  const [state, action, pending] = useActionState(attend, {} as JoinState);
  const [places, setPlaces] = useState(Math.max(1, going || 1));
  const [editing, setEditing] = useState(false);

  if (going > 0 && !editing) {
    return (
      <div className="animate-rise overflow-hidden rounded-2xl bg-gradient-to-br from-[#2D1B55] to-primary-container p-4 text-white">
        <p className="flex items-center gap-2 font-display font-extrabold"><Icon name="check" className="size-5 text-gold" /> Vous participez</p>
        <p className="mt-0.5 text-sm text-white/80">{going > 1 ? `${going} places réservées` : "1 place réservée"}</p>
        <form action={action} className="mt-4 grid grid-cols-2 gap-2">
          <input type="hidden" name="id" value={id} />
          <button type="button" onClick={() => setEditing(true)} className="btn h-10 bg-white/10 text-sm text-white ring-1 ring-white/40 hover:bg-white/20">Modifier</button>
          <button name="intent" value="leave" disabled={pending} className="btn h-10 whitespace-nowrap px-2 text-sm text-gold hover:bg-white/10">{pending ? "…" : "Je ne viens plus"}</button>
        </form>
        {state.error && <p role="alert" className="mt-2 text-sm font-medium text-gold-fixed">{state.error}</p>}
      </div>
    );
  }

  if (full && going === 0) return <p className="rounded-2xl bg-surface-low px-4 py-3 text-center font-semibold text-ink-muted">Cet événement est complet.</p>;

  return (
    <form action={(f) => { setEditing(false); return action(f); }} className="space-y-4">
      <input type="hidden" name="id" value={id} />
      <input type="hidden" name="places" value={places} />
      <div className="flex items-center justify-between">
        <span className="text-sm font-semibold">Nombre de places</span>
        <div className="flex items-center gap-1 rounded-full bg-surface-low p-1 ring-1 ring-black/5">
          <button type="button" onClick={() => setPlaces((p) => Math.max(1, p - 1))} disabled={places <= 1} aria-label="Une place de moins"
            className="grid size-9 place-items-center rounded-full text-lg font-bold text-primary transition hover:bg-white disabled:opacity-40">−</button>
          <output className="w-8 text-center font-display text-lg font-extrabold" aria-live="polite">{places}</output>
          <button type="button" onClick={() => setPlaces((p) => Math.min(max, p + 1))} disabled={places >= max} aria-label="Une place de plus"
            className="grid size-9 place-items-center rounded-full text-lg font-bold text-primary transition hover:bg-white disabled:opacity-40">+</button>
        </div>
      </div>
      {state.error && <p role="alert" className="text-sm font-medium text-danger">{state.error}</p>}
      <button disabled={pending} className="btn-primary w-full">{pending ? "Envoi…" : going ? "Enregistrer" : "Je participe"}</button>
      {editing && <button type="button" onClick={() => setEditing(false)} className="btn-ghost w-full">Annuler</button>}
    </form>
  );
}
