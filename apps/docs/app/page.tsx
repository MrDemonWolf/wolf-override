import Link from 'next/link';
import SiteHeader from './site-header';
import SiteFooter from './site-footer';
import GameGallery from './game-gallery';
import FollowLinks from './follow-links';
import { chipLink, inlineLink, landingRoot, landingWidth, primaryButton } from './landing-classes';
import { artworkAlt, gameArtwork, gameHook, pageMetadata, siteDescription } from '@/lib/seo';
import { categoryCoverPreview, designSystemPath, gameName, logoPath, releaseStatus } from '@/lib/press-kit';
import { homeStructuredData, JsonLd } from '@/lib/structured-data';

const homeTitle = `${gameName.name} · A sci-fi adventure`;

export const metadata = {
  ...pageMetadata(homeTitle, siteDescription, '/'),
  title: { absolute: homeTitle },
};

/** Share the original game painting with the title scene. Live text and actions reflow below the cast on phones. */
function Hero() {
  return (
    <section aria-labelledby="game-title" className="relative isolate overflow-hidden bg-corridor">
      <div className="absolute inset-0 -z-10 mx-auto max-w-[2000px] max-md:relative max-md:aspect-[1.1] max-md:max-h-[32rem]">
        <img src={gameArtwork} width={1672} height={941} alt={artworkAlt} fetchPriority="high"
          className="h-full w-full object-cover object-[12%_center] max-md:object-[1%_center] md:max-lg:object-[25%_center] landscape-phone:object-left" />
        <div aria-hidden="true" className="absolute inset-0 bg-linear-to-l from-ink/75 via-ink/10 via-50% to-transparent to-60% max-md:bg-none" />
        <div aria-hidden="true" className="absolute inset-0 bg-linear-to-t from-ink to-transparent to-14% max-md:from-corridor max-md:to-30%" />
      </div>
      <div className={`${landingWidth} grid items-center md:min-h-[clamp(29rem,49vw,54rem)] md:grid-cols-2 landscape-phone:min-h-[calc(100svh-3.5rem)]`}>
        <div className="relative mx-auto flex w-full max-w-lg flex-col items-center pb-14 text-center md:col-start-2 md:py-9 lg:py-16 landscape-phone:py-4 max-md:-mt-6 max-md:max-w-[27rem]">
          <p className="mb-5 flex max-w-full items-center gap-3 font-heading text-xs font-bold tracking-[.15em] text-signal uppercase landscape-phone:mb-2">
            <span aria-hidden="true" className="h-px w-8 bg-signal/60 phone-xs:hidden" />In development<span aria-hidden="true" className="h-px w-8 bg-signal/60 phone-xs:hidden" />
          </p>
          <h1 id="game-title" className="w-full max-md:w-[90%] landscape-phone:max-w-[min(60dvh,22rem)]">
            <img src={logoPath('wordmark', 'for-dark-bg')} alt={gameName.name} width={1624} height={532} className="h-auto w-full" />
          </h1>
          <p className="mt-6 max-w-[36ch] text-xl leading-relaxed text-balance text-text lg:text-2xl phone:mt-4 phone:text-lg landscape-phone:mt-3 landscape-phone:text-base landscape-phone:leading-snug">{gameHook}</p>
          <div className="mt-8 flex flex-wrap justify-center gap-3 max-sm:mt-6 max-sm:w-full max-sm:max-w-xs max-sm:flex-col landscape-phone:mt-4 landscape-phone:gap-2">
            <Link href="/docs/get-game/" className={`${primaryButton} landscape-phone:px-3 landscape-phone:text-sm`}>
              <svg aria-hidden="true" width="22" height="22" viewBox="0 0 24 24" stroke="currentColor" strokeWidth="1.9" fill="none" strokeLinejoin="round" strokeLinecap="round">
                <path d="M8 5h8c3 0 4 2 5 7l1 5c.3 2-2 3.5-3.5 2L15 15H9l-3.5 4C4 20.5 1.7 19 2 17l1-5c1-5 2-7 5-7Z" />
                <path d="M6 10.5h4M8 8.5v4m7-1h.1m2-2h.1" />
              </svg>
              Get a test build
            </Link>
            <a href="#screenshots" className={`${chipLink} min-h-12 bg-ink/35 landscape-phone:px-3`}>View screenshots <span aria-hidden="true">↓</span></a>
          </div>
          <p className="mt-4 text-sm text-muted landscape-phone:mt-2">Free to play · {releaseStatus}</p>
        </div>
      </div>
    </section>
  );
}

/** Keep the paths for players, people following development and creators distinct. */
export default function Home() {
  return (
    <div data-landing="" className={landingRoot}>
      <JsonLd data={homeStructuredData()} />
      <SiteHeader />
      <main id="main-content" tabIndex={-1}>
        <Hero />
        <section id="screenshots" tabIndex={-1} aria-labelledby="screens-title"
          className={`${landingWidth} grid items-center gap-10 py-16 focus-visible:outline-none lg:grid-cols-[.75fr_1.4fr] lg:gap-16 lg:py-24 phone:gap-6 phone:py-10`}>
          <div>
            <p className="hud-label mb-3">In-game screenshots</p>
            <h2 id="screens-title" className="w-fit rounded-sm font-heading text-headline font-bold tracking-tight text-balance">The opening</h2>
            <p className="mt-5 max-w-[51ch] text-lead text-muted">
              The repair starts in the charging bay. Once you’re in the workshop, walk the engineer to the radio and listen for a reply. What WOLF does next is up to him.
            </p>
            <Link href="/docs/get-game/#controls" className={`${inlineLink} mt-3`}>See the controls <span aria-hidden="true">→</span></Link>
          </div>
          <GameGallery />
        </section>
        <section aria-label="Community and creator resources" className="border-t border-line/70 bg-surface/40">
          <div className={`${landingWidth} grid gap-12 py-16 md:grid-cols-2 md:gap-16 phone:gap-9 phone:py-10`}>
            <div>
              <h2 className="font-heading text-title font-bold">Follow development</h2>
              <p className="mt-4 max-w-[44ch] leading-relaxed text-muted">See what changed in the latest test build or follow the studio on your favourite channel.</p>
              <Link href="/docs/changelog/" className={`${inlineLink} mt-2`}>Read the changelog <span aria-hidden="true">→</span></Link>
              <FollowLinks className="mt-4" />
            </div>
            <div className="flex flex-wrap items-start gap-6 phone:gap-4">
              <img {...categoryCoverPreview} alt="" loading="lazy" decoding="async" className="h-auto w-[30%] max-w-40 flex-none rounded-control ring-1 ring-white/15" />
              <div className="min-w-0 flex-[1_1_11rem]">
                <h2 className="font-heading text-title font-bold">Press &amp; creators</h2>
                <p className="mt-4 leading-relaxed text-muted">Download the cover, logos, gameplay screenshots and a thumbnail for your video.</p>
                <Link href={designSystemPath} className={`${inlineLink} mt-2`}>Open the press kit <span aria-hidden="true">→</span></Link>
                <div><Link href="/docs/creators/" className={inlineLink}>Streaming permissions</Link></div>
              </div>
            </div>
          </div>
        </section>
      </main>
      <SiteFooter />
    </div>
  );
}
