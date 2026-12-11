import Link from "next/link";
import { Blobs } from "./blobs";

/**
 * The top of a main page, like the app's: the violet gradient with drifting
 * light, a faint grid, an eyebrow with a breathing dot, a large title, and
 * glass content below (figures, search, tabs…).
 */
export function AuroraHeader({
  eyebrow, title, subtitle, actions, children,
}: {
  eyebrow?: string;
  title: React.ReactNode;
  subtitle?: React.ReactNode;
  actions?: React.ReactNode;
  children?: React.ReactNode;
}) {
  return (
    <section className="relative mt-6 overflow-hidden rounded-[2rem] bg-gradient-to-br from-[#2D1B55] via-[#4A2A8F] to-primary-container px-5 py-7 text-white sm:px-10 sm:py-10">
      <Blobs />
      <div className="aurora-grid pointer-events-none absolute inset-0" aria-hidden />
      <div className="relative">
        <div className="flex min-h-10 items-center justify-between gap-3">
          {eyebrow ? (
            <p className="pill animate-rise whitespace-nowrap bg-white/10 text-[11px] uppercase tracking-[0.16em] text-white ring-1 ring-white/20">
              <span className="pulse-dot" aria-hidden /> {eyebrow}
            </p>
          ) : <span />}
          {actions && <div className="flex shrink-0 animate-rise items-center gap-2 whitespace-nowrap">{actions}</div>}
        </div>
        <h1 className="mt-4 animate-rise bg-gradient-to-r from-white to-[#E3D4FF] bg-clip-text pb-1 font-display text-3xl font-extrabold tracking-tight text-transparent [animation-delay:60ms] sm:text-5xl">
          {title}
        </h1>
        {subtitle && <div className="mt-2 max-w-2xl animate-rise text-white/80 [animation-delay:100ms]">{subtitle}</div>}
        {children && <div className="mt-6 animate-rise [animation-delay:140ms]">{children}</div>}
      </div>
    </section>
  );
}

/** A figure and its label on the violet backdrop. */
export function GlassStat({ value, label, accent = false }: { value: React.ReactNode; label: string; accent?: boolean }) {
  return (
    <div className="glass px-4 py-3">
      <p className={`font-display text-2xl font-extrabold ${accent ? "text-gold" : "text-white"}`}>{value}</p>
      <p className="truncate text-[11px] font-semibold text-white/75 sm:text-xs">{label}</p>
    </div>
  );
}

/** Two or three links shown as a segmented switch on the backdrop. */
export function GlassTabs({ tabs }: { tabs: { href: string; label: string; active: boolean }[] }) {
  return (
    <nav className="glass grid p-1" style={{ gridTemplateColumns: `repeat(${tabs.length}, minmax(0, 1fr))` }} aria-label="Vues">
      {tabs.map((t) => (
        <Link key={t.href} href={t.href} scroll={false} aria-current={t.active ? "page" : undefined}
          className={`rounded-full px-4 py-2.5 text-center text-sm font-extrabold transition duration-300 ${t.active ? "bg-white text-primary shadow-lg" : "text-white hover:bg-white/10"}`}>
          {t.label}
        </Link>
      ))}
    </nav>
  );
}
