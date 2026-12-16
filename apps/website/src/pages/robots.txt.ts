import type { APIRoute } from 'astro';
import { siteUrl } from '@/lib/seo';

/** Point crawlers to the same canonical sitemap as the exported pages. */
export const GET: APIRoute = () => new Response(`User-agent: *\nAllow: /\nSitemap: ${siteUrl}/sitemap.xml\n`, {
  headers: { 'Content-Type': 'text/plain; charset=utf-8' },
});
