import BrandLockup from './brand-lockup';
import { homeWidth, landingWidth } from './landing-classes';
import SiteCopyright from './site-copyright';
import { footerGroups } from './site-links';
import { creatorCredit, designSystemPath, studioName } from '@/lib/press-kit';

const footerLink = 'inline-flex max-w-full min-h-11 items-center text-muted hover-always:text-accent';

/**
 * The homepage footer keeps credits, the press kit and both policies in reach. Reference pages show
 * the full creator credit, development resources and legal navigation.
 */
export default function SiteFooter({ compact = false }: { compact?: boolean }) {
  if (compact) {
    return (
      <footer className={`${homeWidth} flex flex-wrap items-center justify-between gap-x-6 border-t border-line pb-4 pt-2 text-body text-muted`}>
        <SiteCopyright compact className="py-2" />
        <nav aria-label="Site links" className="flex flex-wrap gap-x-[clamp(1.15rem,2.7vw,2.5rem)]">
          <a href="/credits/" className={footerLink}>Credits</a>
          <a href={designSystemPath} className={footerLink}>Press kit</a>
          <a href="/terms/" className={footerLink}>Terms</a>
          <a href="/privacy/" className={footerLink}>Privacy</a>
        </nav>
      </footer>
    );
  }

  return (
    <footer className="border-t border-line bg-panel">
      <div className={`${landingWidth} grid grid-cols-[1.7fr_repeat(3,minmax(0,1fr))] gap-x-8 gap-y-10 pt-12 pb-6 phone:grid-cols-[repeat(auto-fit,minmax(min(8rem,100%),1fr))] phone:gap-x-5 phone:gap-y-6 tablet:grid-cols-3 tablet:gap-x-6 tablet:gap-y-8`}>
        <div className="min-w-0 menu:col-span-full">
          <BrandLockup />
          <p className="mt-4 max-w-[34ch] text-[.85rem] leading-[1.75] text-muted">{creatorCredit}<br />Developed by {studioName} with AI assistance.</p>
        </div>
        {footerGroups.map((group) => (
          <nav key={group.title} aria-label={group.label} className="flex min-w-0 flex-col items-start gap-1 phone:last-of-type:col-span-full phone:last-of-type:grid phone:last-of-type:w-full phone:last-of-type:grid-cols-2 phone:last-of-type:gap-x-5 phone:last-of-type:[&_p]:col-span-full">
            {/* A label, not a heading: the nav's aria-label already names the group, and three H2s here
                would add empty topics to the page outline search engines and screen readers read. */}
            <p className="mt-1 mb-2 w-full font-heading text-[.76rem] leading-[1.4] font-bold tracking-[.1em] text-text uppercase">{group.title}</p>
            {group.links.map(([href, label]) => {
              const external = href.startsWith('https://');
              return (
                <a key={href} href={href} className={footerLink}>
                  {label}{external && <>&nbsp;<span aria-hidden="true">↗</span></>}
                </a>
              );
            })}
          </nav>
        ))}
        <div className="col-span-full flex flex-wrap justify-between gap-4 border-t border-t-line pt-5 text-[.78rem] text-muted phone:flex-col">
          <SiteCopyright />
          <span>In development · No public release date</span>
        </div>
      </div>
    </footer>
  );
}
