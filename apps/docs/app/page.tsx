import Link from 'next/link';
import SiteHeader from './site-header';
import SiteFooter from './site-footer';
import { card, chipLink, inlineLink, landingRoot, landingWidth, sectionCopy } from './landing-classes';
import { categoryCover, pageMetadata, siteDescription } from '@/lib/seo';
import { homeStructuredData, JsonLd } from '@/lib/structured-data';

const homeTitle = 'WOLF//OVERRIDE | Cinematic sci-fi game coming soon';

export const metadata = {
  ...pageMetadata(homeTitle, siteDescription, '/'),
  title: { absolute: homeTitle },
};

/** Introduce the game, show the playable opening, and route developers to the public guide. */
export default function Home() {
  return (
    <div className={landingRoot}>
      <JsonLd data={homeStructuredData()} />
      <SiteHeader linkBase="/" />
      <main id="main-content">
        <section aria-labelledby="game-title" className="relative isolate bg-[#06090f]">
          <picture className="absolute inset-0 -z-20 block max-md:top-20">
            <source media="(max-width: 767px)" srcSet="/art/corridor-hero-mobile.webp" width="760" height="603" />
            <img src="/art/corridor-hero.webp" width="1672" height="941" fetchPriority="high"
              className="h-full w-full object-cover object-[24%_center] max-md:h-auto max-md:object-top"
              alt="The engineer and WOLF stand close together and look at each other in the blue-lit corridor." />
          </picture>
          <div aria-hidden className="absolute inset-0 -z-10 bg-gradient-to-l from-[#06090f] via-[#06090f]/52 to-transparent max-md:bg-gradient-to-t max-md:via-[#06090f] max-md:to-transparent" />
          <div className={`${landingWidth} grid min-h-[min(780px,94svh)] items-center pt-32 pb-12 md:grid-cols-2 max-md:pt-[min(79vw,26rem)]`}>
            <div className="md:col-start-2 md:pl-8">
              <p className="mb-4 text-sm font-semibold tracking-[.16em] text-accent uppercase">Coming soon</p>
              <h1 id="game-title">
                <span className="sr-only">WOLF//OVERRIDE</span>
                <img src="/art/wolf-override-wordmark.webp" width="830" height="274" alt=""
                  className="h-auto w-[min(100%,31rem)] max-md:w-[min(100%,22rem)]" />
              </h1>
              <p className="mt-6 max-w-[44ch] text-lg leading-relaxed text-muted">You helped build WOLF for rescue. When a repair uncovers an order he was never meant to follow, he comes looking for you.</p>
              <div className="mt-7 flex flex-wrap gap-3">
                <a href="#playtest" className="inline-flex min-h-11 items-center rounded-control bg-accent px-5 py-3 font-bold text-[#071625] hover:bg-white">See the playable opening</a>
                <Link href="/docs/changelog/" className={chipLink}>Follow development</Link>
              </div>
            </div>
          </div>
        </section>

        <section id="playtest" aria-labelledby="playtest-title" className={`${landingWidth} grid items-center gap-9 py-16 lg:grid-cols-[.8fr_1.2fr] lg:py-24`}>
          <div>
            <h2 id="playtest-title" className="mb-5 font-heading text-3xl font-bold md:text-4xl">Inside the facility</h2>
            <p className={sectionCopy}>Play the engineer in a cinematic sci-fi game set inside an industrial research facility. WOLF is an independent companion who decides when to approach and when to keep his distance.</p>
            <p className={sectionCopy}>The development build lets you play the opening in the charging bay and workshop.</p>
            <Link href="/docs/get-game/" className={inlineLink}>Find a test build</Link>
          </div>
          <figure className={`${card} overflow-hidden`}>
            <img src="/press/workshop-opening.webp" alt="Gameplay preview of the engineer and WOLF in the workshop." width="932" height="430" loading="lazy" className="h-auto w-full" />
            <figcaption className="px-4 py-3 text-sm text-muted">Workshop · Development build</figcaption>
          </figure>
        </section>

        <section aria-labelledby="project-title" className="border-y border-line bg-surface/40">
          <div className={`${landingWidth} grid gap-8 py-12 md:grid-cols-2`}>
            <div>
              <h2 id="project-title" className="mb-3 font-heading text-2xl font-bold">Open-source project</h2>
              <p className="text-muted">Read the documentation, explore the Godot source, or follow the changelog.</p>
              <Link href="/docs/" className={inlineLink}>Browse the documentation</Link>
            </div>
            <div className="flex items-start gap-5">
              <img src={categoryCover} alt="WOLF//OVERRIDE category cover" width="1086" height="1448"
                loading="lazy" className="h-auto w-24 rounded-control border border-line sm:w-32" />
              <div>
                <h2 className="mb-3 font-heading text-2xl font-bold">Press and creators</h2>
                <p className="text-muted">Download the category cover, logo, mascot, and screenshots.</p>
                <Link href="/design-system/#category-cover" className={inlineLink}>Open the press kit</Link>
              </div>
            </div>
          </div>
        </section>
      </main>
      <SiteFooter linkBase="/" />
    </div>
  );
}
