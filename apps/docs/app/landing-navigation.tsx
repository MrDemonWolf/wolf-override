'use client';

import Link from 'next/link';
import { useEffect, useRef, useState, type MouseEvent } from 'react';
import { chipLink, navLink } from './landing-classes';
import { discordUrl, mainNavLinks, withBase } from './site-links';

/** One set of links for wide and compact navigation. Escape restores focus to the menu button. */
export default function LandingNavigation({ linkBase = '' }: { linkBase?: string }) {
  const [open, setOpen] = useState(false);
  const region = useRef<HTMLDivElement>(null);
  const trigger = useRef<HTMLButtonElement>(null);

  useEffect(() => {
    if (!open) return;
    const dismiss = () => setOpen(false);
    const outside = (event: PointerEvent) => {
      if (event.target instanceof Node && !region.current?.contains(event.target)) dismiss();
    };
    // Use the rendered button rather than duplicating the CSS breakpoint in JavaScript.
    const resize = () => { if (!trigger.current?.getClientRects().length) dismiss(); };
    const escape = (event: KeyboardEvent) => {
      if (event.key !== 'Escape') return;
      dismiss();
      trigger.current?.focus({ preventScroll: true });
    };
    document.addEventListener('pointerdown', outside);
    document.addEventListener('keydown', escape);
    window.addEventListener('resize', resize);
    return () => {
      document.removeEventListener('pointerdown', outside);
      document.removeEventListener('keydown', escape);
      window.removeEventListener('resize', resize);
    };
  }, [open]);

  /** Close the sheet on navigation and move keyboard focus with an in-page jump. */
  const navigate = (event: MouseEvent<HTMLAnchorElement>) => {
    const href = event.currentTarget.getAttribute('href');
    if (event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
    setOpen(false);
    if (href?.startsWith('#')) {
      const title = document.getElementById(href.slice(1))?.querySelector<HTMLElement>('h2');
      requestAnimationFrame(() => title?.focus({ preventScroll: true }));
    }
  };

  return (
    <div
      ref={region}
      className="ml-auto min-w-0 shrink-0 font-heading"
      onBlurCapture={(event) => {
        if (event.relatedTarget instanceof Node && !event.currentTarget.contains(event.relatedTarget)) setOpen(false);
      }}
    >
      <button
        ref={trigger} type="button" aria-expanded={open} aria-controls="site-menu"
        aria-label={open ? 'Close navigation menu' : 'Open navigation menu'}
        className="hidden min-h-11 min-w-11 cursor-pointer items-center justify-center gap-2 rounded-control text-sm font-semibold nav-menu:inline-flex"
        onClick={() => setOpen((value) => !value)}
      >
        <span className="phone-xs:sr-only @max-[20rem]/bar:sr-only">{open ? 'Close' : 'Menu'}</span>
        <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" aria-hidden="true">
          <path d={open ? 'M5 5L19 19M19 5L5 19' : 'M2 5H22M2 12H22M2 19H22'} />
        </svg>
      </button>
      <nav id="site-menu" aria-label="Main navigation" data-open={open}
        className="flex items-center gap-2 nav-menu:absolute nav-menu:inset-x-0 nav-menu:top-full nav-menu:max-h-[calc(100dvh-100%)] nav-menu:flex-col nav-menu:items-stretch nav-menu:gap-0 nav-menu:overflow-y-auto nav-menu:overscroll-contain nav-menu:border-y nav-menu:border-line nav-menu:bg-ink nav-menu:px-5 nav-menu:py-3 nav-menu:pb-[max(1.25rem,env(safe-area-inset-bottom))] nav-menu:shadow-panel nav-menu:data-[open=false]:hidden">
        {mainNavLinks.map(([anchor, label]) => {
          const href = withBase(anchor, linkBase);
          const current = linkBase && href === '/design-system/';
          const style = `${navLink} nav-menu:min-h-13 nav-menu:border-b nav-menu:border-line/50 nav-menu:px-1 nav-menu:text-base`;
          return href.startsWith('#') ? (
            <a key={href} href={href} className={style} onClick={navigate}>{label}</a>
          ) : (
            <Link key={href} href={href} className={style} aria-current={current ? 'page' : undefined} onClick={navigate}>{label}</Link>
          );
        })}
        <a href={discordUrl} className={`${chipLink} ml-5 nav-menu:mt-4 nav-menu:ml-0`} onClick={navigate}>
          Join Discord <span aria-hidden="true">↗</span>
        </a>
      </nav>
    </div>
  );
}
