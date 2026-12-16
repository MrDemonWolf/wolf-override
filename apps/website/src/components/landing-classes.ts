/*
 * Tailwind class lists the landing page and /press/ repeat. They live in a plain module, not in a component file,
 * so both the server-rendered page and the client phone menu can import them as strings.
 */

/** Sticky landing navigation, including the safe-area inset, stays clear of focused anchor targets. */
export const landingRoot = 'flow-root bg-ink [overflow-wrap:anywhere] text-text scheme-dark [html:has(&)]:scroll-pt-[calc(5.5rem+env(safe-area-inset-top))]';

/** Content column of the landing sections and footer: up to 1240px. Cap the gutters to keep room for zoomed text. */
export const landingWidth = 'mx-auto w-[min(100%-96px,1240px)] menu:w-[calc(100%-64px)] phone:w-[calc(100%-40px)]';

/** Body copy under a section heading. */
export const sectionCopy = 'mb-5 max-w-[58ch] leading-[1.8] text-muted';

/** Container shared by press downloads, samples and contact links. */
export const card = 'rounded-card border border-line-strong bg-surface';

/**
 * Bulleted list on a dark page: muted copy with accent markers, one idea per item. Add a max-w-*
 * or text-* utility where a list needs its own measure or size.
 */
export const bulletList = 'flex list-disc flex-col gap-2 pl-5 leading-[1.6] text-muted marker:text-accent';

/** Link inside running copy: accent colour, underlined. For a link that closes a section use inlineLink. */
export const textLink = 'text-accent underline underline-offset-4';

/** Shared 48 px primary action for players and press. Buttons wrap safely at larger text sizes. */
export const primaryButton =
  'inline-flex max-w-full min-h-12 items-center justify-center gap-3 rounded-full bg-brand-blue px-6 py-3 text-center font-semibold text-panel transition-colors hover-always:bg-brand-hover motion-reduce:transition-none';

/** Secondary action, with a 44 px touch target. */
export const chipLink =
  'inline-flex max-w-full min-h-11 items-center justify-center gap-2 rounded-full border border-line-strong px-4 py-2 text-center text-sm font-semibold text-text transition-colors hover-always:border-accent hover-always:text-accent motion-reduce:transition-none';

/** Underlined accent link that closes a section. */
export const inlineLink =
  'inline-flex max-w-full min-h-11 items-center gap-3 py-[.65rem] leading-[1.5] text-accent underline underline-offset-[5px]';

/** Links of the header navigation and the phone menu. */
export const navLink =
  'inline-flex min-h-11 items-center gap-2 px-3 py-2 text-sm font-semibold text-text transition-colors hover-always:text-accent aria-[current=page]:text-accent motion-reduce:transition-none';

/** Shared page heading band for guides and press resources. */
export const pageMasthead = 'border-b border-line bg-[radial-gradient(ellipse_at_top_left,var(--color-smoke),var(--color-panel)_54%,var(--color-ink)_88%)]';

/** Compact in-page navigation with a full-size keyboard and touch target. */
export const jumpLink = 'inline-flex min-h-11 items-center rounded-full border border-line-strong bg-panel/60 px-3 py-2 text-sm font-semibold text-text hover-always:border-accent hover-always:text-accent';
