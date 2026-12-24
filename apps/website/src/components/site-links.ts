import { designSystemPath } from '@/lib/press-kit';
import { repoUrl } from '@/lib/seo';

/** Shared destinations for the header, footer and playtest pages. */
const playPath = '/play/';
export const playDownloadPath = `${playPath}#downloads`;
export const mobileStoresPath = `${playPath}#mobile-stores`;
export const followPath = `${designSystemPath}#contact`;

/** Add the official listing URL when each store page is public. */
export const mobileStores: { name: string; platform: string; url?: string }[] = [
  { name: 'App Store', platform: 'iPhone and iPad' },
  { name: 'Google Play', platform: 'Android' },
];

/** Routes shared by the header and compact phone navigation. */
export const mainNavLinks = [
  ['/#screenshots', 'Gameplay preview'],
  [playPath, 'Play & downloads'],
  [designSystemPath, 'Press kit'],
  ['/changelog/', 'Changelog'],
] as const;

/** Credit, licensing and source links shared by the landing and press pages. */
export const footerGroups = [
  { title: 'The game', label: 'Game links', links: [[playDownloadPath, 'Download the playtest'], [mobileStoresPath, 'Mobile stores'], mainNavLinks[0], mainNavLinks[2]] },
  { title: 'Development', label: 'Development updates', links: [[followPath, 'Follow development'], ['/changelog/', 'Changelog'], [repoUrl, 'Source on GitHub']] },
  { title: 'Legal & credits', label: 'Legal and credits', links: [['/credits/', 'Credits'], ['/creators/', 'Creator permissions'], ['/legal/', 'Licensing'], ['/privacy/', 'Privacy Policy'], ['/terms/', 'Terms of Service']] },
] as const;
