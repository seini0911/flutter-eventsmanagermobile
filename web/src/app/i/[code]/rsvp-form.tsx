"use client";

import { useActionState, useState } from "react";
import { respond, type RsvpState } from "./actions";

/** The reply form (screen 4.2). A plain HTML form: it also works without JavaScript. */
export function RsvpForm({ code, maxPlaces, initial }: { code: string; maxPlaces: number; initial: RsvpState }) {
  const [state, action, pending] = useActionState(respond, initial);
  const [editing, setEditing] = useState(initial.status === "pending");
  const [choice, setChoice] = useState<"attending" | "declined">(initial.status === "declined" ? "declined" : "attending");
  // Close the form once a reply is saved (adjusting state while rendering, as React recommends).
  const [seen, setSeen] = useState(state);
  if (state !== seen) {
    setSeen(state);
    if (state.saved) setEditing(false);
  }

  if (!editing && state.status !== "pending") {
    const yes = state.status === "attending";
    return (
      <div className="animate-rise text-center" role="status">
        <span className={`mx-auto grid size-14 place-items-center rounded-full text-2xl ${yes ? "bg-success-fixed text-success" : "bg-surface-low text-ink-muted"}`} aria-hidden>
          {yes ? "✓" : "✕"}
        </span>
        <p className="mt-3 font-display text-xl font-bold">
          {yes ? `Merci, votre présence est confirmée${state.places > 1 ? ` (${state.places} personnes)` : ""}.` : "Merci de nous avoir prévenus."}
        </p>
        {state.note && <p className="mt-1 text-sm text-ink-muted">Note : {state.note}</p>}
        <button type="button" onClick={() => setEditing(true)} className="btn-ghost mt-5">Modifier ma réponse</button>
      </div>
    );
  }

  return (
    <form action={action} className="space-y-5">
      <input type="hidden" name="code" value={code} />
      <fieldset>
        <legend className="text-sm font-semibold">Serez-vous des nôtres ?</legend>
        <div className="mt-2 grid grid-cols-2 gap-2">
          {([["attending", "Oui, je viens"], ["declined", "Je ne pourrai pas"]] as const).map(([v, label]) => (
            <label key={v} className="flex cursor-pointer items-center justify-center rounded-2xl bg-white px-3 py-3 text-sm font-semibold ring-1 ring-black/10 transition hover:ring-primary/40 has-checked:bg-primary has-checked:text-white has-checked:ring-primary has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-primary">
              {/* Styled from :checked, so the choice shows even without JavaScript. */}
              <input type="radio" name="status" value={v} defaultChecked={choice === v} onChange={() => setChoice(v)} className="sr-only" />
              {label}
            </label>
          ))}
        </div>
      </fieldset>
      {choice === "attending" && maxPlaces > 1 && (
        <label className="block">
          <span className="text-sm font-semibold">Nombre de personnes (jusqu&apos;à {maxPlaces})</span>
          <select name="places" defaultValue={Math.max(1, state.places || maxPlaces)} className="field mt-1.5">
            {Array.from({ length: maxPlaces }, (_, i) => i + 1).map((n) => <option key={n} value={n}>{n}</option>)}
          </select>
        </label>
      )}
      {choice === "attending" && maxPlaces === 1 && <input type="hidden" name="places" value="1" />}
      <label className="block">
        <span className="text-sm font-semibold">Un mot pour les hôtes <span className="font-normal text-ink-muted">(facultatif : régime, allergies…)</span></span>
        <textarea name="note" defaultValue={state.note} maxLength={300} rows={2} className="field mt-1.5 h-auto py-2.5" />
      </label>
      {state.error && <p role="alert" className="text-sm font-medium text-danger">{state.error}</p>}
      <button type="submit" disabled={pending} className="btn-primary w-full">{pending ? "Envoi…" : "Envoyer ma réponse"}</button>
    </form>
  );
}
