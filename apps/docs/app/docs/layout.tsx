import type { ReactNode } from 'react';
import SiteHeader from '@/app/site-header';
import SiteFooter from '@/app/site-footer';
import { landingRoot } from '@/app/landing-classes';

/** Keep existing player URLs on the same shell as the home and press pages. */
export default function Layout({ children }: { children: ReactNode }) {
  return (
    <div className={landingRoot}>
      <SiteHeader linkBase="/" />
      {children}
      <SiteFooter linkBase="/" />
    </div>
  );
}
