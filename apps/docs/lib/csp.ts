/**
 * The site's Content-Security-Policy, written into every page as `<meta http-equiv>` by
 * app/layout.tsx. GitHub Pages cannot send response headers, so the meta tag is the only way to
 * set one (Codex review, next.config.mjs:4). A meta policy cannot carry frame-ancestors,
 * report-uri or sandbox; browsers ignore those there, so they are left out.
 *
 * Scripts, styles, fonts and artwork load from the site itself. Links to GitHub and
 * publisher profiles are navigations, which the policy does not limit.
 *
 * Two allowances are needed:
 * - script-src 'unsafe-inline': the static export writes inline scripts on every page (Next's
 *   `self.__next_f` page data). A static site cannot hand out a
 *   per-request nonce, and the inline scripts change with every build and page, so hashes would
 *   need a post-build rewrite of every file.
 * - style-src 'unsafe-inline': React writes inline styles such as the press kit's colour swatches.
 *
 * `next dev` also needs eval for React's debugging and a WebSocket for hot reload, so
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
 * `dev` (true under `next dev`) adds 'unsafe-eval' to script-src and ws: to connect-src.
 */
export function contentSecurityPolicy(dev = false): string {
  return Object.entries(directives)
    .map(([name, sources]) => {
      const extra = !dev ? [] : name === 'script-src' ? ["'unsafe-eval'"] : name === 'connect-src' ? ['ws:'] : [];
      return [name, ...sources, ...extra].join(' ');
    })
    .join('; ');
}
