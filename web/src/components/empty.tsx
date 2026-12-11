import Link from "next/link";
import { Icon, type IconName } from "./icons";

/** An empty or failed list: an icon, a title, a sentence, and maybe a way forward. */
export function Empty({ title, text, cta, icon = "explore" }: { title: string; text: string; cta?: { href: string; label: string }; icon?: IconName }) {
  return (
    <div className="mx-auto mt-14 max-w-md animate-rise text-center">
      <span className="mx-auto grid size-16 place-items-center rounded-3xl bg-primary-fixed text-primary [animation:float_5s_ease-in-out_infinite]"><Icon name={icon} className="size-8" /></span>
      <h2 className="mt-4 font-display text-xl font-bold">{title}</h2>
      <p className="mt-1.5 text-ink-muted">{text}</p>
      {cta && <Link href={cta.href} className="btn-primary mt-6"><Icon name="plus" /> {cta.label}</Link>}
    </div>
  );
}
