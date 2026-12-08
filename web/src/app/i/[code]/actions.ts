"use server";

import { api, messageFor, type Invitation } from "@/lib/api";

export type RsvpState = {
  status: Invitation["guest"]["rsvp_status"];
  places: number;
  note: string;
  saved?: boolean;
  error?: string;
};

/** Sends the guest's reply. The code in the form is the guest's only credential. */
export async function respond(prev: RsvpState, form: FormData): Promise<RsvpState> {
  const code = String(form.get("code") ?? "");
  const status = form.get("status") === "declined" ? "declined" : "attending";
  const places = Number(form.get("places") ?? 1) || 1;
  const note = String(form.get("note") ?? "").slice(0, 300);
  if (!/^[a-z2-9]{12}$/.test(code)) return { ...prev, error: "Invitation introuvable." };
  try {
    const inv = await api<Invitation>(`/v1/invitations/${code}/rsvp`, { method: "POST", body: { status, places, note } });
    return { status: inv.guest.rsvp_status, places: inv.guest.rsvp_places, note: inv.guest.rsvp_note, saved: true };
  } catch (e) {
    return { status, places, note, error: messageFor(e) };
  }
}
