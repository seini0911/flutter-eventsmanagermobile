"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { Icon, type IconName } from "./icons";

const links: { href: string; label: string; icon: IconName }[] = [
  { href: "/decouvrir", label: "Découvrir", icon: "explore" },
  { href: "/evenements", label: "Mes événements", icon: "event" },
  { href: "/studio", label: "Studio", icon: "palette" },
];

const isActive = (path: string, href: string) => path === href || path.startsWith(href + "/");

/** The header's links: the app's sections when signed in, sign-in otherwise. */
export function HeaderNav({ signedIn, initials }: { signedIn: boolean; initials: string }) {
  const path = usePathname();
  return (
    <nav className="flex items-center gap-1 text-sm font-semibold" aria-label="Principal">
      {(signedIn ? links : links.slice(0, 1)).map((l) => {
        const active = isActive(path, l.href);
        return (
          <Link key={l.href} href={l.href} aria-current={active ? "page" : undefined}
            className={`relative hidden whitespace-nowrap rounded-full px-4 py-2 transition md:inline-block ${active ? "bg-primary-fixed/70 text-primary" : "text-ink-muted hover:bg-primary-fixed/50 hover:text-primary"}`}>
            {l.label}
          </Link>
        );
      })}
      {signedIn ? (
        <Link href="/profil" aria-label="Mon profil" aria-current={isActive(path, "/profil") ? "page" : undefined}
          className="ring-spin ml-2 grid size-10 place-items-center rounded-full p-[2.5px] transition hover:scale-105">
          <span className="grid size-full place-items-center rounded-full bg-gradient-to-br from-primary-container to-[#2D1B55] font-display text-sm font-extrabold text-white">
            {initials || <Icon name="person" className="size-5" />}
          </span>
        </Link>
      ) : (
        <Link href="/connexion" className="btn-primary ml-1 h-10 whitespace-nowrap px-5 text-sm">Se connecter</Link>
      )}
    </nav>
  );
}

const tabs: { href: string; label: string; icon: IconName }[] = [
  { href: "/", label: "Accueil", icon: "home" },
  { href: "/decouvrir", label: "Découvrir", icon: "explore" },
  { href: "/evenements", label: "Événements", icon: "event" },
  { href: "/studio", label: "Studio", icon: "palette" },
  { href: "/profil", label: "Profil", icon: "person" },
];

/** On phones, the same floating bottom bar as the app, with a sliding pill. */
export function MobileTabBar() {
  const path = usePathname();
  const section = path.startsWith("/e/") ? "/decouvrir" : path.startsWith("/i/") ? "/evenements" : path;
  const index = tabs.findIndex((t) => (t.href === "/" ? section === "/" : isActive(section, t.href)));
  return (
    <>
      <div className="h-24 md:hidden" aria-hidden />
      <nav aria-label="Sections" style={{ viewTransitionName: "tab-bar" }}
        className="fixed inset-x-3 bottom-3 z-40 h-[68px] rounded-[26px] bg-white/95 shadow-[0_12px_30px_-6px_rgb(98_51_188/0.3)] ring-1 ring-primary/10 backdrop-blur-xl md:hidden">
        <span aria-hidden className={`absolute top-[9px] ${index < 0 ? "opacity-0" : ""} h-8 w-[52px] rounded-full bg-gradient-to-r from-primary-container to-[#5B34B5] shadow-[0_4px_14px_rgb(123_79_214/0.45)] transition-[left,opacity] duration-500 ease-[cubic-bezier(0.34,1.56,0.64,1)]`}
          style={{ left: `calc(${(Math.max(index, 0) + 0.5) * 20}% - 26px)` }} />
        <ul className="relative grid h-full grid-cols-5">
          {tabs.map((t, i) => (
            <li key={t.href}>
              <Link href={t.href} aria-current={i === index ? "page" : undefined}
                className={`flex h-full flex-col items-center pt-[13px] text-[11px] transition ${i === index ? "font-extrabold text-primary" : "font-medium text-ink-muted"}`}>
                <Icon name={t.icon} className={`size-[22px] transition duration-300 ${i === index ? "scale-110 text-white" : ""}`} />
                <span className="mt-[7px]">{t.label}</span>
              </Link>
            </li>
          ))}
        </ul>
      </nav>
    </>
  );
}
