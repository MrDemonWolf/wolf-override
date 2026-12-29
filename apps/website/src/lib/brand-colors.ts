import { readFileSync } from 'node:fs';
import path from 'node:path';

/*
 * The brand colours the design-system page shows, read from the site's own stylesheet at build time,
 * so the swatches and their hex codes can never drift from the colours the site really uses.
 * src/components/global.css is the single source: its @theme block holds the site palette and press contrast colours. Contrast ratios are computed here (WCAG 2.2 formula), not typed by hand.
 * Server-only: it reads the file system, so only server components, scripts and tests may import it.
 */

/** src/components/global.css, from the website workspace folder that `astro build` and the website scripts run in. */
const globalCssFile = path.join(process.cwd(), 'src', 'components', 'global.css');

/** One swatch on the page: the CSS custom property it comes from and what it is for. */
export type BrandColor = {
  /** Display name, e.g. "Ink". */
  name: string;
  /** The custom property in src/components/global.css, without the leading dashes, e.g. "color-ink". */
  token: string;
  /** Full utility names let Tailwind discover both colours at build time. */
  swatch: string;
  /** What the colour is used for, one short line. */
  use: string;
  /**
   * The colour its contrast is measured against: a token for dark-palette pairs, or "white" for the
   * light-ground cyan. Background swatches are measured against Text (text on them); text and accent
   * swatches against Ink (them on the page background).
   */
  against: string;
};

/**
 * The swatches, in page order. The dark swatches describe the website palette;
 * the last is the press accent for light backgrounds.
 */
const brandColors: BrandColor[] = [
  { name: 'Ink', token: 'color-ink', swatch: 'bg-ink text-text', use: 'Page background', against: 'color-text' },
  { name: 'Panel navy', token: 'color-panel', swatch: 'bg-panel text-text', use: 'Footer and dark logo previews', against: 'color-text' },
  { name: 'Surface', token: 'color-surface', swatch: 'bg-surface text-text', use: 'Cards and raised panels', against: 'color-text' },
  { name: 'Cyan', token: 'color-accent', swatch: 'bg-ink text-accent', use: 'Links, labels and focus indicators on dark', against: 'color-ink' },
  { name: 'Signal cyan', token: 'color-signal', swatch: 'bg-ink text-signal', use: 'Primary buttons with Ink text', against: 'color-ink' },
  { name: 'Text', token: 'color-text', swatch: 'bg-ink text-text', use: 'Headings and body text on dark', against: 'color-ink' },
  { name: 'Muted', token: 'color-muted', swatch: 'bg-ink text-muted', use: 'Secondary text on dark', against: 'color-ink' },
  { name: 'Deep cyan', token: 'color-deep-cyan', swatch: 'bg-white text-deep-cyan', use: 'Links and accents on white or light grounds', against: 'white' },
];

/**
 * Returns the first value of `--<token>:` in `css` as a lower-case hex code, or throws when it is
 * missing or not a 6-digit hex code, so a renamed token fails the build instead of showing a blank.
 */
export function readToken(css: string, token: string): string {
  const match = new RegExp(`--${token}:\\s*(#[0-9a-fA-F]{6})\\b`).exec(css);
  if (!match) throw new Error(`src/components/global.css has no 6-digit hex value for --${token}`);
  return match[1].toLowerCase();
}

/** WCAG 2.2 relative luminance of a #rrggbb colour (0 for black to 1 for white). */
function luminance(hex: string): number {
  const channel = (offset: number) => {
    const value = parseInt(hex.slice(offset, offset + 2), 16) / 255;
    return value <= 0.04045 ? value / 12.92 : ((value + 0.055) / 1.055) ** 2.4;
  };
  return 0.2126 * channel(1) + 0.7152 * channel(3) + 0.0722 * channel(5);
}

/** WCAG contrast ratio of two #rrggbb colours, from 1 (none) to 21 (black on white). */
export function contrastRatio(a: string, b: string): number {
  const [light, dark] = [luminance(a), luminance(b)].sort((x, y) => y - x);
  return (light + 0.05) / (dark + 0.05);
}

/**
 * A swatch with its hex code, the display name of the colour it is measured against, and the
 * contrast ratio between them rounded to one decimal.
 */
export type ResolvedBrandColor = BrandColor & { hex: string; againstName: string; contrast: number };

/** Every swatch in `brandColors` with its value read from `file` (default: src/components/global.css). */
export function resolveBrandColors(file: string = globalCssFile): ResolvedBrandColor[] {
  const css = readFileSync(file, 'utf8');
  return brandColors.map((color) => {
    const hex = readToken(css, color.token);
    const againstHex = color.against === 'white' ? '#ffffff' : readToken(css, color.against);
    const againstName = color.against === 'white' ? 'White' : (brandColors.find((other) => other.token === color.against)?.name ?? color.against);
    return { ...color, hex, againstName, contrast: Math.round(contrastRatio(hex, againstHex) * 10) / 10 };
  });
}
