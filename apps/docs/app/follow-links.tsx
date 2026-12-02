import { chipLink } from './landing-classes';
import { pressLinks } from '@/lib/press-kit';

/**
 * The studio's official channels as outlined pill links ("Follow the game"): the landing page's
 * follow row and the design-system page's press contact section. The list is `pressLinks` in
 * lib/press-kit.ts, the profiles Nathanial Henniges confirmed, so both pages always offer the same
 * channels. `skip` leaves out a channel the page already shows as its main button (by label).
 * A server component with no client JavaScript; each link leaves the site, so it carries an arrow.
 */
export default function FollowLinks({ skip = '', className = '' }: { skip?: string; className?: string }) {
  return (
    <ul className={`flex flex-wrap gap-2 ${className}`}>
      {pressLinks.filter((link) => link.label !== skip).map((link) => (
        <li key={link.url}>
          <a href={link.url} className={chipLink}>
            {link.label}&nbsp;<span aria-hidden="true">↗</span>
          </a>
        </li>
      ))}
    </ul>
  );
}
