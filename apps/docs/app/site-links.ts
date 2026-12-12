import { designSystemPath, pressLinks } from '@/lib/press-kit';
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

/** Routes shared by the header and compact phone navigation. */
export const mainNavLinks = [
  ['#screenshots', 'Screenshots'],
  ['/docs/', 'Guide'],
  ['/docs/changelog/', 'Changelog'],
  [designSystemPath, 'Press kit'],
] as const;

/** The studio's confirmed invite, shared with the press guide. */
export const discordUrl = pressLinks.find((profile) => profile.label === 'Discord')!.url;

/** Credit, licensing and source links shared by the landing and press pages. */
export const footerGroups = [
  { title: 'Project', label: 'Project information', links: mainNavLinks },
  { title: 'Source', label: 'Project source', links: [[repoUrl, 'Source on GitHub'], ['/docs/development/testing/', 'Development checks']] },
  { title: 'Attribution', label: 'Attribution and rights', links: [['/docs/credits/', 'Credits'], ['/docs/creators/', 'Streaming permission'], ['/docs/legal/', 'Licensing'], ['/docs/terms/', 'Terms of Service'], ['/docs/privacy/', 'Privacy Policy']] },
] as const;
