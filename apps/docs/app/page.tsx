import Link from 'next/link';
import SiteHeader from './site-header';
import SiteFooter from './site-footer';
import FollowLinks from './follow-links';
import { landingRoot, landingWidth, primaryButton, textLink } from './landing-classes';
import { creatorThumbnail, creatorThumbnailAlt, pageMetadata, siteDescription } from '@/lib/seo';
import { buildStatus, gameName, pressLinks, releaseStatus } from '@/lib/press-kit';
import { homeStructuredData, JsonLd } from '@/lib/structured-data';

const homeTitle = `${gameName.name} · Coming soon`;

/**
 * The landing page's main follow action: the studio's Discord server, which the press kit also
 * names as the fastest way to reach the studio (`pressContact`). It comes from the confirmed
 * profiles in lib/press-kit.ts; the other channels follow it as chips.
 */
const mainChannel = pressLinks.find((link) => link.label === 'Discord')!;

export const metadata = {
  ...pageMetadata(homeTitle, siteDescription, '/'),
  title: { absolute: homeTitle },
};

/**
 * The coming-soon landing page: the creator thumbnail, the release status and ways to follow the
 * game through the studio's official channels, with the development history as a quieter link.
 * Status only, no story hook: Nathanial Henniges approves story wording, and none is approved for
 * the new opening yet.
 */
export default function Home() {
  return (
    <div className={landingRoot}>
      <JsonLd data={homeStructuredData()} />
      <SiteHeader />
      <main id="main-content" className={`${landingWidth} pt-28 pb-12 md:pt-32`}>
        <img src={creatorThumbnail} width="1280" height="720" fetchPriority="high"
          className="mx-auto block h-auto max-h-[52vh] w-full object-contain"
          alt={creatorThumbnailAlt} />
        <div className="mx-auto flex max-w-2xl flex-col items-center py-8 text-center">
          <h1 className="font-heading text-5xl font-bold tracking-tight text-text md:text-6xl"><span className="sr-only">{gameName.name} · </span>Coming soon</h1>
          <p className="mx-auto my-5 max-w-lg text-lg text-muted">{releaseStatus} {buildStatus}</p>
          <a className={primaryButton} href={mainChannel.url}>Join the {mainChannel.label} server&nbsp;<span aria-hidden="true">↗</span></a>
          <p className="mt-6 mb-3 text-caption text-muted">Or follow the studio on</p>
          <FollowLinks skip={mainChannel.label} className="justify-center" />
          <Link className={`${textLink} mt-6 inline-flex min-h-11 items-center`} href="/docs/changelog/">Read the development history</Link>
        </div>
      </main>
      <SiteFooter />
    </div>
  );
}
