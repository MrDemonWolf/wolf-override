import type { Metadata } from 'next';
import Link from 'next/link';
import { chipLink, landingWidth, primaryButton } from '@/app/landing-classes';
import { siteUrl } from '@/lib/seo';

export const metadata: Metadata = {
  title: 'The game website',
  alternates: { canonical: `${siteUrl}/` },
  robots: { index: false, follow: true },
};

/** Give existing links to the old guide index a route to the game or test build. */
export default function MovedGuide() {
  return (
    <main id="main-content" tabIndex={-1} className={`${landingWidth} flex min-h-[55vh] flex-col items-start justify-center gap-5 py-12`}>
      <h1 className="text-headline font-bold tracking-tight">WOLF//OVERRIDE</h1>
      <p className="max-w-[42ch] text-lead text-muted">Find screenshots and development updates on the game website, or try the playable opening.</p>
      <div className="flex flex-wrap gap-3">
        <Link href="/" className={primaryButton}>Visit the game website</Link>
        <Link href="/docs/get-game/" className={chipLink}>Play the opening</Link>
      </div>
    </main>
  );
}
