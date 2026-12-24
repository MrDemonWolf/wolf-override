import BrandLockup from './brand-lockup';
import { landingWidth } from './landing-classes';
import SiteCopyright from './site-copyright';
import { footerGroups } from './site-links';
import { creatorCredit, studioName } from '@/lib/press-kit';

const footerLink = 'inline-flex max-w-full min-h-11 items-center text-muted hover-always:text-accent';

/** Shared navigation and policy links for the home page and reference pages. */
export default function SiteFooter() {
  return (
    <footer className="border-t border-line bg-panel">
      <div className={`${landingWidth} grid grid-cols-[1.4fr_repeat(3,minmax(0,1fr))] gap-x-8 gap-y-8 pt-12 pb-5 phone:grid-cols-2 phone:gap-x-4 phone:gap-y-5 phone:pt-7 tablet:grid-cols-3 tablet:gap-x-6`}>
        <div className="min-w-0 menu:col-span-full">
          <BrandLockup />
          <p className="mt-3 max-w-[38ch] text-sm leading-[1.65] text-muted">{creatorCredit}<br />Developed by {studioName} with AI assistance.</p>
        </div>
        {footerGroups.map((group) => (
          <nav key={group.title} aria-label={group.label} className="flex min-w-0 flex-col items-start phone:last-of-type:col-span-full phone:last-of-type:grid phone:last-of-type:grid-cols-2 phone:last-of-type:gap-x-4 phone:last-of-type:[&_p]:col-span-full">
            <p className="mb-2 font-heading text-sm font-semibold text-text">{group.title}</p>
            {group.links.map(([href, label]) => <a key={href} href={href} className={footerLink}>{label}</a>)}
          </nav>
        ))}
        <div className="col-span-full flex flex-wrap items-center justify-between gap-x-6 gap-y-1 border-t border-line pt-3 text-sm text-muted">
          <SiteCopyright />
          <nav aria-label="Site policies" className="flex flex-wrap gap-x-5">
            <a href="/privacy/" className={footerLink}>Privacy Policy</a>
            <a href="/terms/" className={footerLink}>Terms of Service</a>
          </nav>
        </div>
      </div>
    </footer>
  );
}
