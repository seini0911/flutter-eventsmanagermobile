import Link from "next/link";

export default function NotFound() {
  return (
    <div className="mx-auto max-w-md pt-16 text-center">
      <p className="font-display text-6xl font-extrabold text-primary">404</p>
      <p className="mt-3 text-ink-muted">Cette page n&apos;existe pas.</p>
      <Link href="/" className="btn-primary mt-6">Retour à l&apos;accueil</Link>
    </div>
  );
}
