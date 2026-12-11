"use server";

import { redirect } from "next/navigation";
import { api, ApiError, messageFor, type Event, type EventType } from "@/lib/api";
import { fromCameroonLocal } from "@/lib/format";
import { accessToken } from "@/lib/session";

export type NewEventState = { error?: string; field?: string; values?: Record<string, string> };

const types: EventType[] = ["wedding", "dot", "birthday", "baptism", "funeral", "corporate", "other"];

/** Creates the event from the form, then opens its page. */
export async function createEvent(_prev: NewEventState, form: FormData): Promise<NewEventState> {
  const s = (k: string) => String(form.get(k) ?? "").trim();
  // Given back with an error: React clears the form after an action.
  const values = { type: s("type"), title: s("title"), message: s("message"), city: s("city"), capacity: s("capacity") };
  const fail = (error: string, field?: string): NewEventState => ({ error, field, values });
  const type = s("type") as EventType;
  const title = s("title");
  const isPublic = s("visibility") === "public";
  const city = s("city");
  const capacity = s("capacity");
  const lat = Number(s("lat")), lng = Number(s("lng"));

  if (!types.includes(type)) return fail("Choisissez le genre d'événement.", "type");
  if (!title) return fail("Donnez un titre à votre événement.", "title");
  const names = form.getAll("part_name").map(String), places = form.getAll("part_place").map(String), starts = form.getAll("part_at").map(String);
  const parts = [];
  for (let i = 0; i < names.length; i++) {
    if (!names[i].trim() && !starts[i]) continue;
    if (!names[i].trim()) return fail(`Nommez le moment ${i + 1} du programme.`, "parts");
    if (!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/.test(starts[i])) return fail(`Indiquez la date et l'heure du moment ${i + 1}.`, "parts");
    parts.push({ name: names[i].trim().slice(0, 80), place: places[i].trim().slice(0, 120), starts_at: fromCameroonLocal(starts[i]) });
  }
  if (parts.length === 0) return fail("Ajoutez au moins un moment au programme.", "parts");
  if (isPublic && !city) return fail("Un événement public a besoin d'une ville.", "city");
  if (capacity && !(Number.isInteger(Number(capacity)) && Number(capacity) >= 1 && Number(capacity) <= 100000))
    return fail("Le nombre de places est un nombre entier, entre 1 et 100 000.", "capacity");

  const token = await accessToken();
  if (!token) redirect("/connexion?next=/evenements/nouveau");
  let event: Event;
  try {
    event = await api<Event>("/v1/events", {
      method: "POST",
      token,
      body: {
        type, title, message: s("message").slice(0, 600), parts,
        visibility: isPublic ? "public" : "private",
        ...(isPublic ? { city, capacity: capacity ? Number(capacity) : null, ...(Number.isFinite(lat) && Number.isFinite(lng) && s("lat") ? { lat, lng } : {}) } : {}),
      },
    });
  } catch (e) {
    if (e instanceof ApiError && e.status === 401) redirect("/auth/refresh?next=/evenements/nouveau");
    return fail(e instanceof ApiError && e.code === "invalid_request" ? `Vérifiez le formulaire (${e.problem.detail}).` : messageFor(e));
  }
  redirect(`/evenements/${event.id}`);
}
