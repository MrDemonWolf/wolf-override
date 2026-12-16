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

/** Suffix shared by browser titles and article link previews. */
export const titleTemplate = `%s | ${gameName.name}`;

/** Share consistent canonical URLs and social cards across the site. */
export function pageMetadata(
  title: string,
  description: string,
  path: string,
  article?: { modifiedTime?: Date },
): Metadata {
  const url = `${siteUrl}${path}`;
  // Use the site-owned brand asset so link previews remain independent of the game runtime.
  const image = { url: `${siteUrl}${socialCover}`, width: 1200, height: 630, alt: creatorThumbnailAlt };
  const cardTitle = article ? titleTemplate.replace('%s', title) : title;
  const card = { siteName: gameName.name, title: cardTitle, description, url, locale: 'en_US', images: [image] };
  return {
    title,
    description,
    alternates: { canonical: url },
    openGraph: article
      ? { ...card, type: 'article', ...(article.modifiedTime && { modifiedTime: article.modifiedTime.toISOString() }) }
      : { ...card, type: 'website' },
    twitter: { card: 'summary_large_image', title: cardTitle, description, images: [image] },
  };
}
