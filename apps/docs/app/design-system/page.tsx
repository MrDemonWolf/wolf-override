import { statSync } from 'node:fs';
import path from 'node:path';
import type { ReactNode } from 'react';
import Link from 'next/link';
import SiteHeader from '../site-header';
import SiteFooter from '../site-footer';
import FollowLinks from '../follow-links';
import { bulletList, card, chipLink, inlineLink, landingRoot, landingWidth, primaryButton, sectionCopy, textLink } from '../landing-classes';
import { contrastRatio, resolveBrandColors } from '@/lib/brand-colors';
import {
  aiDisclosure,
  assetTerms,
  creatorCredit,
  creditLine,
  designSystemPath,
  gameName,
  logoColourways,
  logoLightCyan,
  logoLayouts,
  logoPath,
  gameplay,
  stillPath,
  downloadUrl,
  pressContact,
  pressFiles,
  pressKitPath,
  pressTextFiles,
  studioDescription,
  studioName,
} from '@/lib/press-kit';
import { categoryCover, creatorThumbnail, creatorThumbnailAlt, gameArtwork, gameHook, pageMetadata, repoUrl, siteUrl, socialCover } from '@/lib/seo';

/*
 * /design-system/: the public brand guide and press kit. Every word of copy, every file and every
 * licence rule comes from lib/press-kit.ts, the same module scripts/build-press-kit.ts writes the zip
 * from; the colour swatches are read from app/global.css (lib/brand-colors.ts). The page itself only
 * lays them out. Dark only, like the landing page, because the brand's home ground is the game's navy.
 */

export const metadata = pageMetadata(
  'Press kit and brand guide',
  `Logos, colours, fonts, approved copy and one press kit download for ${gameName.name}, the game project by ${studioName}, and how to use them.`,
  designSystemPath,
);

/** The page's sections, in order: the on-page navigation and each section's id and heading. */
const sections = [
  ['name', 'Name'],
  ['logo', 'Logo'],
  ['colours', 'Colours'],
  ['type', 'Type'],
  ['interface', 'Game screens'],
  ['imagery', 'Creator art'],
  ['download', 'Asset pack'],
  ['contact', 'Press contact'],
] as const;

type SectionId = (typeof sections)[number][0];

/**
 * A file's size on disk in KB or MB, read when the site is built (paths are relative to apps/docs).
 * For a single download, pass the file the link serves: for an `href` file that is its public/ copy,
 * not the zipped source.
 */
function sizeOf(source: string): string {
  const bytes = statSync(path.join(process.cwd(), source)).size;
  return bytes >= 1048576 ? `${(bytes / 1048576).toFixed(1)} MB` : `${Math.max(1, Math.round(bytes / 1024))} KB`;
}

// The file list's groups, by the zip folder each file sits in.
const fileGroups = [
  ['art/', 'Cover and key art'],
  ['screenshots/', 'Gameplay screenshots'],
  ['creator/', 'Creator thumbnail'],
  ['logo/svg/', 'Logo and wolf mark, SVG (any size)'],
  ['logo/png/', 'Logo and wolf mark, PNG'],
] as const;

// Tile ground per colourway: navy for the dark and white versions, near-white for the light and navy ones.
const groundFor = (colourway: string) => (colourway === 'for-dark-bg' || colourway === 'mono-white' ? 'bg-panel' : 'bg-[#f4f9fd]');

const sectionBox = `${landingWidth} border-t border-t-line py-16 phone:py-12`;
const subHeading = 'mt-10 mb-3 font-heading text-[1.15rem] font-bold';

/** Direct section links share the heading as a keyboard focus destination. */
function Section({ id, title, intro, children }: { id: SectionId; title: string; intro: string; children: ReactNode }) {
  return (
    <section id={id} className={sectionBox} aria-labelledby={`${id}-title`}>
      <h2 id={`${id}-title`} tabIndex={-1} className="mb-3 font-heading text-title font-bold">{title}</h2>
      <p className={`${sectionCopy} text-lead`}>{intro}</p>
      {children}
    </section>
  );
}

/** A block of approved copy with a label and a character count, so it can be pasted into a length-limited field. */
function CopyBlock({ label, paragraphs }: { label: string; paragraphs: readonly string[] }) {
  const length = paragraphs.join('\n\n').length;
  return (
    <figure className={`${card} p-5`}>
      <figcaption className="mb-3 flex flex-wrap justify-between gap-2 text-caption text-muted">
        <strong className="text-text">{label}</strong>
        <span>{length} characters</span>
      </figcaption>
      {paragraphs.map((paragraph) => (
        <p key={paragraph} className="mb-3 leading-[1.7] last:mb-0">{paragraph}</p>
      ))}
    </figure>
  );
}

/** Replace long public URLs in the offline terms with named guide links on the page. */
function UsageTerm({ text }: { text: string }) {
  for (const [url, label] of [['/docs/creators/', 'creator permissions'], ['/docs/credits/', 'credits']]) {
    const [before, after] = text.split(siteUrl + url);
    if (after !== undefined) return <li>{before}<Link className={textLink} href={url}>{label}</Link>{after}</li>;
  }
  return <li>{text}</li>;
}

/** One "don't" example: the real logo file with a misuse applied, and what it shows. */
function DontTile({ label, children, ground = 'bg-panel' }: { label: string; children: ReactNode; ground?: string }) {
  return (
    <figure className={`${card} overflow-hidden`}>
      <div className={`flex h-32 items-center justify-center overflow-hidden p-4 ${ground}`} aria-hidden="true">{children}</div>
      <figcaption className="flex items-start gap-2 px-4 py-3 text-caption">
        <span className="font-heading font-bold text-[#ff8c8c]">Don&apos;t</span>
        <span className="text-muted">{label}</span>
      </figcaption>
    </figure>
  );
}

/** Show the actual ZIP size before a reader starts a download. */
function DownloadButton() {
  return (
    <a
      href={pressKitPath}
      download
      className={`${primaryButton} flex-wrap gap-y-1`}
    >
      Download press kit
      <span className="font-sans text-caption font-normal">ZIP · {sizeOf(`public${pressKitPath}`)}</span>
    </a>
  );
}

export default function DesignSystemPage() {
  const colours = resolveBrandColors();
  // The bright cyan's contrast on white, for the note on why light grounds use the deep cyan, and the
  // logo-only cyan's, for the note on why it is never used for text.
  const cyanOnWhite = contrastRatio(colours.find((colour) => colour.token === 'color-accent')!.hex, '#ffffff').toFixed(1);
  const logoCyanOnWhite = contrastRatio(logoLightCyan, '#ffffff').toFixed(1);
  return (
    // data-landing keeps the root dark, as on the landing page; landingRoot clears the sticky header for the section links.
    <div data-landing="" className={landingRoot}>
      <SiteHeader linkBase="/" />
      <main id="design-system-main">
        <section className={`${landingWidth} pt-12 pb-8 lg:pt-16 phone:pt-8`} aria-labelledby="main-content">
          <div className="grid items-center gap-10 md:grid-cols-[minmax(0,1fr)_min(32%,14rem)] lg:grid-cols-[minmax(0,1fr)_min(32%,18rem)]">
            <div>
              <p className="hud-label mb-3 max-w-full text-[min(.875rem,5vw)]">{gameName.name}</p>
              <h1 id="main-content" tabIndex={-1} className="mb-5 font-heading text-headline font-bold tracking-tight">
                Press kit &amp; brand guide
              </h1>
              <p className={`${sectionCopy} text-lead`}>Get the game artwork, logo files and screenshots for your article, stream or video.</p>
              <div className="flex flex-wrap items-center gap-x-6 gap-y-2">
                <DownloadButton />
                <a className={inlineLink} href="#download">Browse files <span aria-hidden="true">↓</span></a>
              </div>
              <p className="mt-3 text-sm leading-relaxed text-muted">Please credit &ldquo;{creditLine}&rdquo; <a className={textLink} href="#terms">Usage terms</a></p>
            </div>
            <a id="category-cover" className="flex flex-wrap items-center gap-5 md:block" href={categoryCover} download>
              <img src={categoryCover} alt={`${gameName.name} portrait cover`} width={1200} height={1600} className="h-auto w-28 rounded-control ring-1 ring-white/15 md:w-full" />
              <span className="mt-2 block min-w-0 text-sm leading-relaxed text-muted"><span className={textLink}>Download cover</span><br />JPEG · 1200 × 1600</span>
            </a>
          </div>
          <nav aria-label="On this page" className="mt-10 flex flex-wrap gap-x-5 gap-y-1 phone:mt-6">
            {sections.map(([id, title]) => (
              <a key={id} href={`#${id}`} className="inline-flex min-h-11 items-center border-b border-transparent font-heading text-sm font-semibold text-muted hover-always:border-signal hover-always:text-signal">
                {title}
              </a>
            ))}
          </nav>
        </section>

        <Section id="name" title="Name" intro={`Write ${gameName.name} with two forward slashes and no spaces.`}>
          <div className="grid grid-cols-2 gap-6 phone:grid-cols-1">
            <div className={`${card} p-6`}>
              <h3 className="mb-3 font-heading font-bold text-accent">Do</h3>
              <ul className={bulletList}>
                <li><strong className="text-text">{gameName.name}</strong> in the logo, headlines and anywhere capitals work.</li>
                <li><strong className="text-text">{gameName.titleCase}</strong> in running text where all capitals are not allowed.</li>
                <li>Credit the studio: <strong className="text-text">{creditLine}</strong></li>
              </ul>
            </div>
            <div className={`${card} p-6`}>
              <h3 className="mb-3 font-heading font-bold text-[#ff8c8c]">Don&apos;t</h3>
              <ul className={bulletList}>
                <li><strong className="text-text">{gameName.former}</strong>: the old spelling, used before November 29, 2026.</li>
                <li>WolfOverride, Wolf-Override or W.O.: one word, a hyphen or initials.</li>
                <li>Calling it released: it is in development, with no release date.</li>
              </ul>
            </div>
          </div>
          <h3 className={subHeading}>Approved copy</h3>
          <p className={sectionCopy}>Use these lines in your article or video description.</p>
          <div className="grid gap-4">
            <CopyBlock label="About the game" paragraphs={[gameHook]} />
            <CopyBlock label="About the studio" paragraphs={[studioDescription]} />
            <CopyBlock label="Credit line" paragraphs={[creditLine, creatorCredit]} />
          </div>
        </Section>

        <Section id="logo" title="Logo" intro="Choose a layout and a background. Use SVG for printing or scaling, and PNG for apps that need an image.">
          {logoLayouts.map((layout) => (
            <div key={layout.id} className="mt-8 first-of-type:mt-2">
              <h3 className="mb-1 font-heading text-[1.15rem] font-bold">{layout.title}</h3>
              <p className="mb-4 leading-[1.6] text-muted">{layout.use}</p>
              <div className="grid grid-cols-[repeat(auto-fit,minmax(min(100%,9.5rem),1fr))] gap-4 md:grid-cols-4 compact:grid-cols-2">
                {logoColourways.map((colourway) => (
                  <figure key={colourway.id} className={`${card} flex min-w-0 flex-col overflow-hidden`}>
                    <div className={`flex h-36 items-center justify-center p-5 phone:h-28 phone:p-3 ${groundFor(colourway.id)}`}>
                      <img src={logoPath(layout.id, colourway.id)} alt="" className="h-auto max-h-full w-auto max-w-full object-contain" loading="lazy" decoding="async" />
                    </div>
                    <figcaption className="flex flex-1 flex-col px-4 pt-4 pb-2 text-sm phone:px-3">
                      <strong className="text-text">{colourway.title}</strong>
                      <span className="mt-1 mb-2 text-muted">{layout.id === 'mark' && 'markNote' in colourway ? colourway.markNote : colourway.note}</span>
                      <span className="mt-auto flex flex-wrap gap-x-4">
                        {(['svg', 'png'] as const).map((format) => (
                          <a key={format} download href={logoPath(layout.id, colourway.id, format)}
                            aria-label={`Download ${layout.title}, ${colourway.title}, ${format.toUpperCase()}`}
                            className={`${inlineLink} min-w-11 font-semibold`}>{format.toUpperCase()}</a>
                        ))}
                      </span>
                    </figcaption>
                  </figure>
                ))}
              </div>
            </div>
          ))}
          <h3 className={subHeading}>Clear space and size</h3>
          <ul className={`${bulletList} max-w-[62ch]`}>
            <li>Leave at least a quarter of a letter’s height clear on each side of the logo.</li>
            <li><strong className="text-text">Don&apos;t crop</strong> into that margin or put text or other logos inside it.</li>
            <li>Use the wolf mark alone when there’s too little room for the full title.</li>
            <li><strong className="text-text">Busy pictures:</strong> use a one-colour version, or put the logo on a calm, dark part of the picture.</li>
          </ul>
          <h3 className={subHeading}>Don&apos;t change the logo</h3>
          <p className={sectionCopy}>Each example below is the real logo file with one mistake applied.</p>
          <div className="grid grid-cols-3 gap-4 compact:grid-cols-2 phone:grid-cols-1">
            <DontTile label="Stretch or squash it.">
              <img src={logoPath('stacked', 'for-dark-bg')} alt="" className="h-16 w-56 max-w-full object-fill" />
            </DontTile>
            <DontTile label="Recolour it or swap its colours.">
              <img src={logoPath('stacked', 'for-dark-bg')} alt="" className="h-20 w-auto hue-rotate-[150deg] saturate-200" />
            </DontTile>
            <DontTile label="Add glows, shadows, outlines or other effects.">
              <img src={logoPath('stacked', 'for-dark-bg')} alt="" className="h-20 w-auto drop-shadow-[0_0_10px_#ff4fd8]" />
            </DontTile>
            <DontTile label="Rotate or tilt it.">
              <img src={logoPath('stacked', 'for-dark-bg')} alt="" className="h-20 w-auto -rotate-12" />
            </DontTile>
            <DontTile label="Put the colour version on busy art." ground="bg-linear-to-r from-blue-800 via-amber-500 to-red-600">
              <img src={logoPath('stacked', 'for-light-bg')} alt="" className="h-20 w-auto" />
            </DontTile>
            <DontTile label="Redraw the mark or retype the name in another font.">
              <span className="flex min-w-0 items-center gap-3">
                <img src={logoPath('mark', 'for-dark-bg')} alt="" className="h-14 w-auto" />
                <span className="min-w-0 font-serif text-[min(1.6rem,28px)] italic">{gameName.former}</span>
              </span>
            </DontTile>
          </div>
        </Section>

        <Section id="colours" title="Colours" intro="Deep navy grounds, white text, bright cyan accents. On white, use the deep cyan.">
          <ul className="grid grid-cols-[repeat(auto-fit,minmax(min(100%,9.5rem),1fr))] gap-4 md:grid-cols-4 compact:grid-cols-2">
            {colours.map((colour) => (
              <li key={colour.token} className={`${card} overflow-hidden`}>
                {/* The swatch shows the pair its contrast is measured on: the colour as a ground with Text on it, or as text on its ground. */}
                <div
                  className="flex h-24 items-end p-3 font-heading text-[1.4rem] font-bold"
                  style={colour.against === 'color-text' ? { background: colour.hex, color: colour.againstHex } : { background: colour.againstHex, color: colour.hex }}
                  aria-hidden="true"
                >
                  Aa
                </div>
                <div className="px-4 py-3 text-caption">
                  <strong className="block text-[.95rem] text-text">{colour.name}</strong>
                  <code className="font-mono text-accent">{colour.hex.toUpperCase()}</code>
                  <span className="mt-1 block text-muted">{colour.use}</span>
                  <span className="mt-1 block text-muted">
                    {colour.contrast}:1 {colour.against === 'color-text' ? 'with Text on it' : `on ${colour.againstName}`}
                    {colour.contrast >= 7 ? ' · AAA' : colour.contrast >= 4.5 ? ' · AA' : ' · large text only'}
                  </span>
                </div>
              </li>
            ))}
          </ul>
          <ul className={`${bulletList} mt-6 max-w-[62ch]`}>
            <li><strong className="text-text">Contrast</strong> is the WCAG ratio, worked out from the site&apos;s own colours when this page is built. AA needs 4.5:1 for body text; AAA needs 7:1.</li>
            <li><strong className="text-text">Cyan is an accent,</strong> not a background for long text.</li>
            <li><strong className="text-text">On white,</strong> the bright cyan is too faint ({cyanOnWhite}:1). Use the deep cyan, or the logo made for light backgrounds.</li>
            <li>
              <strong className="text-text">Logo cyan <code className="font-mono text-accent">{logoLightCyan.toUpperCase()}</code></strong> colours the slashes and the wolf’s eye on light backgrounds. Keep it out of body text ({logoCyanOnWhite}:1 on white).
            </li>
          </ul>
        </Section>

        <Section id="type" title="Type" intro="Montserrat for headings, Roboto for text. Both are free under the SIL Open Font License.">
          <div className="grid grid-cols-2 gap-6 phone:grid-cols-1">
            <div className={`${card} p-6`}>
              <p className="hud-label mb-3 text-muted">Headings · Montserrat Bold</p>
              <p className="mb-3 font-heading text-[clamp(1rem,5vw,2.2rem)] [overflow-wrap:anywhere] leading-[1.1] font-bold tracking-[-.03em]">{gameName.name}</p>
              <p className="leading-[1.6] text-muted">Bold (700) for headings, Semibold (600) for small labels in capitals. The logo uses its own outlines; don&apos;t retype it.</p>
              <a className={inlineLink} href="https://fonts.google.com/specimen/Montserrat">Get Montserrat <span aria-hidden="true">↗</span></a>
            </div>
            <div className={`${card} p-6`}>
              <p className="hud-label mb-3 text-muted">Text · Roboto Regular</p>
              <p className="mb-3 text-[1.05rem] leading-[1.7]">{creatorCredit}</p>
              <p className="leading-[1.6] text-muted">Regular (400) for body text, Bold (700) for emphasis. Line height about 1.6 to 1.8.</p>
              <a className={inlineLink} href="https://fonts.google.com/specimen/Roboto">Get Roboto <span aria-hidden="true">↗</span></a>
            </div>
          </div>
          <p className={`${sectionCopy} mt-6`}>
            Licence: <a className={textLink} href="https://openfontlicense.org/">SIL Open Font License 1.1</a>. The licence texts ship beside the fonts in the{' '}
            <a className={textLink} href={`${repoUrl}/tree/main/apps/docs/app/fonts`}>source repository</a>.
          </p>
        </Section>

        <Section id="interface" title="Game screens" intro="Download any of these four frames from the playable opening at 1920 × 1080.">
          <div className="mb-8 grid grid-cols-2 gap-6 phone:grid-cols-1">
            {gameplay.map(({ file, title, alt }) => (
              <a key={file} href={stillPath(file)} download className="group">
                <img src={stillPath(file)} alt={alt} width={1920} height={1080} className="h-auto w-full rounded-control" loading="lazy" decoding="async" />
                <span className="flex min-h-11 items-center justify-between gap-3 text-muted group-hover:text-accent">
                  <span>{title}</span><span className={textLink}>JPEG ↓</span>
                </span>
              </a>
            ))}
          </div>
          <h3 className={subHeading}>Display settings</h3>
          <img src="/press/workshop-settings.webp" alt="The Display tab beside the workbench shows the frame limit, low power mode and a caption preview." width={1280} height={720} className="mb-5 h-auto w-full max-w-3xl rounded-control" loading="lazy" decoding="async" />
          {/* One home per fact: the menu rules (theme styles, row sizes, Back and focus behaviour) are
              in the game's interface guide, which changes with the code; this page only links to it. */}
          <p className={sectionCopy}>Building a menu for the game? Follow the <a className={textLink} href={`${repoUrl}/blob/main/apps/game/ui/README.md`}>game interface guide</a>.</p>
        </Section>

        <Section id="imagery" title="Creator art" intro="Use the finished image for a stream or video. The editable version has space for an episode title.">
          <div className="mb-5 flex flex-wrap gap-3">
            <a className={chipLink} href={categoryCover} download>Portrait cover</a>
            <a className={chipLink} href={socialCover} download>Link preview</a>
            <a className={chipLink} href={gameArtwork} download>Artwork without text</a>
          </div>
          <img src={creatorThumbnail} alt={creatorThumbnailAlt} width={1280} height={720} className="mb-5 h-auto w-full max-w-3xl rounded-control" loading="lazy" decoding="async" />
          <p className={sectionCopy}>Download the <a className={textLink} href={creatorThumbnail} download>1280 × 720 JPEG</a> or the <a className={textLink} href="/press/rescue-crew-thumbnail.svg" download>editable SVG</a>. Keep the artwork and logo on their own layers. Add a short episode title below the logo and check it at thumbnail size.</p>
          <p className={sectionCopy}>Credit the image in your video description or stream panel. For gameplay footage and monetization, see the <a className={textLink} href="/docs/creators/">creator permissions</a>.</p>
          <p className={sectionCopy}>{creditLine}</p>
          <h3 className={subHeading}>AI disclosure</h3>
          {/* The approved text (lib/press-kit.ts aiDisclosure); press may quote it as it is, as stores will. */}
          <p className={sectionCopy}>{aiDisclosure}</p>
        </Section>

        <Section id="download" title="Asset pack" intro="Get the full kit or choose individual files by format.">
          <DownloadButton />
          <h3 className={subHeading}>Inside the ZIP</h3>
          <div className="grid gap-3">
            <section className={`${card} p-6`} aria-labelledby="text-files-title">
              <h4 id="text-files-title" className="mb-3 font-heading font-bold">Text files</h4>
              <ul className={bulletList}>
                {pressTextFiles.map((file) => (
                  <li key={file.zipPath}><code className="font-mono text-text">{file.zipPath}</code>: {file.title.toLowerCase()}</li>
                ))}
              </ul>
            </section>
            {fileGroups.map(([folder, title]) => (
              <details key={folder} className={`${card} px-5`}>
                <summary className="cursor-pointer py-4 font-heading font-semibold">{title}</summary>
                <ul className="grid gap-x-8 gap-y-1 pb-4 md:grid-cols-2">
                  {pressFiles.filter((file) => file.zipPath.startsWith(folder)).map((file) => (
                    <li key={file.zipPath}>
                      <a href={downloadUrl(file)} download className="flex min-h-11 items-center justify-between gap-3 leading-[1.4] text-muted hover-always:text-accent">
                        <span>{file.title}</span>
                        <span className="flex-none text-caption">{sizeOf(file.source)}</span>
                      </a>
                    </li>
                  ))}
                </ul>
              </details>
            ))}
          </div>
          <h3 id="terms" className={subHeading}>How you may use these files</h3>
          <ul className={`${bulletList} max-w-[70ch]`}>
            {assetTerms.map((term) => <UsageTerm key={term} text={term} />)}
          </ul>
          <p className={`${sectionCopy} mt-4`}>
            These are the press terms. The <Link className={textLink} href="/docs/legal/">Legal page</Link> covers the licences for everything else in the project.
          </p>
        </Section>

        <Section id="contact" title="Press contact" intro="Ask on Discord, or reach the studio through its website.">
          <div className="grid grid-cols-2 gap-6 phone:grid-cols-1">
            {pressContact.map((contact) => (
              <a key={contact.url} href={contact.url} className={`${card} flex flex-col gap-2 px-6 py-5 hover-always:text-accent`}>
                <strong className="flex justify-between gap-4 text-[1.05rem]">{contact.label} <span aria-hidden="true">↗</span></strong>
                <span className="leading-[1.5] text-muted">{contact.note}</span>
              </a>
            ))}
          </div>
          <h3 className={subHeading}>Follow the game</h3>
          <FollowLinks />
        </Section>
      </main>
      <SiteFooter linkBase="/" />
    </div>
  );
}
