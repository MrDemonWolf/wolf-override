import type { ReactNode } from 'react';
import type { MDXComponents } from 'mdx/types';
import { textLink } from '@/components/landing-classes';
import { Callout, Details, Summary } from '@/components/page-components';
import { CurrentVersion } from '@/components/current-version';
import { AiDisclosure, CreditLine } from '@/components/approved-copy';

/** Wrap wide reference tables in a keyboard-scrollable region on phones. */
export function getMDXComponents(changelogVersion = 'next'): MDXComponents {
  return {
    a: (props) => <a {...props} className={textLink} />,
    table: (props) => (
      <div role="region" aria-label="Reference table" tabIndex={0} className="my-5 max-w-full overflow-x-auto rounded-card border border-line">
        <table {...props} className="w-full border-collapse text-left text-sm has-[tr>th:nth-child(4)]:min-w-[28rem] [&_td]:border-t [&_td]:border-line [&_td]:px-4 [&_td]:py-2.5 [&_th]:bg-surface [&_th]:px-4 [&_th]:py-3 [&_th]:text-text" />
      </div>
    ),
    AiDisclosure,
    CreditLine,
    ChangelogEntry: ({ version, children }: { version: string; children?: ReactNode }) =>
      version === changelogVersion ? <>{children}</> : null,
    Callout,
    CurrentVersion,
    Details,
    Summary,
  };
}
