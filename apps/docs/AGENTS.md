# Marketing website

The site uses Next.js, MDX and Tailwind 4 and exports to GitHub Pages. Read the [project instructions](../../AGENTS.md) first.

- Use the shared header, footer, colour tokens and typography in `app/`. Reuse existing art and components.
- Write short, spoiler-free player copy. Preserve approved story wording, press copy and credit lines. Only claim what is playable or downloadable today.
- Keep existing `/docs/` player, credit and legal URLs and their linked anchors working for older builds. Development notes belong in the repository and research in Notion.
- Keep `content/docs/changelog.mdx` as the changelog source for the website and in-game copy. Regenerate the text with `python3 scripts/export_changelog.py`.
- Keep the export static, without server-only routes, the Next.js image optimiser or non-WOFF2 fonts.

Run `bun run docs:check`, `bun run docs:test` and `bun run docs:build`. Check changed pages with a headless browser at phone and desktop widths.
