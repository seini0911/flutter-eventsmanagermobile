"use server";

import { redirect } from "next/navigation";
import { api } from "@/lib/api";
import { accessToken, clearTokens } from "@/lib/session";

export async function signOut() {
  const token = await accessToken();
  if (token) {
    await api("/v1/auth/logout", { method: "POST", token }).catch(() => undefined);
  }
  await clearTokens();
  redirect("/");
}
