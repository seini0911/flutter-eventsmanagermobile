"use client";

import { useRouter, useSearchParams } from "next/navigation";
import { useEffect, useState, useTransition } from "react";
import { Icon } from "@/components/icons";

type Status = "idle" | "asking" | "denied" | "unavailable";

/**
 * Uses the browser's position (approximate is enough): asked when the button
 * is pressed, or at once when the visitor already allowed it.
 */
export function LocateButton({ located }: { located: boolean }) {
  const router = useRouter();
  const params = useSearchParams();
  const [status, setStatus] = useState<Status>("idle");
  const [pending, start] = useTransition();

  function locate() {
    if (!("geolocation" in navigator)) return setStatus("unavailable");
    setStatus("asking");
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        const p = new URLSearchParams(params);
        p.delete("ville");
        p.set("lat", pos.coords.latitude.toFixed(3)); // about 100 m: enough, and not more precise than needed
        p.set("lng", pos.coords.longitude.toFixed(3));
        setStatus("idle");
        start(() => router.replace(`/decouvrir?${p}`, { scroll: false }));
      },
      (err) => setStatus(err.code === err.PERMISSION_DENIED ? "denied" : "unavailable"),
      { enableHighAccuracy: false, timeout: 10_000, maximumAge: 10 * 60_000 },
    );
  }

  // Already allowed: no need to ask, use it straight away.
  useEffect(() => {
    if (located || !navigator.permissions) return;
    let live = true;
    navigator.permissions.query({ name: "geolocation" }).then((s) => {
      if (live && s.state === "granted" && !sessionStorage.getItem("josent-nogeo")) locate();
    }, () => undefined);
    return () => { live = false; };
    // eslint-disable-next-line react-hooks/exhaustive-deps -- once, on arrival
  }, []);

  function forget() {
    sessionStorage.setItem("josent-nogeo", "1");
    const p = new URLSearchParams(params);
    p.delete("lat");
    p.delete("lng");
    start(() => router.replace(p.size ? `/decouvrir?${p}` : "/decouvrir", { scroll: false }));
  }

  const busy = status === "asking" || pending;
  return (
    <span className="flex flex-wrap items-center gap-2" aria-live="polite">
      {located ? (
        <button type="button" onClick={forget} className="rounded-full px-3 py-1 font-semibold text-white underline-offset-4 hover:underline">Choisir une ville</button>
      ) : (
        <button type="button" onClick={locate} disabled={busy}
          className="inline-flex items-center gap-1.5 rounded-full bg-white/15 px-3 py-1 font-semibold text-white ring-1 ring-white/25 transition hover:bg-white/25 disabled:opacity-70">
          <Icon name="locate" className={`size-4 ${busy ? "animate-spin" : ""}`} />
          {busy ? "Localisation…" : "Utiliser ma position"}
        </button>
      )}
      {status === "denied" && <span className="text-gold-fixed">Position refusée : autorisez-la dans les réglages du navigateur, ou choisissez une ville.</span>}
      {status === "unavailable" && <span className="text-gold-fixed">Position indisponible. Choisissez une ville.</span>}
    </span>
  );
}
