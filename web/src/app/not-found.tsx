import Link from "next/link";
import { Page } from "@/components/page";

export default function NotFound() {
  return (
    <Page>
      <div className="mx-auto max-w-md animate-rise pt-20 text-center">
        <p className="bg-gradient-to-br from-primary-container to-primary bg-clip-text font-display text-8xl font-extrabold text-transparent">404</p>
        <p className="mt-3 text-ink-muted">Cette page n&apos;existe pas.</p>
        <Link href="/" className="btn-primary mt-6">Retour à l&apos;accueil</Link>
      </div>
    </Page>
  );
}
