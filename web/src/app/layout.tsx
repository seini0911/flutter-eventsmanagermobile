import type { Metadata, Viewport } from "next";
import { Inter, Plus_Jakarta_Sans } from "next/font/google";
import Link from "next/link";
import "./globals.css";

// Fonts are subset and self-hosted by next/font (no third-party request at runtime).
const inter = Inter({ variable: "--font-inter", subsets: ["latin"], display: "swap" });
const jakarta = Plus_Jakarta_Sans({ variable: "--font-jakarta", subsets: ["latin"], weight: ["600", "700", "800"], display: "swap" });

export const metadata: Metadata = {
  title: { default: "JOSENT · Join, Share & Enjoy Events", template: "%s · JOSENT" },
  description: "Organisez vos événements, réservez des salles et invitez vos proches, partout au Cameroun.",
};

export const viewport: Viewport = { themeColor: "#6233bc", width: "device-width", initialScale: 1 };

export default function RootLayout({ children }: LayoutProps<"/">) {
  return (
    <html lang="fr" className={`${inter.variable} ${jakarta.variable} h-full antialiased`}>
      <body className="flex min-h-full flex-col font-sans">
        <header className="mx-auto flex w-full max-w-5xl items-center justify-between px-5 py-4">
          <Link href="/" className="flex items-center gap-2" aria-label="JOSENT, accueil">
            <span className="grid size-9 place-items-center rounded-xl bg-primary font-display text-lg font-extrabold text-white">J</span>
            <span className="font-display text-xl font-extrabold tracking-tight text-primary">JOSENT</span>
          </Link>
          <nav className="flex items-center gap-2 text-sm font-semibold">
            <Link href="/compte" className="rounded-full px-4 py-2 text-primary hover:bg-primary-fixed/60">Mon compte</Link>
          </nav>
        </header>
        <main className="mx-auto w-full max-w-5xl flex-1 px-5 pb-16">{children}</main>
        <footer className="border-t border-black/5 py-6 text-center text-xs text-ink-muted">
          JOSENT · Join, Share &amp; Enjoy Events · Cameroun
        </footer>
      </body>
    </html>
  );
}
