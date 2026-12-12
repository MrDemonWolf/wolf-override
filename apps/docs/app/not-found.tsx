import type { Metadata } from 'next';
import Link from 'next/link';
import BrandLockup from './brand-lockup';
import { chipLink, landingRoot, landingWidth, primaryButton } from './landing-classes';

// Next adds its own noindex robots meta to the 404 page, so this page must not emit a second one from the root layout.
export const metadata: Metadata = {
  title: 'Page not found',
  robots: null,
};

/** Let a broken game or press link recover without prefetching the homepage artwork. */
export default function NotFound() {
  return (
    <div data-landing="" className={landingRoot}>
      <header className={`${landingWidth} border-b border-line py-4`}>
        <BrandLockup prefetch={false} />
      </header>
      <main className={`${landingWidth} flex min-h-[65svh] flex-col items-start justify-center gap-5 py-12`}>
        <p className="hud-label">Error 404</p>
        <h1 id="main-content" tabIndex={-1} className="font-heading text-headline font-bold tracking-tight">Page not found</h1>
        <p className="max-w-[42ch] text-lead text-muted">This link may be out of date. Find a test build, check the controls or head back to the game site.</p>
        <nav aria-label="Page not found" className="mt-3 flex max-w-full flex-wrap gap-3">
          <Link href="/" className={primaryButton} prefetch={false}>Return home</Link>
          <Link href="/docs/" className={chipLink}>Open the game guide</Link>
        </nav>
      </main>
    </div>
  );
}
