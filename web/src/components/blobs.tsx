/** Soft light blobs drifting slowly behind dark sections. */
export function Blobs() {
  return (
    <div className="pointer-events-none absolute inset-0" aria-hidden>
      <span className="absolute -left-24 -top-24 size-96 rounded-full bg-[#B48CFF]/35 blur-3xl [animation:drift_18s_ease-in-out_infinite]" />
      <span className="absolute -right-20 top-0 size-80 rounded-full bg-gold/25 blur-3xl [animation:drift_22s_ease-in-out_infinite_reverse]" />
      <span className="absolute bottom-[-8rem] right-1/4 size-96 rounded-full bg-primary-container/40 blur-3xl [animation:drift_26s_ease-in-out_infinite]" />
    </div>
  );
}
