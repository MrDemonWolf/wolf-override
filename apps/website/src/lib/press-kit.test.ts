import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { contrastRatio, readToken, resolveBrandColors } from './brand-colors';
import {
  creatorCredit, downloadUrl, gameplay, logoColourways, logoLayouts,
  logoLightCyan, logoPath, pressFiles, stillPath,
} from './press-kit';
import { gameArtwork } from './seo';

/*
 * Checks for the design-system page's data (lib/press-kit.ts, lib/brand-colors.ts). The zip itself is
 * not committed: scripts/build-press-kit.ts builds it before every `dev` and `build`, and
 * scripts/check-website-export.sh checks the export contains it.
 */

// The contrast maths matches the WCAG reference points: black on white is 21:1, a colour on itself 1:1.
assert.equal(contrastRatio('#000000', '#ffffff'), 21);
assert.equal(contrastRatio('#8be3ff', '#8be3ff'), 1);

// Token parsing uses the first hex value and normalizes its case.
assert.equal(readToken(':root { --color-deep-cyan: #006A95; }\n.dark { --color-deep-cyan: #8be3ff; }', 'color-deep-cyan'), '#006a95');
assert.throws(() => readToken('--color-ink: var(--x);', 'color-ink'), /color-ink/);

// Every swatch resolves from the real stylesheet, and the text and accent colours the page
// recommends for body copy on the dark ground reach WCAG AA (4.5:1).
const colours = resolveBrandColors();
// The displayed Tailwind pair must match the contrast calculation.
for (const { token, against, swatch } of colours) {
  const [background, foreground] = against === 'color-text' ? [token, against] : [against, token];
  assert.equal(swatch, `bg-${background.replace(/^color-/, '')} text-${foreground.replace(/^color-/, '')}`);
}
for (const colour of colours.filter((c) => ['color-text', 'color-muted', 'color-accent', 'color-signal', 'color-deep-cyan'].includes(c.token))) {
  assert.ok(colour.contrast >= 4.5, `${colour.name} is ${colour.contrast}:1 against ${colour.againstName}, below AA`);
}

// Every kit file exists where the site keeps it, and each has its own name inside the zip.
for (const file of pressFiles) assert.ok(existsSync(path.join(process.cwd(), file.source)), `Missing press kit file ${file.source}`);
assert.equal(new Set(pressFiles.map((file) => file.zipPath)).size, pressFiles.length, 'Two press kit files share a zip path');

// Read the six-byte ICO header and each 16-byte directory entry. A renamed PNG or a
// missing 64 px frame can pass a file-existence check while breaking website icon pickers.
const favicon = readFileSync('public/favicon.ico');
const sizes = [16, 32, 48, 64, 96];
assert.deepEqual([...favicon.subarray(0, 6)], [0, 0, 1, 0, sizes.length, 0], 'Invalid favicon directory');
for (const [index, size] of sizes.entries()) {
  const entry = 6 + index * 16;
  assert.deepEqual([...favicon.subarray(entry, entry + 2)], [size, size], 'Unexpected favicon dimensions');
  const length = favicon.readUInt32LE(entry + 8);
  const offset = favicon.readUInt32LE(entry + 12);
  const frame = favicon.subarray(offset, offset + length);
  assert.equal(frame.length, length, 'Truncated favicon frame');
  assert.equal(frame.toString('hex', 0, 8), '89504e470d0a1a0a', 'Expected a PNG frame');
  assert.deepEqual([frame.readUInt32BE(16), frame.readUInt32BE(20)], [size, size]);
  if (size === 96) assert.deepEqual(frame, readFileSync('public/wolf-override-mark-96.png'));
}

// The logo-only cyan the page names is the one the light-background logo files really draw with.
for (const { id: layout } of logoLayouts) {
  const svg = readFileSync(path.join(process.cwd(), `public/brand/wolf-override-${layout}-for-light-bg.svg`), 'utf8').toLowerCase();
  assert.ok(svg.includes(logoLightCyan), `The ${layout} logo for light backgrounds does not use ${logoLightCyan}`);
}
// The wolf mark has no lettering, so its captions must not mention any.
for (const colourway of logoColourways) assert.ok(!('markNote' in colourway ? colourway.markNote : colourway.note).includes('lettering'), `Mark caption for ${colourway.id} mentions lettering`);

// The creators page gives the shared credit through <CreditLine />, never a hand-typed variant of it.
const creatorsPage = readFileSync(path.join(process.cwd(), 'src/content/creators.mdx'), 'utf8');
assert.ok(creatorsPage.includes('<CreditLine />') && !creatorsPage.includes(creatorCredit), 'The creators page must use <CreditLine /> for the credit');

// The full Credits page keeps the approved disclosure and the game links directly to the public policies.
const creditsPage = readFileSync(path.join(process.cwd(), 'src/content/credits.mdx'), 'utf8');
assert.match(creditsPage, /^## AI disclosure\s+<AiDisclosure \/>/m);
const gameShell = readFileSync(path.join(process.cwd(), '../game/scenes/main.gd'), 'utf8');
for (const slug of ['credits', 'terms', 'privacy']) {
  assert.ok(gameShell.includes(`https://wolfoverride.mrdemonwolf.dev/${slug}/`), `The game must link to /${slug}/`);
}
// The preview, individual links and archive must all describe the same vector and raster set.
const downloads = new Set(pressFiles.map(downloadUrl));
assert.equal(downloads.size, pressFiles.length);
for (const { id, pixels } of logoLayouts) {
  for (const { id: colour } of logoColourways) {
    const svgPath = logoPath(id, colour);
    const pngPath = logoPath(id, colour, 'png');
    assert.ok(downloads.has(svgPath) && downloads.has(pngPath));
    const vector = readFileSync(`public${svgPath}`, 'utf8');
    assert.match(vector, /<title>WOLF\/\/OVERRIDE /);
    assert.doesNotMatch(vector, /<image|<text|<script|<foreignObject/);
    assert.equal(vector.includes('id="mascot"'), id !== 'wordmark');
    assert.equal(vector.includes('id="slashes"'), id !== 'mark');
    const png = readFileSync(`public${pngPath}`);
    assert.equal(`${png.readUInt32BE(16)}x${png.readUInt32BE(20)}`, pixels === '512' ? '512x512' : pixels);
  }
}
/** Read a checked-in WebP preview and confirm the download list still points to originals. */
function previewBytes(url: string): number {
  assert.ok(!downloads.has(url), `Landing preview must stay out of the press kit: ${url}`);
  const image = readFileSync(`public${url}`);
  assert.equal(image.toString('ascii', 0, 4), 'RIFF', url);
  assert.equal(image.toString('ascii', 8, 12), 'WEBP', url);
  return image.length;
}

// Budget the largest responsive hero and both gameplay images on the homepage.
const hero = pressFiles.find((file) => downloadUrl(file) === gameArtwork);
assert.ok(hero, 'The original hero artwork is missing from the kit');
for (const width of [640, 1024]) previewBytes(`/repair-bay-key-art-${width}.webp`);
const landingImageBytes = readFileSync(hero.source).length
  + previewBytes('/first-repair-preview.webp') + previewBytes('/workshop-opening-preview.webp');
assert.ok(landingImageBytes < 350_000, `Landing artwork exceeds 350 kB: ${landingImageBytes} bytes`);
for (const { file } of gameplay) assert.ok(downloads.has(stillPath(file)), file);
for (const file of ['art/wolf-override-category-cover.jpg', 'art/corridor-hero.webp', 'art/wolf-override-social-cover.jpg',
  'creator/rescue-crew-thumbnail.jpg', 'creator/rescue-crew-thumbnail.svg']) {
  assert.ok(pressFiles.some(({ zipPath }) => zipPath === file), file);
}
const creator = readFileSync('public/press/rescue-crew-thumbnail.svg', 'utf8');
assert.match(creator, /id="corridor".+data:image\/jpeg;base64,/);
assert.match(creator, /<g id="title"/);
console.log(`Press kit data checks passed (${pressFiles.length} files, ${colours.length} colours).`);
