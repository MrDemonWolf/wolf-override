import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { contrastRatio, readToken, resolveBrandColors } from './brand-colors';
import { aiDisclosure, logoColourways, logoLightCyan, pressFiles } from './press-kit';

/*
 * Checks for the design-system page's data (lib/press-kit.ts, lib/brand-colors.ts). The zip itself is
 * not committed: scripts/build-press-kit.ts builds it before every `dev` and `build`, and
 * scripts/check-docs-export.sh checks the export contains it.
 */

// The contrast maths matches the WCAG reference points: black on white is 21:1, a colour on itself 1:1.
assert.equal(contrastRatio('#000000', '#ffffff'), 21);
assert.equal(contrastRatio('#8be3ff', '#8be3ff'), 1);

// Tokens are read as the first 6-digit hex value, so the light :root cyan wins over the .dark one.
assert.equal(readToken(':root { --color-fd-primary: #006A95; }\n.dark { --color-fd-primary: #8be3ff; }', 'color-fd-primary'), '#006a95');
assert.throws(() => readToken('--color-ink: var(--x);', 'color-ink'), /color-ink/);

// Every swatch resolves from the real stylesheet, and the text and accent colours the page
// recommends for body copy on the dark ground reach WCAG AA (4.5:1).
const colours = resolveBrandColors();
for (const colour of colours.filter((c) => ['color-text', 'color-muted', 'color-accent', 'color-fd-primary'].includes(c.token))) {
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
for (const layout of ['stacked', 'horizontal', 'mark']) {
  const svg = readFileSync(path.join(process.cwd(), `public/brand/wolf-override-${layout}-for-light-bg.svg`), 'utf8').toLowerCase();
  assert.ok(svg.includes(logoLightCyan), `The ${layout} logo for light backgrounds does not use ${logoLightCyan}`);
}
// The wolf mark has no lettering, so its captions must not mention any.
for (const colourway of logoColourways) assert.ok(!('markNote' in colourway ? colourway.markNote : colourway.note).includes('lettering'), `Mark caption for ${colourway.id} mentions lettering`);

// Keep the same disclosure in the press kit and the restored game credits.
assert.ok(readFileSync(path.join(process.cwd(), '../game/ui/credits.tscn'), 'utf8').includes(aiDisclosure), 'Game and press kit AI disclosures differ');
assert.deepEqual(pressFiles.filter((file) => !file.zipPath.startsWith('logo/')).map((file) => file.zipPath), [
  'screenshots/workshop-opening.webp',
  'creator/rescue-crew-thumbnail.jpg',
  'creator/rescue-crew-thumbnail.svg',
], 'Current gameplay and creator files accompany the logos');
console.log(`Press kit data checks passed (${pressFiles.length} files, ${colours.length} colours).`);
