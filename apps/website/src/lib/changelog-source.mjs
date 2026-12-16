// @ts-check

const milestoneHeading = /^## (\d+\.\d+\.\d+) - ([^\r\n]+)$/gm;

/** Read cut version headings in file order from the tracked changelog MDX. @param {string} source */
export function changelogMilestones(source) {
  return [...source.matchAll(milestoneHeading)].map(([heading, version, date]) => ({
    version,
    date,
    anchor: heading.slice(3).toLowerCase().replaceAll('.', '').replaceAll(' ', '-'),
  }));
}

/** Let the site render one portion of the shared MDX on each static route. */
export function changelogPages() {
  return {
    name: 'changelog-pages',
    enforce: /** @type {const} */ ('pre'),
    transform: {
      order: /** @type {const} */ ('pre'),
      filter: { id: /\/src\/content\/changelog\.mdx$/ },
      /** @param {string} source */
      handler(source) {
        const frontmatter = source.match(/^---\r?\n[\s\S]*?\r?\n---\r?\n/);
        if (!frontmatter) throw new Error('Changelog front matter is missing');
        const body = source.slice(frontmatter[0].length);
        const sections = body.replace(milestoneHeading, (heading, version) =>
          `</ChangelogEntry>\n\n<ChangelogEntry version="${version}">\n\n${heading}`);
        return `${frontmatter[0]}\n<ChangelogEntry version="next">\n${sections}\n</ChangelogEntry>\n`;
      },
    },
  };
}
