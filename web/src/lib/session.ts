import "server-only";
import { cache } from "react";
import { cookies } from "next/headers";
import { redirect } from "next/navigation";
import { api, ApiError, type Tokens, type User } from "./api";

// Tokens live in httpOnly cookies: JavaScript in the page cannot read them.
const ACCESS = "josent_at";
const REFRESH = "josent_rt";
const secure = process.env.NODE_ENV === "production" && process.env.COOKIE_INSECURE !== "1";

export async function saveTokens(t: Tokens) {
  const jar = await cookies();
  const base = { httpOnly: true, secure, sameSite: "lax" as const, path: "/" };
  jar.set(ACCESS, t.access_token, { ...base, expires: new Date(t.access_expires_at) });
  jar.set(REFRESH, t.refresh_token, { ...base, expires: new Date(t.refresh_expires_at) });
}

export async function clearTokens() {
  const jar = await cookies();
  jar.delete(ACCESS);
  jar.delete(REFRESH);
}

export async function accessToken() {
  return (await cookies()).get(ACCESS)?.value;
}

export async function refreshToken() {
  return (await cookies()).get(REFRESH)?.value;
}

/**
 * The signed-in user, or a redirect: to /auth/refresh when only the refresh
 * token is left (cookies can only be rewritten there), else to /connexion.
 * Call it inside a <Suspense> boundary (it reads cookies at request time).
 */
export async function requireUser(next: string): Promise<{ user: User; token: string }> {
  const token = await accessToken();
  if (token) {
    try {
      return { user: await api<User>("/v1/me", { token }), token };
    } catch (e) {
      if (!(e instanceof ApiError) || e.status !== 401) throw e;
    }
  }
  if (await refreshToken()) redirect(`/auth/refresh?next=${encodeURIComponent(next)}`);
  redirect(`/connexion?next=${encodeURIComponent(next)}`);
}

/**
 * Who is signed in, for the header: the user, "stale" when only the refresh
 * token is left (the next protected page renews it), or null.
 * Call it inside a <Suspense> boundary.
 */
export const currentUser = cache(async (): Promise<User | "stale" | null> => {
  const token = await accessToken();
  if (token) {
    try {
      return await api<User>("/v1/me", { token });
    } catch (e) {
      if (!(e instanceof ApiError) || e.status !== 401) return (await refreshToken()) ? "stale" : null;
    }
  }
  return (await refreshToken()) ? "stale" : null;
});

/** The access token for an optional call, e.g. "am I going to this public event?". */
export async function optionalToken() {
  return accessToken();
}

/** Only allow same-site relative paths after sign-in (no open redirect). */
export function safeNext(next: string | null | undefined, fallback = "/evenements") {
  return next && next.startsWith("/") && !next.startsWith("//") && !next.startsWith("/\\") ? next : fallback;
}
