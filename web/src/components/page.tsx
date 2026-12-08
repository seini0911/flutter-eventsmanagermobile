import { ViewTransition } from "react";

/**
 * Wraps a page's content so route changes fade through: the old page fades
 * and lifts away, the new one fades and settles in (like the mobile app).
 * Put it in each page, not the layout: layouts persist, so enter/exit never fire there.
 * Browsers without View Transitions simply switch pages.
 */
export function Page({ children }: { children: React.ReactNode }) {
  return (
    <ViewTransition enter="page-in" exit="page-out" default="none">
      <div>{children}</div>
    </ViewTransition>
  );
}
