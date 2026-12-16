import { aiDisclosure, creatorCredit, creditLine } from '@/lib/press-kit';

/** Keep the credits page's disclosure identical to the press kit. */
export function AiDisclosure() {
  return <p>{aiDisclosure}</p>;
}

/** Paste-ready credit for a gameplay video or article. */
export function CreditLine() {
  return <blockquote><p>{creditLine} {creatorCredit}</p></blockquote>;
}
