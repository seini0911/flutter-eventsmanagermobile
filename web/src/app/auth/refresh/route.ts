import type { NextRequest } from "next/server";
import { api, type Tokens } from "@/lib/api";
import { clearTokens, refreshToken, safeNext, saveTokens } from "@/lib/session";

// Renews the session (cookies can be rewritten in a route handler, not during
// page rendering), then returns to the page the user was on.
export async function GET(req: NextRequest) {
  const next = safeNext(req.nextUrl.searchParams.get("next"));
  const rt = await refreshToken();
  if (rt) {
    try {
      const { tokens } = await api<{ tokens: Tokens }>("/v1/auth/refresh", { method: "POST", body: { refresh_token: rt } });
      await saveTokens(tokens);
      return redirectTo(next);
    } catch {
      // expired, revoked or reused: sign in again
    }
  }
  await clearTokens();
  return redirectTo(`/connexion?next=${encodeURIComponent(next)}`);
}

// A relative Location: the browser stays on the host it used. Behind the
// reverse proxy, req.url is the internal address (http://0.0.0.0:3000).
function redirectTo(path: string) {
  return new Response(null, { status: 307, headers: { Location: path, "Cache-Control": "no-store" } });
}
