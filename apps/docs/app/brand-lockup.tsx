import Link from 'next/link';
import { gameName } from '@/lib/brand';
import { logoPath } from '@/lib/press-kit';

// The mechanical wolf and one-line title share a 1620 × 320 viewBox. Let the width shrink in the guide.
const logoClass = 'h-auto w-52 max-w-full phone:w-44 phone-xs:w-40';
const logoSize = { width: 203, height: 40 } as const;

/**
 * The WOLF//OVERRIDE logo linking home, used by the landing header and footer and the guide's
 * navigation bar. The link carries the accessible name, so the logo image itself is decorative.
 * - `className` adds to the link.
 * - `themed` follows the guide's light/dark switch: the navy-type logo on the light theme and the
 *   white-type one on dark. The landing page is dark only, so it leaves this off and always shows
 *   the logo for dark backgrounds.
 * - `prefetch` is passed to the Next link; the guide turns it off so a docs page does not pull the
 *   landing's key-art preload until the link is used.
 */
export default function BrandLockup({
  className = '',
  themed = false,
  prefetch,
}: {
  className?: string;
  themed?: boolean;
  prefetch?: boolean;
}) {
  return (
    <Link href="/" aria-label={`${gameName.name} home`} prefetch={prefetch} className={`inline-flex min-h-11 min-w-0 items-center ${className}`}>
      {themed && <img src={logoPath('horizontal', 'for-light-bg')} alt="" {...logoSize} className={`${logoClass} dark:hidden`} />}
      <img
        src={logoPath('horizontal', 'for-dark-bg')}
        alt=""
        {...logoSize}
        className={`${logoClass} ${themed ? 'hidden dark:block' : ''}`}
      />
    </Link>
  );
}
