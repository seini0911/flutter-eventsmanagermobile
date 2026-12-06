"use server";

import { redirect } from "next/navigation";
import { api, messageFor, type Tokens, type User } from "@/lib/api";
import { safeNext, saveTokens } from "@/lib/session";

export type SignInState = { step: "phone" | "code"; phone?: string; error?: string };

/**
 * One action for both steps, chosen by the "intent" field:
 *   send   → ask the API to text a code to the phone
 *   verify → check the code, store the session cookies, go to `next`
 * The phone and `next` travel in the form itself (hidden inputs), so the
 * flow also works as plain HTML forms without JavaScript.
 */
export async function signIn(_prev: SignInState, form: FormData): Promise<SignInState> {
  const intent = String(form.get("intent") ?? "send");
  const phone = String(form.get("phone") ?? "").trim();
  const next = String(form.get("next") ?? "");

  if (intent === "send") {
    if (!phone) return { step: "phone", error: "Entrez votre numéro de téléphone." };
    try {
      const res = await api<{ phone: string }>("/v1/auth/otp/request", { method: "POST", body: { phone, language: "fr" } });
      return { step: "code", phone: res.phone };
    } catch (e) {
      return { step: "phone", phone, error: messageFor(e) };
    }
  }

  const code = String(form.get("code") ?? "").replace(/\s/g, "");
  if (!/^\d{6}$/.test(code)) return { step: "code", phone, error: "Le code contient 6 chiffres." };
  try {
    const res = await api<{ user: User; tokens: Tokens }>("/v1/auth/otp/verify", {
      method: "POST",
      body: { phone, code, device: "Web" },
    });
    await saveTokens(res.tokens);
  } catch (e) {
    return { step: "code", phone, error: messageFor(e) };
  }
  redirect(safeNext(next));
}
