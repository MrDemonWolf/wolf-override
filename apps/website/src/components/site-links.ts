import { designSystemPath } from '@/lib/press-kit';
import { repoUrl } from '@/lib/seo';

/*
 * The links of the site header (desktop bar and phone menu) and footer, shared by the landing page
 * and the design-system page. A plain module, not a component file, so both the server-rendered
 * header and footer and the client phone menu can import it.
 *
 * Links to landing sections are written "#screenshots"; `withBase` prefixes them with the page's
 * `linkBase` ("" on the landing page itself, "/" elsewhere) so they reach the landing from any page.
 */

/** Landing fragments use native anchors so the browser can focus the destination. */
export const isLandingFragment = (href: string) => href.startsWith('#');

/** Add the landing route when a link to one of its sections appears on another page. */
export const withBase = (href: string, linkBase: string) => (isLandingFragment(href) ? `${linkBase}${href}` : href);

const playPath = '/play/';
export const playDownloadPath = `${playPath}#downloads`;
export const mobileStoresPath = `${playPath}#mobile-stores`;

/** Add the official listing URL when each store page is public. */
export const mobileStores: { name: string; platform: string; url?: string }[] = [
  { name: 'App Store', platform: 'iPhone and iPad' },
  { name: 'Google Play', platform: 'Android' },
];

/** Routes shared by the header and compact phone navigation. */
export const mainNavLinks = [
  ['#screenshots', 'Screenshots'],
  [playPath, 'Play & downloads'],
  [designSystemPath, 'Press kit'],
  ['/changelog/', 'Changelog'],
] as const;

/** Credit, licensing and source links shared by the landing and press pages. */
export const footerGroups = [
  { title: 'The game', label: 'Game links', links: [[playDownloadPath, 'Download the playtest'], [mobileStoresPath, 'Mobile stores'], mainNavLinks[0], mainNavLinks[2]] },
  { title: 'Development', label: 'Development updates', links: [['#follow', 'Follow development'], ['/changelog/', 'Changelog'], [repoUrl, 'Source on GitHub']] },
  { title: 'Legal & credits', label: 'Legal and credits', links: [['/credits/', 'Credits'], ['/creators/', 'Creator permissions'], ['/legal/', 'Licensing'], ['/privacy/', 'Privacy Policy'], ['/terms/', 'Terms of Service']] },
] as const;
