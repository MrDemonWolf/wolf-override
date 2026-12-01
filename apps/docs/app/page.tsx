import Link from 'next/link';
import SiteHeader from './site-header';
import SiteFooter from './site-footer';
import { landingRoot, landingWidth, chipLink } from './landing-classes';
import { pageMetadata, siteDescription } from '@/lib/seo';
import { homeStructuredData, JsonLd } from '@/lib/structured-data';

import { openingDescription, openingStill, studioName } from '@/lib/press-kit';

export const metadata = {
  ...pageMetadata('WOLF//OVERRIDE', siteDescription, '/'),
  title: { absolute: 'WOLF//OVERRIDE' },
};

/** Public project status and entry points during story development. */
export default function Home() {
  return (
    <div className={landingRoot}>
      <JsonLd data={homeStructuredData()} />
      <SiteHeader />
      <main id="main-content" className={`${landingWidth} grid min-h-[70vh] items-center gap-12 pt-40 pb-20 lg:grid-cols-2`}>
        <div>
          <h1 className="font-heading text-4xl sm:text-5xl font-bold tracking-tight text-text">WOLF//OVERRIDE</h1>
          <p className="my-6 max-w-prose text-lg text-muted">{openingDescription}</p>
          <p className="mb-6 text-muted">Created by Nathanial Henniges. Developed by {studioName}</p>
          <nav aria-label="Game resources" className="flex flex-wrap gap-3">
            <Link className={chipLink} href="/docs/get-game/">Play the opening</Link>
            <Link className={chipLink} href="/docs/creators/">Streaming permissions</Link>
            <Link className={chipLink} href="/design-system/">Press kit</Link>
          </nav>
        </div>
        <img className="h-auto w-full rounded-card border border-line-strong" width="932" height="430" src={openingStill} alt="WOLF follows the engineer into a blue-lit workshop." />
      </main>
      <SiteFooter />
    </div>
  );
}
