import Link from 'next/link';
import SiteHeader from './site-header';
import SiteFooter from './site-footer';
import { landingRoot, landingWidth, chipLink } from './landing-classes';
import { creatorThumbnail, pageMetadata, siteDescription } from '@/lib/seo';
import { homeStructuredData, JsonLd } from '@/lib/structured-data';

const homeTitle = 'WOLF//OVERRIDE · Coming soon';

export const metadata = {
  ...pageMetadata(homeTitle, siteDescription, '/'),
  title: { absolute: homeTitle },
};

/** Public project status and entry points during story development. */
export default function Home() {
  return (
    <div className={landingRoot}>
      <JsonLd data={homeStructuredData()} />
      <SiteHeader />
      <main id="main-content" className={`${landingWidth} pt-28 pb-12 md:pt-32`}>
        <img src={creatorThumbnail} width="1280" height="720" fetchPriority="high"
          className="mx-auto block h-auto max-h-[52vh] w-full object-contain"
          alt="The engineer and WOLF stand together in a dark industrial corridor beside the WOLF//OVERRIDE logo." />
        <div className="mx-auto max-w-2xl py-8 text-center">
          <h1 className="font-heading text-5xl font-bold tracking-tight text-text md:text-6xl"><span className="sr-only">WOLF//OVERRIDE · </span>Coming soon</h1>
          <p className="mx-auto my-5 max-w-lg text-lg text-muted">You helped build WOLF for rescue. When a repair uncovers an order he was never meant to follow, he comes looking for you.</p>
          <Link className={chipLink} href="/docs/changelog/">Follow development</Link>
        </div>
      </main>
      <SiteFooter />
    </div>
  );
}
