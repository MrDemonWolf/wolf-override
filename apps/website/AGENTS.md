# Marketing website

The Astro site exports static HTML to GitHub Pages. Read the [project instructions](../../AGENTS.md) first.

- Reuse the existing artwork, Tailwind 4 tokens and typography. Hydrate only interactive components such as the compact navigation and gallery.
- Keep the site spoiler-free. Preserve approved story wording, press copy and credit lines. Only claim what is playable or downloadable today.
- Use clean URLs for Play, Press, Credits, the changelog and legal pages. Keep internal links, game links and downloads in sync. The retired URLs have no redirects.
- Keep `src/content/changelog.mdx` as the source for the website and in-game changelog. Regenerate the text with `python3 scripts/export_changelog.py`.

Run `bun run website:check`, `bun run website:test` and `bun run website:build`. Check changed pages with a headless browser at phone and desktop widths.
