import BrandLockup from './brand-lockup';
import LandingNavigation from './landing-navigation';
import { landingWidth } from './landing-classes';

/** Keep the navigation in normal flow so the hero and press heading never sit behind the bar. */
export default function SiteHeader({ linkBase = '' }: { linkBase?: string }) {
  return (
    <header className="@container/bar sticky top-0 z-30 border-b border-white/10 bg-ink/95 pt-[env(safe-area-inset-top)] backdrop-blur-md">
      <div className={`${landingWidth} flex min-h-19 items-center justify-between gap-5 py-3 phone:min-h-16 phone:py-2 landscape-phone:min-h-14 landscape-phone:py-1`}>
        <BrandLockup />
        <LandingNavigation linkBase={linkBase} />
      </div>
    </header>
  );
}
