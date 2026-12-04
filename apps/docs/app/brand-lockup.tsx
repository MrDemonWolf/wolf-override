import Link from 'next/link';

/** Shared mascot and title link. The guide may render it on either theme. */
export default function BrandLockup({
  className = '',
  themed = false,
  prefetch,
}: {
  className?: string;
  themed?: boolean;
  prefetch?: boolean;
}) {
  return (
    <Link href="/" aria-label="WOLF//OVERRIDE home" prefetch={prefetch}
      className={`inline-flex flex-none items-center gap-2 ${className}`}>
      <img src="/art/wolf-override-mascot.webp" alt="" width="128" height="128"
        className="size-10 rounded-control bg-[#091533] phone-xs:size-8" />
      <span className={`font-heading text-sm font-extrabold tracking-tight phone-xs:text-xs ${themed ? 'text-fd-foreground' : 'text-text'}`}>
        WOLF<span className={themed ? 'text-fd-primary' : 'text-accent'}>//</span>OVERRIDE
      </span>
    </Link>
  );
}
