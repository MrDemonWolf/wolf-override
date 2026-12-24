import { gameName, studioName } from '@/lib/brand';
import { categoryCover, creatorThumbnail, gameArtwork, gameHook, publisherProfileLinks, publisherUrl, siteUrl, socialCover } from '@/lib/seo';

/** Shared public brand facts and press-kit licensing, used by the page and its ZIP. */

/** The names live in lib/brand.ts (see there for why); the press page and its zip read them from here. */
export { gameName, studioName };

/** The one-line credit to put under the logo or at the end of an article. */
export const creditLine = `${gameName.name} by ${studioName}`;

/**
 * The creator credit: the site footer, the creators page (`<CreditLine />`), the design-system page
 * and the press kit's text files read it from here. The game's title screen and credits still word it
 * their own way; matching them is a change to the game's text, not to this line.
 */
export const creatorCredit = 'Original concept, core story and creative vision: Nathanial Henniges.';

/** Approved studio description (the IGDB company entry, October 17, 2026; game name updated November 29). */
export const studioDescription =
  'MrDemonWolf, Inc. is the one-person studio of Nathanial Henniges, a software developer since 2012 based in Beloit, Wisconsin. He builds web apps, macOS apps, WordPress sites and open-source tools like FluffBoost, WolfWave and ConPaws, streams live coding on Twitch, makes videos on YouTube, and is now building his next game, WOLF//OVERRIDE.';

/**
 * Nathanial Henniges approved the AI disclosure on October 19, 2026 (AI-01).
 * The name follows his November 29, 2026 decision to write it WOLF//OVERRIDE.
 * Both decisions are indexed in the Notion project archive.
 * The one home of the text on the site: the Credits page (src/components/approved-copy.tsx), the
 * design-system page and the press kit's FACTS.txt and COPY.txt all read it from here. The game
 * links to the Credits page, and store pages should use the approved text. Any wording change
 * requires a new approval.
 */
export const aiDisclosure =
  'WOLF//OVERRIDE is a solo project by Nathanial Henniges (MrDemonWolf, Inc.). AI tools were used with careful human oversight to support the creative process for art and code. The story, characters and game design are his, and every AI-assisted asset is reviewed, edited and credited.';

/** Where the design-system page lives, with the trailing slash every site path uses. */
export const designSystemPath = '/press/';

/**
 * The press kit download, as served by the site. scripts/build-press-kit.ts writes it to
 * apps/website/public/press/wolf-override-press-kit.zip before every `dev` and `build`; it is
 * git-ignored, so the repository never stores a second copy of the files it packs.
 */
export const pressKitPath = '/press/wolf-override-press-kit.zip';

/** The profiles listed for press: the publisher's confirmed profiles minus GitHub and LinkedIn, which are not marketing channels. */
export const pressLinks = publisherProfileLinks.filter((profile) => !['GitHub', 'LinkedIn'].includes(profile.label));

/** Where press should get in touch: no email address on purpose (the Discord and the studio site route messages). */
export const pressContact = [
  { label: 'Discord', url: pressLinks.find((link) => link.label === 'Discord')!.url, note: 'Fastest. Ask in the server and say you are press.' },
  { label: 'mrdemonwolf.com', url: publisherUrl, note: 'The studio site, with its own contact options.' },
];

/** Release status shared by the home page and FACTS.txt. */
export const releaseStatus = 'No release date announced.';
/** What the current development build contains (see the Play the opening guide page). */
export const buildStatus = 'The development build includes a playable opening in the charging bay and workshop.';
/** Use the same development status on the site and offline without promising a launch window. */
export const developmentStatus = `In development. ${releaseStatus} ${buildStatus}`;

/** Actual 16:9 desktop gameplay, in gallery order. The same files ship in the press kit. */
export const gameplay = [
  { file: 'workshop-opening', title: 'The workshop', alt: 'An amber marker points to the radio. WOLF rests beside the engineer on the workshop floor.' },
  { file: 'charging-bay', title: 'The repair', alt: 'The engineer kneels by WOLF in the charging bay and says, “Okay. I’ll wait.”' },
  { file: 'bay-door', title: 'The charging bay', alt: 'WOLF turns in the aisle between the raised charging grille and an open blue-lit doorway.' },
  { file: 'workshop-radio', title: 'The emergency radio', alt: 'The engineer listens at the workbench. The radio clicks under an amber lamp.' },
] as const;

/** Full-resolution gameplay original for the enlarged view and press downloads. */
export const stillPath = (file: string) => `/press/${file}.jpg`;

/** Gallery thumbnail and display widths in pixels, matching scripts/make_brand.py. */
export const stillThumbWidth = 320;
export const stillDisplayWidths = [768, 1536] as const;
export const stillPreviewPath = (file: string, width: number) => `/press/${file}-${width}.webp`;

/** Small portrait for the landing press card. The press kit links to the full cover. */
export const categoryCoverPreview = { src: '/press/wolf-override-category-cover-480.webp', width: 480, height: 640 };

/** Current facts for the press kit and FACTS.txt. */
export const facts: [label: string, value: string][] = [
  ['Name', `${gameName.name} (formerly written ${gameName.former})`],
  ['Developer and publisher', studioName],
  ['Created by', 'Nathanial Henniges'],
  ['Creator permission', `${siteUrl}/creators/`],
  ['Status', developmentStatus],
  ['Price', 'Free'],
  ['Game', gameHook],
  ['Engine', 'Godot'],
  ['Website', `${siteUrl}/`],
  ['Press kit and brand guide', `${siteUrl}${designSystemPath}`],
];

/**
 * The asset licence, one rule per line: the page's licence list and LICENSE-ASSETS.txt. It matches
 * the Legal page: the art and logo are outside the code's GPL, and their rights review is still open.
 */
export const assetTerms = [
  `You may use these files to write about, stream, review or promote ${gameName.name}, in print, video or online, with the credit "${creditLine}".`,
  'For creator thumbnails, you may add your own episode title in the open space beneath the logo.',
  `For permission to publish your own monetized streams, videos and clips, see ${siteUrl}/creators/.`,
  'Do not change the logo or the wolf mark: no stretching, recolouring, effects, cropping or redrawing. Use the files as they are.',
  `The logo is provisional and was made with AI assistance (details: ${siteUrl}/credits/). It may change before release.`,
  `All other rights are reserved by ${studioName}; these files are not covered by the GPL licence of the game's code.`,
  'The website fonts (Montserrat, Roboto and JetBrains Mono) are under the SIL Open Font License 1.1; get them from their own projects.',
];

/** One file of the press kit. */
export type PressFile = {
  /** Path inside the zip. */
  zipPath: string;
  /** Relative to apps/website, including when the original is shared with the game or README. */
  source: string;
  /** Name to copy into public/ at build time for masters that live elsewhere in the repository. */
  publishAs?: string;
  /** What it is, for the page's file list. */
  title: string;
};

/** Use the light version's deeper cyan only in the artwork, never for text on white. */
export const logoLightCyan = '#00aced';

export const logoColourways = [
  { id: 'for-dark-bg', title: 'Dark backgrounds', note: 'White type, cyan slashes', markNote: 'Silver plates, cyan eye' },
  { id: 'for-light-bg', title: 'Light backgrounds', note: 'Navy type, blue slashes', markNote: 'Silver plates, blue eye' },
  { id: 'mono-white', title: 'Solid white', note: 'One ink on dark surfaces' },
  { id: 'mono-navy', title: 'Solid navy', note: 'One ink on light surfaces' },
] as const;

/** PNG sizes follow scripts/make_brand.py. The SVGs can scale independently. */
export const logoLayouts = [
  { id: 'wordmark', title: 'Title', pixels: '1624x532', use: 'Use over a clear area of a picture. Keep both lines together.' },
  { id: 'horizontal', title: 'Horizontal logo', pixels: '1200x400', use: 'Use for site headers and wide banners at least 160 px across.' },
  { id: 'stacked', title: 'Stacked logo', pixels: '1500x1000', use: 'Use for posters and tiles at least 150 px across.' },
  { id: 'mark', title: 'Wolf mark', pixels: '512', use: 'Use for avatars and square spaces. Leave the ears and muzzle in view.' },
] as const;

/** One home for the favicon exception, thumbnail previews, header and file list. */
export function logoPath(layout: typeof logoLayouts[number]['id'], colour: typeof logoColourways[number]['id'], format: 'svg' | 'png' = 'svg') {
  if (layout === 'mark' && colour === 'for-dark-bg' && format === 'svg') return '/wolf-override-mark.svg';
  const size = format === 'png' ? `-${logoLayouts.find((item) => item.id === layout)!.pixels}` : '';
  return `/brand/wolf-override-${layout}${size}-${colour}.${format}`;
}

const logoFiles = (['svg', 'png'] as const).flatMap((format) =>
  logoLayouts.flatMap((layout) => logoColourways.map((colour) => {
    const url = logoPath(layout.id, colour.id, format);
    const filename = url.endsWith('/wolf-override-mark.svg') ? 'wolf-override-mark-for-dark-bg.svg' : url.split('/').pop();
    const size = layout.pixels === '512' ? '512×512' : layout.pixels.replace('x', '×');
    return {
      zipPath: `logo/${format}/${filename}`,
      source: `public${url}`,
      title: `${layout.title}, ${colour.title.toLowerCase()} (${format === 'svg' ? 'SVG' : `PNG, ${size}`})`,
    };
  })),
);

/** Public address whether the original is already in public/ or copied during the static build. */
export const downloadUrl = (file: PressFile) => file.publishAs ?? file.source.slice('public'.length);

/** Files packed by build-press-kit.ts, including masters shared with Godot and the README. */
export const pressFiles: PressFile[] = [
  ...logoFiles,
  { zipPath: 'art/wolf-override-category-cover.jpg', source: '../../art/press/wolf-override-cover.jpg', publishAs: categoryCover, title: 'Portrait cover (JPEG, 1200×1600)' },
  { zipPath: 'art/corridor-hero.webp', source: '../game/assets/brand/title-corridor.webp', publishAs: '/press/corridor-hero.webp', title: 'Earlier corridor illustration (WebP, 1672×941)' },
  { zipPath: 'art/repair-bay-key-art.webp', source: `public${gameArtwork}`, title: 'Underground bay artwork (WebP, 1672×941)' },
  { zipPath: 'art/wolf-override-social-cover.jpg', source: `public${socialCover}`, title: 'Link preview (JPEG, 1200×630)' },
  ...gameplay.map(({ file, title }) => ({ zipPath: `screenshots/${file}.jpg`, source: `public${stillPath(file)}`, title: `${title} (JPEG, 1920×1080)` })),
  { zipPath: 'creator/rescue-crew-thumbnail.jpg', source: `public${creatorThumbnail}`, title: 'Creator thumbnail (JPEG, 1280×720)' },
  { zipPath: 'creator/rescue-crew-thumbnail.svg', source: 'public/press/rescue-crew-thumbnail.svg', title: 'Editable creator thumbnail (SVG)' },
];

/** The zip's text files, in zip order: what each is called and what it holds. */
export const pressTextFiles = [
  { zipPath: 'START-HERE.txt', title: 'Choose the artwork for each use' },
  { zipPath: 'FACTS.txt', title: 'Facts and links' },
  { zipPath: 'COPY.txt', title: 'Name, studio description, credits and AI disclosure' },
  { zipPath: 'LICENSE-ASSETS.txt', title: 'How you may use these files' },
] as const;
