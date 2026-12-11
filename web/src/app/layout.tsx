import type { Metadata, Viewport } from "next";
import localFont from "next/font/local";
import Link from "next/link";
import { Suspense } from "react";
import { HeaderNav, MobileTabBar } from "@/components/nav";
import { initials } from "@/lib/format";
import { currentUser } from "@/lib/session";
import "./globals.css";

// The same variable fonts as the app (OFL, from google/fonts), Latin subset as woff2:
// no third-party request at runtime and no network needed to build.
const inter = localFont({ src: "./fonts/Inter.woff2", variable: "--font-inter", weight: "100 900", display: "swap" });
const jakarta = localFont({
  src: "./fonts/PlusJakartaSans.woff2",
  variable: "--font-jakarta",
  weight: "200 800",
  display: "swap",
  preload: false, // headings only; the body font is the one worth preloading on 2G/3G
});

export const metadata: Metadata = {
  title: { default: "JOSENT · Join, Share & Enjoy Events", template: "%s · JOSENT" },
  description: "Organisez vos événements, réservez des salles et invitez vos proches, partout au Cameroun.",
};

export const viewport: Viewport = { themeColor: "#6233bc", width: "device-width", initialScale: 1 };

export default function RootLayout({ children }: LayoutProps<"/">) {
  return (
    <html lang="fr" className={`${inter.variable} ${jakarta.variable} h-full antialiased`}>
      <body className="flex min-h-full flex-col font-sans">
        {/* Stays still during page transitions: the content moves, not the frame. */}
        <header style={{ viewTransitionName: "site-header" }} className="sticky top-0 z-40 border-b border-black/5 bg-surface/75 backdrop-blur-xl">
          <div className="mx-auto flex w-full max-w-6xl items-center justify-between px-5 py-3">
            <Link href="/" className="group flex items-center gap-2.5" aria-label="JOSENT, accueil">
              <span className="grid size-9 place-items-center rounded-xl bg-gradient-to-br from-primary-container to-primary font-display text-lg font-extrabold text-white shadow-[0_6px_16px_-6px_rgb(98_51_188/0.8)] transition group-hover:rotate-[-6deg] group-hover:scale-105">J</span>
              <span className="whitespace-nowrap font-display text-xl font-extrabold tracking-tight text-ink">
                JOSENT<span className="ml-0.5 inline-block size-2 -translate-y-2.5 rounded-full bg-gold" aria-hidden />
              </span>
            </Link>
            {/* Who is signed in is read per request; the rest of the frame is static. */}
            <Suspense fallback={<span className="size-10" />}>
              <SessionNav />
            </Suspense>
          </div>
        </header>
        <main className="mx-auto w-full max-w-6xl flex-1 px-5 pb-20">{children}</main>
        <footer className="border-t border-black/5 py-8 text-center text-xs text-ink-muted">
          <span className="font-display font-bold text-ink">JOSENT</span> · Join, Share &amp; Enjoy Events · Cameroun · FR / EN
        </footer>
        <Suspense fallback={null}>
          <SessionTabs />
        </Suspense>
      </body>
    </html>
  );
}

async function SessionNav() {
  const user = await currentUser();
  return <HeaderNav signedIn={user !== null} initials={typeof user === "object" && user ? initials(user.name) : ""} />;
}

/** The app's bottom bar on phones, for signed-in visitors. */
async function SessionTabs() {
  return (await currentUser()) ? <MobileTabBar /> : null;
}
