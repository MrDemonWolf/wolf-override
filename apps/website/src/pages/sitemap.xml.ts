import type { APIRoute } from 'astro';
import { execFileSync } from 'node:child_process';
import { siteUrl } from '@/lib/seo';
import { designSystemPath } from '@/lib/press-kit';
import { versions } from '@/lib/changelog';
import { referenceSlugs } from '@/lib/reference-pages';

/** Derive article dates from tracked content, omitting dates absent from a shallow checkout. */
function modifiedDate(slug: string): string {
  try {
    return execFileSync('git', ['log', '-1', '--format=%cs', '--', `src/content/${slug}.mdx`], { encoding: 'utf8' }).trim();
  } catch {
    return '';
  }
}

/** List extensionless public pages. Asset files and the 404 response are not sitemap entries. */
export const GET: APIRoute = () => {
  const urls: { pathname: string; date?: string }[] = [
    { pathname: '/' },
    { pathname: designSystemPath },
    ...versions.map(({ href }) => ({ pathname: href })),
    ...referenceSlugs.map((slug) => ({ pathname: `/${slug}/`, date: modifiedDate(slug) })),
  ];
  const entries = urls.map(({ pathname, date }) =>
    `<url><loc>${siteUrl}${pathname}</loc>${date ? `<lastmod>${date}</lastmod>` : ''}</url>`);
  return new Response(`<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${entries.join('\n')}\n</urlset>\n`, {
    headers: { 'Content-Type': 'application/xml; charset=utf-8' },
  });
};
