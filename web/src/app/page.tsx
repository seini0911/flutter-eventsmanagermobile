import Link from "next/link";
import { Page } from "@/components/page";

const features = [
  { icon: "✉", tint: "bg-primary-fixed text-primary", title: "Faire-part et invitations", text: "Créez un design au Studio, envoyez-le par WhatsApp ou SMS. Vos invités répondent sans application ni compte, même en 3G." },
  { icon: "⌂", tint: "bg-success-fixed/70 text-success", title: "Salles des mairies et privées", text: "Disponibilités en temps réel, demande en ligne et suivi de l'approbation, étape par étape." },
  { icon: "★", tint: "bg-gold-fixed text-gold-deep", title: "Prestataires de confiance", text: "Traiteurs, décorateurs, photographes : comparez les devis et réservez au même endroit." },
  { icon: "◎", tint: "bg-danger-fixed text-danger", title: "Paiement Mobile Money", text: "MTN MoMo et Orange Money. Le paiement va directement au bénéficiaire : JOSENT ne détient jamais vos fonds." },
];

const steps = [
  { n: "1", title: "Créez", text: "Votre événement et son faire-part en quelques minutes, depuis votre téléphone." },
  { n: "2", title: "Invitez", text: "Un lien personnel par invité, envoyé par WhatsApp ou SMS. Les réponses arrivent en direct." },
  { n: "3", title: "Célébrez", text: "Le jour J, l'accueil scanne les invitations. Tout le monde est à sa place." },
];

export default function Home() {
  return (
    <Page>
      <Hero />

      <section className="mt-20" aria-labelledby="features">
        <p className="reveal text-xs font-semibold uppercase tracking-[0.14em] text-primary">Tout au même endroit</p>
        <h2 id="features" className="reveal mt-2 max-w-2xl font-display text-3xl font-extrabold tracking-tight sm:text-4xl">
          De la première idée au dernier invité.
        </h2>
        <div className="mt-8 grid gap-4 sm:grid-cols-2">
          {features.map((f) => (
            <article key={f.title} className="card reveal group transition duration-300 hover:-translate-y-1 hover:shadow-[0_18px_40px_-18px_rgb(98_51_188/0.45)]">
              <span className={`grid size-12 place-items-center rounded-2xl text-xl transition duration-300 group-hover:scale-110 group-hover:rotate-[-6deg] ${f.tint}`} aria-hidden>{f.icon}</span>
              <h3 className="mt-4 font-display text-lg font-bold">{f.title}</h3>
              <p className="mt-1.5 text-sm leading-relaxed text-ink-muted">{f.text}</p>
            </article>
          ))}
        </div>
      </section>

      <section className="mt-20" aria-labelledby="how">
        <h2 id="how" className="reveal font-display text-3xl font-extrabold tracking-tight sm:text-4xl">Créez, invitez, célébrez.</h2>
        <ol className="mt-8 grid gap-4 sm:grid-cols-3">
          {steps.map((s) => (
            <li key={s.n} className="reveal relative overflow-hidden rounded-[var(--radius-card)] bg-surface-low p-6 ring-1 ring-black/5">
              <span className="absolute -right-3 -top-6 font-display text-[7rem] font-extrabold leading-none text-primary/[0.07]" aria-hidden>{s.n}</span>
              <span className="grid size-9 place-items-center rounded-full bg-primary font-display text-sm font-bold text-white">{s.n}</span>
              <h3 className="mt-4 font-display text-xl font-bold">{s.title}</h3>
              <p className="mt-1.5 text-sm leading-relaxed text-ink-muted">{s.text}</p>
            </li>
          ))}
        </ol>
      </section>

      <section className="reveal relative mt-20 overflow-hidden rounded-[2rem] bg-[#2D1B55] px-6 py-14 text-center text-white sm:px-12">
        <Blobs />
        <div className="relative">
          <h2 className="font-display text-3xl font-extrabold tracking-tight sm:text-4xl">Votre prochain événement commence ici.</h2>
          <p className="mx-auto mt-3 max-w-xl text-white/80">Gratuit pour commencer. Aucun compte n&apos;est nécessaire pour vos invités.</p>
          <div className="mt-8 flex flex-wrap justify-center gap-3">
            <Link href="/connexion" className="btn bg-white text-primary shadow-lg hover:-translate-y-0.5 active:scale-[0.98]">Commencer →</Link>
          </div>
        </div>
      </section>
    </Page>
  );
}

function Hero() {
  return (
    <section className="relative mt-6 overflow-hidden rounded-[2rem] bg-gradient-to-br from-[#2D1B55] via-[#4A2A8F] to-primary-container px-6 pb-12 pt-12 text-white sm:px-12 lg:pb-16">
      <Blobs />
      <div className="relative grid items-center gap-10 lg:grid-cols-[1.1fr_0.9fr]">
        <div>
          <p className="pill animate-rise bg-white/12 text-white ring-1 ring-white/20">
            <span className="size-1.5 rounded-full bg-gold" aria-hidden /> Join, Share &amp; Enjoy Events
          </p>
          <h1 className="mt-5 animate-rise font-display text-4xl font-extrabold leading-[1.08] tracking-tight [animation-delay:80ms] sm:text-6xl">
            Vos événements,{" "}
            <span className="bg-[linear-gradient(90deg,#F9D77E,#E8B54A,#F9D77E)] bg-[length:200%_auto] bg-clip-text text-transparent [animation:shimmer_6s_linear_infinite]">
              du faire-part au dernier invité.
            </span>
          </h1>
          <p className="mt-5 max-w-xl animate-rise text-lg text-white/85 [animation-delay:160ms]">
            Faire-part, salles, prestataires et invités : tout votre événement au même endroit, partout au Cameroun.
          </p>
          <div className="mt-8 flex animate-rise flex-wrap gap-3 [animation-delay:240ms]">
            <Link href="/connexion" className="btn bg-gold text-ink shadow-[0_12px_28px_-12px_rgb(245_165_36/0.9)] hover:-translate-y-0.5 hover:bg-gold-fixed active:scale-[0.98]">Commencer →</Link>
            <a href="#features" className="btn bg-white/10 text-white ring-1 ring-white/25 hover:bg-white/20">Découvrir</a>
          </div>
          <div className="mt-8 flex animate-rise flex-wrap items-center gap-2 text-xs font-semibold [animation-delay:320ms]">
            <span className="rounded-full bg-[#FFCC00] px-3 py-1 text-[#1F1530]">MTN MoMo</span>
            <span className="rounded-full bg-[#FF7900] px-3 py-1 text-white">Orange Money</span>
            <span className="text-white/70">· Paiement direct au bénéficiaire</span>
          </div>
        </div>
        <Showcase />
      </div>
    </section>
  );
}

/** The two invitation cards of the mobile welcome screen, floating gently. */
function Showcase() {
  return (
    <div className="relative mx-auto h-[340px] w-full max-w-[380px] animate-rise [animation-delay:200ms]" aria-hidden>
      <div className="absolute left-[38%] top-2 h-[250px] w-[200px] rotate-[6deg] rounded-[22px] bg-gradient-to-br from-[#1F1530] to-[#3A2470] shadow-2xl [animation:float-tilt_6s_ease-in-out_infinite]">
        <span className="absolute right-4 top-4 rounded-full bg-white px-2.5 py-1 text-[9px] font-extrabold tracking-wider text-[#2D1B55]">ANNIVERSAIRE</span>
        <span className="absolute right-6 top-16 size-16 rounded-full bg-[#1FB58F]" />
        <span className="absolute bottom-5 right-5 text-gold">✦</span>
      </div>
      <div className="absolute left-[4%] top-10 h-[270px] w-[220px] rotate-[-5deg] rounded-[22px] bg-white p-3 shadow-2xl [animation:float_5s_ease-in-out_infinite]">
        <div className="flex h-full flex-col items-center justify-center rounded-t-[110px] rounded-b-xl border border-[#E8B54A] bg-[#F7F4FD] text-center">
          <p className="text-[10px] font-bold tracking-[0.25em] text-primary-container">INVITATION</p>
          <p className="mt-3 font-display text-3xl font-semibold italic leading-tight text-[#C98E1F]">Brenda &amp;<br />Junior</p>
          <span className="my-3 h-px w-16 bg-[#E8B54A]" />
          <p className="font-display text-sm font-bold tracking-wider text-ink">14 · 02 · 2027</p>
          <p className="text-xs text-ink-muted">Douala</p>
        </div>
      </div>
      <span className="absolute bottom-6 left-0 rounded-full bg-white px-3.5 py-2 text-xs font-bold text-ink shadow-xl [animation:float_5.5s_ease-in-out_infinite_0.8s]">
        <span className="text-[#1FB58F]">●</span> RSVP confirmé
      </span>
      <span className="absolute bottom-0 right-0 rounded-full bg-gold px-3.5 py-2 text-xs font-bold text-ink shadow-xl [animation:float_6s_ease-in-out_infinite_1.6s]">
        ✦ Prêt pour WhatsApp Status
      </span>
    </div>
  );
}

/** Soft light blobs drifting slowly behind dark sections. */
function Blobs() {
  return (
    <div className="pointer-events-none absolute inset-0" aria-hidden>
      <span className="absolute -left-24 -top-24 size-96 rounded-full bg-[#B48CFF]/35 blur-3xl [animation:drift_18s_ease-in-out_infinite]" />
      <span className="absolute -right-20 top-0 size-80 rounded-full bg-gold/25 blur-3xl [animation:drift_22s_ease-in-out_infinite_reverse]" />
      <span className="absolute bottom-[-8rem] right-1/4 size-96 rounded-full bg-primary-container/40 blur-3xl [animation:drift_26s_ease-in-out_infinite]" />
    </div>
  );
}
