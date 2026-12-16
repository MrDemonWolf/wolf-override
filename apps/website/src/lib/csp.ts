/**
 * The site's Content-Security-Policy, written into every page as `<meta http-equiv>` by
 * layouts/site.astro. GitHub Pages cannot send response headers, so the meta tag is the only way to
 * set one . A meta policy cannot carry frame-ancestors,
 * report-uri or sandbox; browsers ignore those there, so they are left out.
 *
 * Scripts, styles, fonts and artwork load from the site itself. Links to GitHub and
 * publisher profiles are navigations, which the policy does not limit.
 *
 * The Play page also reads public build metadata from GitHub's API.
 *
 * Two rendering allowances are needed:
 * - script-src 'unsafe-inline': Astro emits inline bootstrap scripts for interactive islands.
 * - style-src 'unsafe-inline': React writes inline styles such as the press kit's colour swatches.
 *
 * The development server uses a WebSocket for hot reload, so
 * {@link contentSecurityPolicy} adds those only when `dev` is true.
 */
const directives: Record<string, string[]> = {
  'default-src': ["'self'"],
  'script-src': ["'self'", "'unsafe-inline'"],
  'style-src': ["'self'", "'unsafe-inline'"],
  'img-src': ["'self'"],
  'font-src': ["'self'"],
  'connect-src': ["'self'"],
  'object-src': ["'none'"],
  'base-uri': ["'self'"],
  'form-action': ["'self'"],
};

/**
 * The policy as one `content` string, such as `default-src 'self'; script-src ...`.
 * `dev` (true under `astro dev`) adds 'unsafe-eval' to script-src and ws: to connect-src.
 */
export function contentSecurityPolicy(dev = false, playtestDownloads = false): string {
  return Object.entries(directives)
    .map(([name, sources]) => {
      const extra = !dev ? [] : name === 'script-src' ? ["'unsafe-eval'"] : name === 'connect-src' ? ['ws:'] : [];
      const buildMetadata = name === 'connect-src' && playtestDownloads ? ['https://api.github.com'] : [];
      return [name, ...sources, ...extra, ...buildMetadata].join(' ');
    })
    .join('; ');
}
