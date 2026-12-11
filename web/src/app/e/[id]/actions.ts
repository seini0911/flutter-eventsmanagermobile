"use server";

import { refresh } from "next/cache";
import { redirect } from "next/navigation";
import { api, ApiError, messageFor, type Attendance } from "@/lib/api";
import { accessToken } from "@/lib/session";

export type JoinState = { error?: string; done?: "joined" | "left" };

const uuid = /^[0-9a-f-]{36}$/;

/** Joins a public event with 1 to 10 places, changes the places, or gives up. */
export async function attend(_prev: JoinState, form: FormData): Promise<JoinState> {
  const id = String(form.get("id") ?? "");
  const leave = form.get("intent") === "leave";
  const places = Math.min(10, Math.max(1, Number(form.get("places")) || 1));
  if (!uuid.test(id)) return { error: "Événement introuvable." };
  const token = await accessToken();
  if (!token) redirect(`/connexion?next=${encodeURIComponent(`/e/${id}`)}`);
  try {
    await api<Attendance>(`/v1/discover/${id}/${leave ? "leave" : "join"}`, { method: "POST", token, body: leave ? undefined : { places } });
  } catch (e) {
    if (e instanceof ApiError && e.status === 401) redirect(`/auth/refresh?next=${encodeURIComponent(`/e/${id}`)}`);
    if (e instanceof ApiError && e.code === "invalid_request" && e.problem.detail?.includes("organise")) return { error: "Vous organisez cet événement." };
    return { error: messageFor(e) };
  }
  refresh();
  return { done: leave ? "left" : "joined" };
}
