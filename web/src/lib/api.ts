import "server-only";
import { headers as requestHeaders } from "next/headers";
import type { components } from "./api-types";

// Server-side client for the Go API. The browser never calls the API directly
// and never sees a token: pages and server actions call it from the server.
export type User = components["schemas"]["User"];
export type Tokens = components["schemas"]["Tokens"];
export type MyTenant = components["schemas"]["MyTenant"];
export type Problem = components["schemas"]["Problem"];
export type Ready = components["schemas"]["Ready"];
export type Invitation = components["schemas"]["Invitation"];
export type EventPart = components["schemas"]["EventPart"];
export type EventType = components["schemas"]["EventType"];
export type Event = components["schemas"]["Event"];
export type Guest = components["schemas"]["Guest"];
export type City = components["schemas"]["City"];
export type PublicEvent = components["schemas"]["PublicEvent"];
export type Participation = components["schemas"]["Participation"];
export type Attendance = components["schemas"]["Attendance"];

const BASE = process.env.API_INTERNAL_URL ?? "http://localhost:18080";

export class ApiError extends Error {
  constructor(
    public status: number,
    public problem: Partial<Problem>,
    public retryAfter?: number,
  ) {
    super(problem.detail ?? `API error ${status}`);
  }
  get code() {
    return this.problem.code ?? "unknown";
  }
}

type Options = { method?: string; body?: unknown; token?: string; headers?: Record<string, string>; timeoutMs?: number };

export async function api<T>(path: string, opts: Options = {}): Promise<T> {
  const headers: Record<string, string> = { Accept: "application/json", ...opts.headers };
  if (opts.body !== undefined) headers["Content-Type"] = "application/json";
  if (opts.token) headers.Authorization = `Bearer ${opts.token}`;
  const forwarded = await visitorAddress();
  if (forwarded) headers["X-Forwarded-For"] = forwarded;
  const res = await fetch(BASE + path, {
    method: opts.method ?? "GET",
    headers,
    body: opts.body === undefined ? undefined : JSON.stringify(opts.body),
    cache: "no-store",
    signal: AbortSignal.timeout(opts.timeoutMs ?? 10_000),
  });
  if (res.status === 204) return undefined as T;
  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    const retry = Number(res.headers.get("Retry-After")) || undefined;
    throw new ApiError(res.status, data as Partial<Problem>, retry);
  }
  return data as T;
}

/**
 * The visitor's address as the reverse proxy reported it. The API rate-limits
 * sign-in per client IP: without this, every web visitor would share the web
 * server's address. (The API trusts the header only outside dev, behind the proxy.)
 */
async function visitorAddress(): Promise<string | undefined> {
  // Only called during a request (pages, server actions, route handlers).
  return (await requestHeaders()).get("x-forwarded-for")?.split(",")[0]?.trim() || undefined;
}

/** French message for an API error code (the API's own messages are in English). */
export function messageFor(err: unknown): string {
  if (!(err instanceof ApiError)) return "Le service est momentanément indisponible. Réessayez dans un instant.";
  switch (err.code) {
    case "invalid_phone":
      return "Numéro invalide. Exemple : 6 90 00 00 01.";
    case "invalid_code":
      return "Code incorrect ou expiré.";
    case "rate_limited":
      return err.retryAfter
        ? `Trop de tentatives. Réessayez dans ${formatWait(err.retryAfter)}.`
        : "Trop de tentatives. Réessayez plus tard.";
    case "event_cancelled":
      return "Cet événement a été annulé.";
    case "event_full":
      return "Cet événement est complet.";
    case "guest_exists":
      return "Ce numéro est déjà invité.";
    case "invalid_request":
      return "Vérifiez les informations saisies.";
    case "not_found":
      return "Invitation introuvable.";
    case "unauthorized":
      return "Votre session a expiré. Reconnectez-vous.";
    default:
      return "Une erreur est survenue. Réessayez.";
  }
}

function formatWait(s: number) {
  if (s < 60) return `${s} s`;
  const m = Math.ceil(s / 60);
  return m < 60 ? `${m} min` : `${Math.ceil(m / 60)} h`;
}
