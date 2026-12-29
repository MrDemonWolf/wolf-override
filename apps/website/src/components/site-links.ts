import { designSystemPath } from '@/lib/press-kit';
import { repoUrl } from '@/lib/seo';

/** Shared destinations for the header, footer and playtest pages. */
export const playPath = '/play/';
export const playDownloadPath = `${playPath}#downloads`;
export const mobileStoresPath = `${playPath}#mobile-stores`;
const followPath = `${designSystemPath}#contact`;
const previewPath = '/#screenshots';
const changelogPath = '/changelog/';

/** Add the official listing URL when each store page is public. */
export const mobileStores: { name: string; platform: string; url?: string }[] = [
  { name: 'App Store', platform: 'iPhone and iPad' },
  { name: 'Google Play', platform: 'Android' },
];

/** Routes shared by the header and compact phone navigation. */
export const mainNavLinks = [
  [previewPath, 'Repair preview'],
  [playPath, 'Player guide'],
  [changelogPath, 'Changelog'],
  [designSystemPath, 'Press kit'],
] as const;

/** Credit, licensing and source links shared by the landing and press pages. */
export const footerGroups = [
  { title: 'Play', label: 'Play links', links: [[playDownloadPath, 'Download the playtest'], [playPath, 'Player guide'], [mobileStoresPath, 'Mobile stores']] },
  { title: 'Development', label: 'Development updates', links: [[previewPath, 'Repair preview'], [changelogPath, 'Changelog'], [followPath, 'Follow development'], [repoUrl, 'Source on GitHub']] },
  { title: 'Press & credits', label: 'Press and credits', links: [[designSystemPath, 'Press kit'], ['/creators/', 'Creator permissions'], ['/credits/', 'Credits'], ['/legal/', 'Licensing']] },
] as const;
