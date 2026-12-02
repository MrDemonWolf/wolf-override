import { gameName, studioName } from '@/lib/brand';
import { creatorThumbnail, publisherProfileLinks, publisherUrl, siteUrl } from '@/lib/seo';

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
 * The AI disclosure as Nathanial Henniges approved it on 2026-10-19 (AI-01, now in
 * docs/archive/prototype-decisions.md), with one change: the game's name follows his November 29,
 * 2026 decision to write it WOLF//OVERRIDE (docs/decisions.md). Every other word is as approved.
 * The one home of the text on the site: the Credits page (app/docs/approved-copy.tsx), the
 * design-system page and the press kit's FACTS.txt and COPY.txt all read it from here, the game's
 * credits carry it word for word (lib/press-kit.test.ts checks), and store pages should paste it as
 * it is. Any other change requires a new approval.
 */
export const aiDisclosure =
  'WOLF//OVERRIDE is a solo project by Nathanial Henniges (MrDemonWolf, Inc.). AI tools were used with careful human oversight to support the creative process for art and code. The story, characters and game design are his, and every AI-assisted asset is reviewed, edited and credited.';

/** Where the design-system page lives, with the trailing slash every site path uses. */
export const designSystemPath = '/design-system/';

/**
 * The press kit download, as served by the site. scripts/build-press-kit.ts writes it to
 * apps/docs/public/press/wolf-override-press-kit.zip before every `dev` and `build`; it is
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

/**
 * Where the game stands, for the landing page and FACTS.txt. Status only, with no story: Nathanial
 * Henniges approves story wording (docs style guide, rule 12) and has approved no description of
 * the new opening, so the press kit offers no "About the game" text until he does.
 */
export const releaseStatus = 'No release date announced.';
/** What the current development build contains (see the Play the opening guide page). */
export const buildStatus = 'The development build includes a playable opening in the charging bay and workshop.';
/** Both, after "Coming soon": the press kit's Status fact. The landing page's heading already says "Coming soon". */
export const developmentStatus = `Coming soon. ${releaseStatus} ${buildStatus}`;

/**
 * The press kit's gameplay screenshot: a 1920x1080 desktop frame of the workshop from the container
 * renderer (tools/render/render.sh), with no touch controls or menus. Asset register entry
 * press-workshop-opening.
 */
export const openingStill = '/press/workshop-opening.jpg';

/** Current project facts for the press kit and FACTS.txt. */
export const facts: [label: string, value: string][] = [
  ['Name', `${gameName.name} (formerly written ${gameName.former})`],
  ['Developer and publisher', studioName],
  ['Created by', 'Nathanial Henniges'],
  ['Creator permission', `${siteUrl}/docs/creators/`],
  ['Status', developmentStatus],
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
  `For permission to publish your own monetized streams, videos and clips, see ${siteUrl}/docs/creators/.`,
  'Do not change the logo or the wolf mark: no stretching, recolouring, effects, cropping or redrawing. Use the files as they are.',
  `The logo is provisional and was made with AI assistance (details: ${siteUrl}/docs/credits/). It may change before release.`,
  `All other rights are reserved by ${studioName}; these files are not covered by the GPL licence of the game's code.`,
  'The fonts (Montserrat and Roboto) are under the SIL Open Font License 1.1; get them from their own projects.',
];

/** One file of the press kit. */
export type PressFile = {
  /** Path inside the zip. */
  zipPath: string;
  /** Where the file lives, relative to the docs app folder (apps/docs), which the build and scripts run in. */
  source: string;
  /** What it is, for the page's file list. */
  title: string;
};

/**
 * The cyan of the rule and the ring in the logo files made for light backgrounds (the *-for-light-bg
 * SVGs in public/brand/ draw with it). It is not a site token: it lives only in those files, and it is
 * too faint on white for text, so the page shows it beside the palette as a logo-only colour.
 */
export const logoLightCyan = '#00aced';

/**
 * The colourways every logo layout comes in, with the short note the page shows for each. `note`
 * describes the stacked and horizontal logos (which have lettering); `markNote`, where given,
 * describes the wolf mark alone, which has none. The hex codes are the ones the SVG files draw with.
 */
export const logoColourways = [
  { id: 'for-dark-bg', title: 'For dark backgrounds', note: 'White lettering, light cyan #8BE3FF rule', markNote: 'Light cyan #8BE3FF ring' },
  { id: 'for-light-bg', title: 'For light backgrounds', note: `Navy lettering, cyan ${logoLightCyan.toUpperCase()} rule`, markNote: `Cyan ${logoLightCyan.toUpperCase()} ring` },
  { id: 'mono-white', title: 'One colour, white', note: 'Stamps, merch and busy photos' },
  { id: 'mono-navy', title: 'One colour, navy', note: 'Stamps, print and light photos' },
] as const satisfies readonly { id: string; title: string; note: string; markNote?: string }[];

// The logo files: an SVG of every layout and colourway, plus PNG exports at fixed sizes. The dark
// mark SVG is the site's own favicon mark (public/wolf-override-mark.svg), not a second copy.
const logoFiles: PressFile[] = logoColourways.flatMap(({ id, title }) => [
  { zipPath: `logo/svg/wolf-override-stacked-${id}.svg`, source: `public/brand/wolf-override-stacked-${id}.svg`, title: `Stacked logo, ${title.toLowerCase()} (SVG)` },
  { zipPath: `logo/svg/wolf-override-horizontal-${id}.svg`, source: `public/brand/wolf-override-horizontal-${id}.svg`, title: `Horizontal logo, ${title.toLowerCase()} (SVG)` },
  {
    zipPath: `logo/svg/wolf-override-mark-${id}.svg`,
    source: id === 'for-dark-bg' ? 'public/wolf-override-mark.svg' : `public/brand/wolf-override-mark-${id}.svg`,
    title: `Wolf mark, ${title.toLowerCase()} (SVG)`,
  },
  { zipPath: `logo/png/wolf-override-stacked-1500x1000-${id}.png`, source: `public/brand/wolf-override-stacked-1500x1000-${id}.png`, title: `Stacked logo, ${title.toLowerCase()} (PNG, 1500x1000)` },
  { zipPath: `logo/png/wolf-override-horizontal-1200x400-${id}.png`, source: `public/brand/wolf-override-horizontal-1200x400-${id}.png`, title: `Horizontal logo, ${title.toLowerCase()} (PNG, 1200x400)` },
  { zipPath: `logo/png/wolf-override-mark-512-${id}.png`, source: `public/brand/wolf-override-mark-512-${id}.png`, title: `Wolf mark, ${title.toLowerCase()} (PNG, 512x512)` },
]);

/** Every file in the press kit except the three generated text files, in zip order. */
export const pressFiles: PressFile[] = [
  ...logoFiles,
  { zipPath: 'screenshots/workshop-opening.jpg', source: `public${openingStill}`, title: 'Workshop gameplay (JPEG, 1920×1080)' },
  { zipPath: 'creator/rescue-crew-thumbnail.jpg', source: `public${creatorThumbnail}`, title: 'Creator thumbnail (JPEG, 1280×720)' },
  { zipPath: 'creator/rescue-crew-thumbnail.svg', source: 'public/press/rescue-crew-thumbnail.svg', title: 'Editable creator thumbnail (SVG)' },
];

/** The zip's text files, in zip order: what each is called and what it holds. */
export const pressTextFiles = [
  { zipPath: 'FACTS.txt', title: 'Facts and links' },
  { zipPath: 'COPY.txt', title: 'Name, studio description, credits and AI disclosure' },
  { zipPath: 'LICENSE-ASSETS.txt', title: 'How you may use these files' },
] as const;
