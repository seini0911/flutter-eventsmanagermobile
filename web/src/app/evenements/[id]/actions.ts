"use server";

import { refresh } from "next/cache";
import { redirect } from "next/navigation";
import { api, ApiError, messageFor } from "@/lib/api";
import { accessToken } from "@/lib/session";

export type GuestState = { error?: string; added?: string; values?: { name: string; phone: string; places: string; category: string } };

const uuid = /^[0-9a-f-]{36}$/;

async function token(id: string) {
  const t = await accessToken();
  if (!t) redirect(`/connexion?next=/evenements/${id}`);
  return t;
}

/** Adds a guest; each gets a personal invitation link. */
export async function addGuest(_prev: GuestState, form: FormData): Promise<GuestState> {
  const id = String(form.get("id") ?? "");
  const values = {
    name: String(form.get("name") ?? "").trim().slice(0, 80),
    phone: String(form.get("phone") ?? "").trim(),
    places: String(form.get("places") ?? "1"),
    category: String(form.get("category") ?? "").trim().slice(0, 40),
  };
  if (!uuid.test(id)) return { error: "Événement introuvable." };
  if (!values.name) return { error: "Entrez le nom de l'invité.", values };
  const places = Math.min(20, Math.max(1, Number(values.places) || 1));
  try {
    await api(`/v1/events/${id}/guests`, {
      method: "POST",
      token: await token(id),
      body: { name: values.name, places, ...(values.phone ? { phone: values.phone } : {}), ...(values.category ? { category: values.category } : {}) },
    });
  } catch (e) {
    if (e instanceof ApiError && e.status === 401) redirect(`/auth/refresh?next=/evenements/${id}`);
    return { error: e instanceof ApiError && e.problem.detail?.includes("phone") ? "Numéro invalide. Exemple : 6 90 00 00 01." : messageFor(e), values };
  }
  refresh();
  return { added: values.name };
}

export async function removeGuest(form: FormData) {
  const id = String(form.get("id") ?? ""), gid = String(form.get("gid") ?? "");
  if (!uuid.test(id) || !uuid.test(gid)) return;
  await api(`/v1/events/${id}/guests/${gid}`, { method: "DELETE", token: await token(id) }).catch(() => undefined);
  refresh();
}

export async function cancelEvent(form: FormData) {
  const id = String(form.get("id") ?? "");
  if (!uuid.test(id)) return;
  await api(`/v1/events/${id}/cancel`, { method: "POST", token: await token(id) }).catch(() => undefined);
  refresh();
}
