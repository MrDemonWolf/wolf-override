import { gameName } from '@/lib/brand';
import { logoPath } from '@/lib/press-kit';

/** Give the shared home link a text alternative and keep the decorative logo out of its name. */
export default function BrandLockup() {
  return (
    <a href="/" aria-label={`${gameName.name} home`} className="inline-flex min-h-11 min-w-0 items-center">
      <img src={logoPath('horizontal', 'for-dark-bg')} alt="" width={203} height={40}
        className="h-auto w-52 max-w-full phone:w-44 phone-xs:w-40" />
    </a>
  );
}
