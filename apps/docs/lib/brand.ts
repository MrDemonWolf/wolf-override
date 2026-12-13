/**
 * The game's and the studio's names: the one home of both on the site. lib/press-kit.ts re-exports
 * them for the press page and its zip. They live in their own module, not in press-kit.ts, because
 * lib/seo.ts needs them for the title template and press-kit.ts imports seo.ts: putting them in
 * either file would make the two modules import each other, and the second to load would read
 * `undefined` while the first is still initialising.
 *
 * Plain strings only, so server components, the client phone menu and source.config.ts (which
 * fumadocs-mdx bundles on its own) can all import it.
 */

/** The spelling used from October 17 until November 29, 2026. */
const formerName = 'WOLF OVERRIDE';

/** The game's name, and the rules for writing it (Nathanial's decision, November 29, 2026). */
export const gameName = {
  /** The name everywhere: two forward slashes and no spaces, all capitals. */
  name: 'WOLF//OVERRIDE',
  /** Acceptable in running text where all capitals are not allowed (a headline style guide, a store field). */
  titleCase: 'Wolf//Override',
  /** The former spelling; only for listings' alternative names and quotes of history. */
  former: formerName,
  /**
   * Other names search engines should match to the game (JSON-LD `alternateName`): the former
   * spelling, so older links and listings still match, and the two words people type into search.
   */
  alternateNames: [formerName, 'Wolf Override'],
};

/** The studio, as it is credited everywhere. */
export const studioName = 'MrDemonWolf, Inc.';
