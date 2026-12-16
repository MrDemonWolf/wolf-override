import type { MDXComponents } from 'mdx/types';
import { primaryButton, textLink } from '@/components/landing-classes';
import { Callout, Details, Summary } from '@/components/page-components';
import { CurrentVersion } from '@/components/current-version';
import { AiDisclosure, CreditLine } from '@/components/approved-copy';

/** Wrap wide reference tables in a keyboard-scrollable region on phones. */
export function getMDXComponents(): MDXComponents {
  return {
    a: (props) => <a {...props} className={textLink} />,
    table: (props) => (
      <div role="region" aria-label="Reference table" tabIndex={0} className="my-5 max-w-full overflow-x-auto rounded-card border border-line">
        <table {...props} className="w-full border-collapse text-left text-sm has-[tr>th:nth-child(4)]:min-w-[28rem] [&_td]:border-t [&_td]:border-line [&_td]:px-4 [&_td]:py-2.5 [&_th]:bg-surface [&_th]:px-4 [&_th]:py-3 [&_th]:text-text" />
      </div>
    ),
    DownloadLink: ({ href, children }) => <a href={href} className={primaryButton}>{children}</a>,
    AiDisclosure,
    CreditLine,
    Callout,
    CurrentVersion,
    Details,
    Summary,
  };
}
