import type { Metadata } from "next";
import Link from "next/link";
import { AuroraHeader } from "@/components/aurora";
import { Icon } from "@/components/icons";
import { Page } from "@/components/page";

export const metadata: Metadata = { title: "Studio" };

const coming = [
  { title: "Faire-part", text: "Des modèles pour chaque occasion, à vos couleurs, avec vos photos." },
  { title: "Statut WhatsApp", text: "Le même design au format vertical, prêt à partager." },
  { title: "Programme et menu", text: "Imprimables ou à montrer sur téléphone le jour J." },
];

export default function StudioPage() {
  return (
    <Page>
      <AuroraHeader eyebrow="Bientôt" title="Studio"
        subtitle={<p>Créez vos faire-part et visuels en quelques minutes, puis envoyez-les à vos invités avec leur lien personnel.</p>}>
        <Link href="/evenements/nouveau" className="btn bg-gold text-ink hover:bg-gold-fixed"><Icon name="plus" /> Créer un événement en attendant</Link>
      </AuroraHeader>
      <div className="mt-8 grid gap-4 sm:grid-cols-3">
        {coming.map((c, i) => (
          <article key={c.title} style={{ animationDelay: `${i * 80}ms` }} className="card animate-rise">
            <span className="grid size-12 place-items-center rounded-2xl bg-gradient-to-br from-primary-container to-[#2D1B55] text-white [animation:float_5s_ease-in-out_infinite]"><Icon name="palette" /></span>
            <h2 className="mt-4 font-display text-lg font-bold">{c.title}</h2>
            <p className="mt-1 text-sm text-ink-muted">{c.text}</p>
          </article>
        ))}
      </div>
    </Page>
  );
}
