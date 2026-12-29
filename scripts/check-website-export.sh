#!/usr/bin/env bash
# Guard the static site export in apps/website/dist. `bun run website:build` runs this right
# after `astro build`, so it always checks a fresh export; `bun run website:check-export`
# re-runs it on the last build without rebuilding.
# Check the marketing site's HTML, sitemap, social cards, public routes,
# press download and internal links. Retired guide tools must stay out of the export.
# Usage: scripts/check-website-export.sh
# WEBSITE_OUT_DIR overrides the export directory (default apps/website/dist); no other environment variables.
# Fails when apps/website/dist is missing rather than passing silently.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
out="${WEBSITE_OUT_DIR:-$root/apps/website/dist}"

if [ ! -d "$out" ]; then
  echo "No export at $out; run 'bun run website:build' first." >&2
  exit 1
fi

pages="$(find "$out" -name '*.html' -not -path '*/_astro/*' | sort)"
if [ -z "$pages" ]; then
  echo "No HTML pages found under $out." >&2
  exit 1
fi

status=0
count=0
while IFS= read -r page; do
  count=$((count + 1))
  rel="${page#"$out"/}"
  if grep -q '/_next/image' "$page"; then
    echo "FAIL  $rel references /_next/image (the static export has no image optimiser)" >&2
    status=1
  fi
  if ! grep -q 'id="main-content"' "$page"; then
    echo "FAIL  $rel has no #main-content skip-link target" >&2
    status=1
  fi
  if ! grep -q '<meta name="referrer" content="strict-origin-when-cross-origin"' "$page"; then
    echo "FAIL  $rel has no strict-origin-when-cross-origin referrer policy" >&2
    status=1
  fi
  # GitHub Pages cannot send headers, so the root layout writes the policy as a meta tag (apps/website/src/lib/csp.ts).
  if ! grep -q '<meta http-equiv="Content-Security-Policy" content="default-src ' "$page"; then
    echo "FAIL  $rel has no Content-Security-Policy meta tag" >&2
    status=1
  fi
  # grep exits 1 when a page has none; under pipefail that ended the whole script with no FAIL line
  # (Codex review finding M3), so the count is taken even then.
  robots="$( (grep -oE '<meta name="(robots|googlebot)"' "$page" || true) | wc -l | tr -d ' ')"
  # Every page gets one: the root layout's index/follow, or the layout's noindex on the 404 page.
  if [ "$robots" -eq 0 ]; then
    echo "FAIL  $rel has no robots meta tag (the root layout gives every page one)" >&2
    status=1
  elif [ "$robots" -gt 1 ]; then
    echo "FAIL  $rel has $robots robots meta tags (expected at most one)" >&2
    status=1
  fi
  if grep -qi '\.ttf' "$page"; then
    echo "FAIL  $rel references a .ttf font (fonts ship as WOFF2)" >&2
    status=1
  fi
done <<< "$pages"

# Crawl files (apps/website/src/pages/robots.txt.ts and sitemap.xml.ts): robots.txt advertises the sitemap, and
# every reference URL in the sitemap carries its Git date (the landing page has none by design).
if ! grep -q '^Sitemap: https://' "$out/robots.txt" 2>/dev/null; then
  echo "FAIL  robots.txt is missing or has no Sitemap line" >&2
  status=1
fi
if [ ! -f "$out/sitemap.xml" ]; then
  echo "FAIL  sitemap.xml is missing" >&2
  status=1
fi

# Check each stylesheet directly. With xargs and pipefail, a grep batch with no matches
# could hide a forbidden font in a different batch, as could an early exit by grep -q.
if ! python3 -I - "$out" <<'PY'
import json, pathlib, re, sys
from urllib.parse import urlsplit
from xml.etree import ElementTree
out = pathlib.Path(sys.argv[1])
failed = False
for stylesheet in sorted(out.rglob('*.css')):
    if b'.ttf' in stylesheet.read_bytes().lower():
        print(f'FAIL  {stylesheet.relative_to(out)} references a .ttf font (fonts ship as WOFF2)', file=sys.stderr)
        failed = True
        break

# Indexable pages share their canonical URL with the sitemap and social metadata.
sitemap = ElementTree.parse(out / 'sitemap.xml')
sitemap_urls = [item.text for item in sitemap.findall('.//{http://www.sitemaps.org/schemas/sitemap/0.9}loc')]
canonical_urls = set()
titles = set()
descriptions = set()
for page in sorted(out.rglob('*.html')):
    rel = page.relative_to(out).as_posix()
    if rel.startswith('_astro/'):
        continue
    html = page.read_text()
    blocks = re.findall(r'<script type="application/ld\+json">(.*?)</script>', html, re.S)
    expected = 0 if rel == '404.html' else 1
    if len(blocks) != expected:
        print(f'FAIL  {rel} has {len(blocks)} JSON-LD blocks (expected {expected})', file=sys.stderr)
        failed = True
    canonical = re.search(r'<link rel="canonical" href="([^"]+)">', html)
    if expected:
        route = '/' + rel.removesuffix('index.html')
        og_url = re.search(r'<meta property="og:url" content="([^"]+)">', html)
        if (not canonical or urlsplit(canonical[1]).path != route
                or canonical[1] in canonical_urls or not og_url or og_url[1] != canonical[1]):
            print(f'FAIL  {rel} has missing, duplicate or mismatched canonical and social URLs', file=sys.stderr)
            failed = True
        else:
            canonical_urls.add(canonical[1])
        for pattern, seen in [(r'<title>([^<]+)</title>', titles),
                              (r'<meta name="description" content="([^"]+)">', descriptions)]:
            value = re.search(pattern, html)
            if not value or value[1] in seen:
                print(f'FAIL  {rel} has missing or duplicate search metadata', file=sys.stderr)
                failed = True
            else:
                seen.add(value[1])
    elif canonical:
        print(f'FAIL  {rel} has a canonical URL despite being the noindex fallback', file=sys.stderr)
        failed = True

    for block in blocks:
        try:
            data = json.loads(block)
            if rel != 'index.html' and canonical:
                crumbs = data.get('itemListElement', [])
                if not crumbs or crumbs[-1].get('item') != canonical[1]:
                    print(f'FAIL  {rel} breadcrumb does not end at its canonical URL', file=sys.stderr)
                    failed = True
        except ValueError as error:
            print(f'FAIL  {rel} has a JSON-LD block that is not valid JSON: {error}', file=sys.stderr)
            failed = True

    # The current notes and each historical milestone must ship in separate HTML documents.
    if rel.startswith('changelog/'):
        versions = re.findall(r'<h2\b[^>]*>(\d+\.\d+\.\d+) - ', html)
        archive = re.fullmatch(r'changelog/(\d+\.\d+\.\d+)/index\.html', rel)
        expected_versions = [archive[1]] if archive else []
        has_current_notes = 'id="next-version-in-development"' in html
        if versions != expected_versions or has_current_notes != (rel == 'changelog/index.html'):
            print(f'FAIL  {rel} mixes current and historical changelog entries', file=sys.stderr)
            failed = True
if set(sitemap_urls) != canonical_urls or len(sitemap_urls) != len(canonical_urls):
    print('FAIL  sitemap entries do not match the unique exported canonical URLs', file=sys.stderr)
    failed = True
sys.exit(1 if failed else 0)
PY
then
  status=1
fi

# These pages and fragments are linked by existing game builds, packaged readmes and the site.
for page in play changelog credits creators legal terms privacy; do
  file="$out/$page/index.html"
  if [ ! -s "$file" ]; then
    echo "FAIL  /$page/ is missing" >&2
    status=1
    continue
  fi
  if ! grep -q '<meta property="og:type" content="article"' "$file" ||
    ! grep -qE '<meta property="og:title" content="[^"]+ \| WOLF//OVERRIDE"' "$file"; then
    echo "FAIL  /$page/ has no article card with the game name" >&2
    status=1
  fi
  if ! grep -qF "/$page/</loc>" "$out/sitemap.xml"; then
    echo "FAIL  /$page/ is missing from the sitemap" >&2
    status=1
  fi
done
for target in play:downloads play:controls play:delete-a-save credits:art-in-the-playable-opening credits:sound-recordings credits:research-references credits:tools-used-in-the-earlier-prototype-and-website; do
  if ! grep -q "id=\"${target#*:}\"" "$out/${target%:*}/index.html"; then
    echo "FAIL  /${target%:*}/#${target#*:} is missing" >&2
    status=1
  fi
done
if ! grep -q '<meta name="robots" content="noindex, follow"' "$out/404.html"; then
  echo "FAIL  fallback page should carry noindex" >&2
  status=1
fi
for route in / /press/; do
  if ! grep -qF "$route</loc>" "$out/sitemap.xml" || [ ! -s "$out${route}index.html" ]; then
    echo "FAIL  $route is missing from the site or sitemap" >&2
    status=1
  fi
done
for retired in docs design-system api/search.json llms.txt llms-full.txt llms.mdx _redirects; do
  if [ -e "$out/$retired" ]; then
    echo "FAIL  retired documentation route still exported: /$retired" >&2
    status=1
  fi
done

# The press kit zip is git-ignored and built by apps/website/scripts/build-press-kit.ts as part of the
# docs build, so the export must contain it or its brand download link works.
if [ ! -s "$out/press/wolf-override-press-kit.zip" ]; then
  echo "FAIL  press/wolf-override-press-kit.zip is missing from the export (the docs build script makes it)" >&2
  status=1
fi

# Run the checker against planted failures too, so a broken checker cannot silently pass CI.
python3 -I "$root/scripts/check-website-links.py" --self-test || status=1
python3 -I "$root/scripts/check-website-links.py" "$out" || status=1

if [ "$status" -eq 0 ]; then
  echo "pass  $count exported pages, clean player routes and anchors, retired guide routes, sitemap, social cards and press kit"
fi
exit "$status"
