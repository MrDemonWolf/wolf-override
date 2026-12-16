import { gameName, studioName } from '@/lib/brand';
import { socialCover, publisherProfiles, publisherUrl, repoUrl, siteDescription, siteUrl } from '@/lib/seo';

/*
 * schema.org JSON-LD for search engines (Google structured-data guides, checked 2026-10-16).
 * Only facts the site already states go in: no offers, prices, ratings or reviews until they are
 * real (inventing them breaks Google's spam policy), and `sameAs` lists only profile links
 * Nathanial Henniges has confirmed. Google shows no rich result for a VideoGame without ratings,
 * so the game entry is for entity understanding, not a search feature.
 */

type JsonLdObject = Record<string, unknown>;

/** Stable node ids, so the home page's entries can point at each other inside one @graph. */
const ids = {
  website: `${siteUrl}/#website`,
  organization: `${siteUrl}/#organization`,
  game: `${siteUrl}/#game`,
  author: `${siteUrl}/#nathanial-henniges`,
};

/**
 * The landing page's graph: WebSite (the site name Google shows in results; home page only),
 * Organization (the publisher) and VideoGame (the game itself), with the author as a Person.
 */
export function homeStructuredData(): JsonLdObject {
  return {
    '@context': 'https://schema.org',
    '@graph': [
      {
        '@type': 'WebSite',
        '@id': ids.website,
        name: gameName.name,
        // The former spelling and the two words people type into search (lib/brand.ts).
        alternateName: gameName.alternateNames,
        url: `${siteUrl}/`,
        inLanguage: 'en',
        publisher: { '@id': ids.organization },
      },
      {
        '@type': 'Organization',
        '@id': ids.organization,
        name: studioName,
        url: publisherUrl,
        sameAs: publisherProfiles,
      },
      {
        '@type': 'Person',
        '@id': ids.author,
        name: 'Nathanial Henniges',
        url: 'https://mrdemonwolf.com',
      },
      {
        '@type': 'VideoGame',
        '@id': ids.game,
        name: gameName.name,
        alternateName: gameName.alternateNames,
        description: siteDescription,
        url: `${siteUrl}/`,
        image: `${siteUrl}${socialCover}`,
        inLanguage: 'en',
        author: { '@id': ids.author },
        creator: { '@id': ids.author },
        publisher: { '@id': ids.organization },
        // The public source repository, available from the site footer.
        sameAs: [repoUrl],
      },
    ],
  };
}

/** Connect a public player or reference page directly to the game homepage. */
export function breadcrumbStructuredData(title: string, pageUrl: string): JsonLdObject {
  return {
    '@context': 'https://schema.org',
    '@type': 'BreadcrumbList',
    itemListElement: [
      { '@type': 'ListItem', position: 1, name: 'Home', item: `${siteUrl}/` },
      { '@type': 'ListItem', position: 2, name: title, item: `${siteUrl}${pageUrl}/` },
    ],
  };
}

/**
 * Renders one JSON-LD block. `<` is escaped so page text can never close the script tag
 * (the pattern in Next's JSON-LD guide); JSON parsers read `<` back as `<`.
 */
export function JsonLd({ data }: { data: JsonLdObject }) {
  return (
    <script
      type="application/ld+json"
      dangerouslySetInnerHTML={{ __html: JSON.stringify(data).replace(/</g, '\\u003c') }}
    />
  );
}
