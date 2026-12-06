import { NextResponse, type NextRequest } from "next/server";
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
      return NextResponse.redirect(new URL(next, req.url));
    } catch {
      // expired, revoked or reused: sign in again
    }
  }
  await clearTokens();
  return NextResponse.redirect(new URL(`/connexion?next=${encodeURIComponent(next)}`, req.url));
}
