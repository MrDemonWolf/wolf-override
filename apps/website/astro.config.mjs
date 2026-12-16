import mdx from '@astrojs/mdx';
import react from '@astrojs/react';
import tailwindcss from '@tailwindcss/vite';
import { defineConfig } from 'astro/config';
import { changelogPages } from './src/lib/changelog-source.mjs';
import { siteUrl } from './src/lib/seo.ts';

export default defineConfig({
  site: siteUrl,
  output: 'static',
  trailingSlash: 'always',
  integrations: [mdx(), react()],
  vite: { plugins: [changelogPages(), tailwindcss()] },
  markdown: { syntaxHighlight: false },
});
