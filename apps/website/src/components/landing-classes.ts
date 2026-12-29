/*
 * Tailwind class lists the landing page and /press/ repeat. They live in a plain module, not in a component file,
 * so both the server-rendered page and the client phone menu can import them as strings.
 */

/** Sticky landing navigation, including the safe-area inset, stays clear of focused anchor targets. */
export const landingRoot = 'flow-root bg-ink [overflow-wrap:anywhere] text-text scheme-dark [html:has(&)]:scroll-pt-[calc(5.5rem+env(safe-area-inset-top))]';

/** Content column of the landing sections and footer: 1152 px with responsive edge gutters. */
export const landingWidth = 'mx-auto w-[min(calc(100%-3.75rem),72rem)] phone:w-[calc(100%-2.5rem)]';

/** Wider crop for the homepage painting and its footer. Inner gutters scale down to 20 px on phones. */
export const homeWidth = 'mx-auto w-[calc(100%-clamp(2.5rem,8.5vw,7.5rem))] max-w-[100rem]';

/** Body copy under a section heading. */
export const sectionCopy = 'mb-4 max-w-[58ch] leading-[1.8] text-muted';

/** Container shared by press downloads, samples and contact links. */
export const card = 'rounded-card border border-line border-t-line-strong bg-surface';

/** Screenshot and cover frames: same corner as cards, distinct from tighter controls. */
export const mediaFrame = 'rounded-media';

/**
 * Bulleted list on a dark page: muted copy with accent markers, one idea per item. Add a max-w-*
 * or text-* utility where a list needs its own measure or size.
 */
export const bulletList = 'flex list-disc flex-col gap-2 pl-6 leading-[1.6] text-muted marker:text-accent';

/** Link inside running copy: accent colour, underlined. For a link that closes a section use inlineLink. */
export const textLink = 'text-accent underline underline-offset-4';

/** Shared 48 px primary action for players and press. Buttons wrap safely at larger text sizes. */
export const primaryButton =
  'inline-flex max-w-full min-h-12 items-center justify-center gap-3 rounded-control bg-signal px-6 py-3 text-center font-semibold text-ink transition-colors hover-always:bg-accent motion-reduce:transition-none';

/** Secondary action, with a 44 px touch target. */
export const chipLink =
  'inline-flex max-w-full min-h-11 items-center justify-center gap-2 rounded-control border border-line-strong px-4 py-2 text-center text-sm font-semibold text-text transition-colors hover-always:border-accent hover-always:text-accent motion-reduce:transition-none';

/** Underlined accent link that closes a section. */
export const inlineLink =
  'inline-flex max-w-full min-h-11 items-center gap-3 py-[.65rem] leading-[1.5] text-accent underline underline-offset-[5px]';

/** Links of the header navigation and the phone menu. */
export const navLink =
  'inline-flex min-h-11 items-center gap-2 px-3 py-2 text-sm font-medium transition-colors hover-always:text-accent aria-[current=page]:text-accent aria-[current=page]:underline aria-[current=page]:underline-offset-4 motion-reduce:transition-none';

/** Shared page heading band for guides and press resources. */
export const pageMasthead = 'border-b border-line bg-bay';

/** Compact in-page navigation with a full-size keyboard and touch target. */
export const jumpLink = 'inline-flex min-h-11 items-center rounded-control border border-line-strong bg-surface px-3 py-2 text-sm font-semibold text-text hover-always:border-accent hover-always:text-accent';
