import { asMarkdown } from 'fumadocs-core/server';
import { aiDisclosure, creatorCredit, creditLine } from '@/lib/press-kit';

/*
 * Approved wording for MDX pages, registered in mdx-components.tsx. The words come from
 * lib/press-kit.ts, their one home on the site, so a page never carries its own copy. Server
 * components: no client JavaScript. In the Markdown copies (llms.txt, llms-full.txt, each page's
 * .md; see lib/source.ts) asMarkdown() is true and each returns plain Markdown, so those copies
 * carry the text instead of a bare component tag.
 */

/** The approved AI disclosure as one paragraph (`<AiDisclosure />`). */
export function AiDisclosure() {
  if (asMarkdown()) return `${aiDisclosure}\n\n`;
  return <p>{aiDisclosure}</p>;
}

/**
 * The paste-ready credit for a video or article (`<CreditLine />`): the credit line and the creator
 * credit, the same two lines the press kit's COPY.txt and the design-system page give, as a quote.
 */
export function CreditLine() {
  // creditLine ends with the studio's "Inc.", which also ends its sentence.
  const text = `${creditLine} ${creatorCredit}`;
  if (asMarkdown()) return `> ${text}\n\n`;
  return (
    <blockquote>
      <p>{text}</p>
    </blockquote>
  );
}
