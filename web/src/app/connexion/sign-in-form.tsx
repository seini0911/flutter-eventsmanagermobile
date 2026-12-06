"use client";

import { useActionState } from "react";
import { signIn, type SignInState } from "./actions";

// Step 1: phone number. Step 2: the 6-digit code sent by SMS.
export function SignInForm({ next }: { next?: string }) {
  const [state, action, pending] = useActionState(signIn, { step: "phone" } as SignInState);
  const hidden = <input type="hidden" name="next" value={next ?? ""} />;

  if (state.step === "phone") {
    return (
      <form action={action} className="space-y-4" noValidate>
        {hidden}
        <input type="hidden" name="intent" value="send" />
        <label className="block">
          <span className="mb-1.5 block text-sm font-semibold">Numéro de téléphone</span>
          <div className="flex gap-2">
            <span className="grid h-12 place-items-center rounded-xl bg-surface-container px-3 text-sm font-semibold text-ink-muted">+237</span>
            <input name="phone" type="tel" inputMode="tel" autoComplete="tel" required placeholder="6 90 00 00 01"
              defaultValue={state.phone?.replace(/^\+237/, "")} className="field" aria-invalid={!!state.error} />
          </div>
        </label>
        {state.error && <p role="alert" className="text-sm font-medium text-danger">{state.error}</p>}
        <button className="btn-primary w-full" disabled={pending}>{pending ? "Envoi…" : "Recevoir le code"}</button>
      </form>
    );
  }

  return (
    <form action={action} className="space-y-4" noValidate>
      {hidden}
      <input type="hidden" name="intent" value="verify" />
      <input type="hidden" name="phone" value={state.phone} />
      <p className="text-sm text-ink-muted">
        Code envoyé par SMS au <strong className="text-ink">{state.phone}</strong>. Il expire dans 5 minutes.
      </p>
      <label className="block">
        <span className="mb-1.5 block text-sm font-semibold">Code à 6 chiffres</span>
        <input name="code" inputMode="numeric" autoComplete="one-time-code" pattern="\d{6}" maxLength={6} required autoFocus
          placeholder="••••••" className="field text-center text-2xl tracking-[0.5em]" aria-invalid={!!state.error} />
      </label>
      {state.error && <p role="alert" className="text-sm font-medium text-danger">{state.error}</p>}
      <button className="btn-primary w-full" disabled={pending}>{pending ? "Vérification…" : "Se connecter"}</button>
    </form>
  );
}
