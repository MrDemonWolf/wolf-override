import type { ComponentProps } from 'react';
import { card } from '@/components/landing-classes';

/** Expandable historical notes. The game's exported changelog skips this content. */
export function Details(props: ComponentProps<'details'>) {
  return <details {...props} className={`${card} my-5 space-y-4 px-4 py-3`} />;
}

/** Keep the native keyboard interaction for a notes disclosure. */
export function Summary(props: ComponentProps<'summary'>) {
  return <summary {...props} className="cursor-pointer rounded-sm py-1 font-semibold text-text" />;
}

/** Highlight status and rights notes within the unchanged reference copy. */
export function Callout({ title, children }: Pick<ComponentProps<'aside'>, 'title' | 'children'> & { type?: string }) {
  return (
    <aside className="my-5 space-y-2 rounded-control border-s-4 border-accent bg-surface px-4 py-3">
      {title && <p className="font-semibold text-text">{title}</p>}
      {children}
    </aside>
  );
}
