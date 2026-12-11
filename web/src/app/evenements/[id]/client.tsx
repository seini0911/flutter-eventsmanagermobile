"use client";

import { useActionState, useState } from "react";
import { useFormStatus } from "react-dom";
import { Icon } from "@/components/icons";
import { addGuest, type GuestState } from "./actions";

export function AddGuest({ id }: { id: string }) {
  const [state, action, pending] = useActionState(addGuest, {} as GuestState);
  const v = state.values;
  return (
    <section className="card animate-rise [animation-delay:120ms]">
      <h2 className="font-display text-lg font-bold">Ajouter un invité</h2>
      <form action={action} className="mt-4 space-y-3">
        <input type="hidden" name="id" value={id} />
        <input name="name" defaultValue={v?.name} required maxLength={80} placeholder="Nom" aria-label="Nom" className="field" />
        <div className="flex gap-2">
          <span className="grid h-12 place-items-center rounded-xl bg-surface-container px-3 text-sm font-semibold text-ink-muted">+237</span>
          <input name="phone" defaultValue={v?.phone} type="tel" inputMode="tel" placeholder="Téléphone (facultatif)" aria-label="Téléphone (facultatif)" className="field" />
        </div>
        <div className="grid grid-cols-[1fr_96px] gap-2">
          <input name="category" defaultValue={v?.category} maxLength={40} placeholder="Groupe (Famille…)" aria-label="Groupe" className="field" />
          <label className="relative">
            <span className="sr-only">Places</span>
            <input name="places" defaultValue={v?.places ?? "1"} type="number" min={1} max={20} className="field pr-2 text-center" />
          </label>
        </div>
        {state.error && <p role="alert" className="text-sm font-medium text-danger">{state.error}</p>}
        {state.added && <p role="status" className="text-sm font-medium text-success">{state.added} est invité(e). Envoyez-lui son lien.</p>}
        <button disabled={pending} className="btn-primary w-full"><Icon name="plus" /> {pending ? "Ajout…" : "Ajouter"}</button>
      </form>
    </section>
  );
}

/** Copies the guest's personal link, or opens WhatsApp with it when there is a number. */
export function CopyLink({ url, name, title, phone }: { url: string; name: string; title: string; phone: string | null }) {
  const [copied, setCopied] = useState(false);
  const text = `${name}, vous êtes invité(e) : ${title}. Répondez ici : ${url}`;
  return (
    <>
      {phone && (
        <a href={`https://wa.me/${phone.replace(/\D/g, "")}?text=${encodeURIComponent(text)}`} target="_blank" rel="noopener noreferrer" aria-label={`Envoyer à ${name} par WhatsApp`}
          className="grid size-9 place-items-center rounded-full text-[#1FA855] transition hover:bg-[#1FA855]/10">
          <svg viewBox="0 0 24 24" className="size-5" fill="currentColor" aria-hidden><path d="M12 2a10 10 0 0 0-8.6 15.1L2 22l5-1.3A10 10 0 1 0 12 2zm5.3 14.2c-.2.6-1.3 1.2-1.8 1.2-.5.1-1 .2-3.3-.7-2.8-1.1-4.5-3.9-4.7-4.1-.1-.2-1.1-1.5-1.1-2.9s.7-2 1-2.3c.2-.3.5-.3.7-.3h.5c.2 0 .4 0 .6.5l.8 2c.1.2.1.4 0 .5l-.4.6-.4.4c-.1.1-.3.3-.1.6.2.3.8 1.3 1.6 2.1 1.1 1 2 1.3 2.3 1.4.3.1.5.1.6-.1l.9-1.1c.2-.3.4-.2.7-.1l1.9.9c.3.1.5.2.5.3.1.1.1.7-.1 1.3z" /></svg>
        </a>
      )}
      <button type="button" aria-label={`Copier le lien de ${name}`}
        onClick={() => navigator.clipboard?.writeText(url).then(() => { setCopied(true); setTimeout(() => setCopied(false), 1800); })}
        className={`grid size-9 place-items-center rounded-full transition ${copied ? "bg-success-fixed text-success" : "text-primary hover:bg-primary-fixed/60"}`}>
        <Icon name={copied ? "check" : "copy"} className="size-4" />
      </button>
    </>
  );
}

export function CancelButton() {
  const { pending } = useFormStatus();
  return (
    <button disabled={pending} className="text-sm font-semibold text-danger underline-offset-4 hover:underline disabled:opacity-60"
      onClick={(e) => { if (!confirm("Annuler cet événement ? Les invités le verront et ne pourront plus répondre.")) e.preventDefault(); }}>
      {pending ? "Annulation…" : "Annuler l'événement"}
    </button>
  );
}
