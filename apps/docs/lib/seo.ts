import type { Metadata } from 'next';
import { gameName, studioName } from './brand';

/** Shared title painting, directory cover and preview cards for the site and press kit. */
export const gameArtwork = '/press/corridor-hero.webp';
export const categoryCover = '/press/wolf-override-category-cover.jpg';
export const socialCover = '/press/wolf-override-social-cover.jpg';
export const creatorThumbnail = '/press/rescue-crew-thumbnail.jpg';
export const artworkAlt = 'The engineer looks down at WOLF, a mechanical wolf gazing back at him in a blue-lit corridor.';
export const creatorThumbnailAlt = `${artworkAlt} The ${gameName.name} logo sits on the right.`;
export const siteUrl = 'https://wolfoverride.mrdemonwolf.dev';
/** The public source repository on GitHub: the game, this website and their history. */
export const repoUrl = 'https://github.com/MrDemonWolf/wolf-override';
/** The publisher MrDemonWolf, Inc.'s official website: the JSON-LD Organization's `url` and the footer link. */
export const publisherUrl = 'https://www.mrdemonwolf.com';
/**
 * The publisher's official profiles, each with the name it is listed under on the design-system
 * page and in the press kit's FACTS.txt. Confirmed by Nathanial Henniges for MrDemonWolf, Inc.'s
 * IGDB company entry (2026-10-18); add a profile here only once he has confirmed it.
 */
export const publisherProfileLinks = [
  { label: 'Twitch', url: 'https://twitch.tv/mrdemonwolf' },
  { label: 'YouTube', url: 'https://youtube.com/@mrdemonwolf' },
  { label: 'GitHub', url: 'https://github.com/MrDemonWolf' },
  { label: 'Discord', url: 'https://discord.com/invite/A9x3qEN' },
  { label: 'X', url: 'https://x.com/mrdemonwolf' },
  { label: 'Bluesky', url: 'https://bsky.app/profile/mrdemonwolf.com' },
  { label: 'LinkedIn', url: 'https://www.linkedin.com/company/mrdemonwolf' },
] as const;
/** The profile URLs alone: the JSON-LD Organization's `sameAs`, so search engines tie them to the same company. */
export const publisherProfiles = publisherProfileLinks.map((profile) => profile.url);
/** The approved store opening line is shared with the home page and its social preview. */
export const gameHook = 'You helped build WOLF to find people. This time, he’s looking for you.';
export const siteDescription = `${gameName.name} is a free sci-fi adventure in development. ${gameHook}`;

/**
 * How a page title reads in the browser tab and search results: the root layout's title template,
 * and the guide pages' social-card titles, which Next does not run through that template.
 */
export const titleTemplate = `%s | ${gameName.name}`;

/**
 * Title, description, canonical and social-card metadata for one page. `path` is the page's
 * site path with its trailing slash (`/docs/about/`). Guide pages also pass `guide`:
 * - `markdownPath`, the path of the page's Markdown copy, becomes
 *   `<link rel="alternate" type="text/markdown">`, the way llmstxt.org asks pages to point AI
 *   tools at their Markdown;
 * - the card becomes `og:type` article (a page of a site, not the site itself) with the game name
 *   in its title (`Controls | WOLF//OVERRIDE`, from `titleTemplate`), since a shared link otherwise shows only "Controls";
 * - `modifiedTime`, the page's last Git commit date (source.config.ts `lastModified`), becomes
 *   `article:modified_time`; it is left out when unknown rather than guessed.
 */
export function pageMetadata(
  title: string,
  description: string,
  path: string,
  guide?: { markdownPath: string; modifiedTime?: Date },
): Metadata {
  const url = `${siteUrl}${path}`;
  // Use the site-owned brand asset so link previews remain independent of the game runtime.
  const image = { url: `${siteUrl}${socialCover}`, width: 1200, height: 630, alt: creatorThumbnailAlt };
  const cardTitle = guide ? titleTemplate.replace('%s', title) : title;
  const card = { siteName: gameName.name, title: cardTitle, description, url, locale: 'en_US', images: [image] };
  return {
    title,
    description,
    alternates: { canonical: url, ...(guide && { types: { 'text/markdown': `${siteUrl}${guide.markdownPath}` } }) },
    openGraph: guide
      ? { ...card, type: 'article', ...(guide.modifiedTime && { modifiedTime: guide.modifiedTime.toISOString() }) }
      : { ...card, type: 'website' },
    twitter: { card: 'summary_large_image', title: cardTitle, description, images: [image] },
  };
}
