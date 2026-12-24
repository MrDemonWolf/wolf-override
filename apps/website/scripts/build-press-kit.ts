/*
 * Builds the press kit zip the design-system page offers: apps/website/public/press/wolf-override-press-kit.zip.
 *
 * Usage (from apps/website): `bun scripts/build-press-kit.ts`. The website workspace's `dev` and `build` scripts
 * run it first, so the zip is always fresh and `astro build` exports it (and the page reads its size).
 * The zip is git-ignored: every file in it already lives in the repository, and committing the zip
 * would store an extra multi-megabyte copy in Git history on every logo, screenshot or copy change.
 *
 * Contents: every file in lib/press-kit.ts `pressFiles` (logo set, wolf mark, screenshots, key art,
 * cover), read from where the site already keeps it, plus four text files written here from the same
 * module the page renders (START-HERE.txt, FACTS.txt, COPY.txt, LICENSE-ASSETS.txt). The zip is byte-stable
 * (lib/zip.ts), so rebuilding unchanged inputs gives the same file, and its size is capped at 25 MB so
 * the download stays quick on a phone connection.
 */
import { copyFileSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import * as kit from '@/lib/press-kit';
import { gameHook } from '@/lib/seo';
import { buildZip, type ZipEntry } from '@/lib/zip';

/** The zip on disk, relative to the website workspace folder this script runs in. */
const pressKitFile = path.join(process.cwd(), 'public', kit.pressKitPath);

/** 25 MB: the size budget for the whole download. */
const maxBytes = 25 * 1024 * 1024;

// Plain-text helpers. The files use LF line endings (every current text editor reads them) and end
// with one newline; a heading is underlined with "=" so it stands out without Markdown.
const heading = (text: string) => `${text}\n${'='.repeat(text.length)}\n`;
const bullets = (lines: readonly string[]) => lines.map((line) => `- ${line}`).join('\n');

/**
 * The text of each generated file, keyed by its zip path. Every value comes from lib/press-kit.ts.
 * COPY.txt holds the studio description, credit and AI disclosure verbatim.
 */
function pressTexts(): Record<(typeof kit.pressTextFiles)[number]['zipPath'], string> {
  const linkLines = kit.pressLinks.map((link) => `${link.label}: ${link.url}`);
  const contactLines = kit.pressContact.map((contact) => `${contact.label}: ${contact.url} (${contact.note})`);
  const credits = [kit.creditLine, kit.creatorCredit, '', heading('AI disclosure'), kit.aiDisclosure, ''];
  return {
    'START-HERE.txt': [
      heading(`${kit.gameName.name} artwork`),
      'Use art/wolf-override-category-cover.jpg for the 3:4 game cover.',
      'Use art/wolf-override-social-cover.jpg for wide link previews.',
      'Use art/repair-bay-key-art.webp for the current painting without the title.',
      'Screenshots are actual frames from the playable opening. The creator folder includes an editable thumbnail.',
      '',
      heading('Logos'),
      bullets(kit.logoLayouts.map(({ title, use }) => `${title} — ${use}`)),
      'Choose for-dark-bg or for-light-bg to match the surface behind the logo. Use the mono files for single-colour printing.',
      'Leave at least a quarter of a letter’s height clear on every side. Keep the two slashes with WOLF.',
      '',
      kit.creditLine,
      'See COPY.txt for the full credits and LICENSE-ASSETS.txt for usage terms.',
      '',
    ].join('\n'),
    'FACTS.txt': [
      heading(`${kit.gameName.name}: facts`),
      kit.facts.map(([label, value]) => `${label}: ${value}`).join('\n'),
      '',
      heading('Links'),
      linkLines.join('\n'),
      '',
      heading('Press contact'),
      contactLines.join('\n'),
      '',
      heading('Credit'),
      ...credits,
    ].join('\n'),
    'COPY.txt': [
      heading('Name'),
      bullets([
        `Write it ${kit.gameName.name}: two forward slashes, no spaces, all capitals.`,
        `Where all capitals are not allowed, ${kit.gameName.titleCase} is fine.`,
        `Do not write ${kit.gameName.former}; that spelling is retired.`,
      ]),
      '',
      heading('About the game'),
      gameHook,
      '',
      heading(`About ${kit.studioName}`),
      kit.studioDescription,
      '',
      heading('Credit line'),
      ...credits,
    ].join('\n'),
    'LICENSE-ASSETS.txt': [heading(`${kit.gameName.name} press kit: how you may use these files`), bullets(kit.assetTerms), '', `© ${kit.studioName} All rights reserved except as stated above.`, ''].join('\n'),
  };
}

/** Every zip entry, in order: the text files first (they explain the rest), then `pressFiles`. */
function pressKitEntries(): ZipEntry[] {
  const texts = pressTexts();
  return [
    ...kit.pressTextFiles.map(({ zipPath }) => ({ name: zipPath, data: Buffer.from(texts[zipPath], 'utf8') })),
    ...kit.pressFiles.map(({ zipPath, source }) => ({ name: zipPath, data: readFileSync(path.join(process.cwd(), source)) })),
  ];
}

if (import.meta.main) {
  // Copy shared masters during the static build so the README, game and site cannot drift.
  mkdirSync(path.dirname(pressKitFile), { recursive: true });
  for (const file of kit.pressFiles) {
    if (file.publishAs) copyFileSync(file.source, path.join('public', file.publishAs));
  }
  const zip = buildZip(pressKitEntries());
  if (zip.length > maxBytes) throw new Error(`Press kit is ${(zip.length / 1048576).toFixed(1)} MB, over the 25 MB budget`);
  writeFileSync(pressKitFile, zip);
  console.log(`Wrote ${kit.pressKitPath} (${kit.pressFiles.length + kit.pressTextFiles.length} files, ${(zip.length / 1048576).toFixed(1)} MB).`);
}
