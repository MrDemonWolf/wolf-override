import type { Metadata } from 'next';
import { notFound } from 'next/navigation';
import { landingWidth } from '@/app/landing-classes';
import { getMDXComponents } from '@/mdx-components';
import { source } from '@/lib/source';
import { pageMetadata } from '@/lib/seo';
import { breadcrumbStructuredData, JsonLd } from '@/lib/structured-data';

type PageProps = { params: Promise<{ slug: string }> };

/** Present the retained player and reference pages inside the marketing site's shared shell. */
export default async function Page({ params }: PageProps) {
  const { slug } = await params;
  const page = source.getPage([slug]);
  if (!page) notFound();
  const MDX = page.data.body;

  return (
    <main className={`${landingWidth} min-h-[55vh] py-14 phone:py-9`}>
      <JsonLd data={breadcrumbStructuredData(page.data.title, page.url)} />
      <article className="mx-auto max-w-[56rem]">
        <h1 id="main-content" tabIndex={-1} className="border-b border-line pb-5 text-headline font-bold tracking-tight">
          {page.data.title}
        </h1>
        <div className="mt-7 space-y-4 leading-relaxed text-muted [&_:is(h2,h3,h4)]:mt-9 [&_:is(h2,h3,h4)]:font-bold [&_:is(h2,h3,h4)]:text-text [&_h2]:text-title [&_h3]:text-xl [&_h4]:text-lg [&_li+li]:mt-2 [&_ol]:list-decimal [&_ol]:pl-6 [&_p]:max-w-[70ch] [&_strong]:text-text [&_ul]:list-disc [&_ul]:pl-6 [&_blockquote]:border-s-2 [&_blockquote]:border-line-strong [&_blockquote]:ps-4 [&_code]:rounded [&_code]:bg-surface [&_code]:px-1 [&_code]:text-text [&_pre]:overflow-x-auto [&_pre]:p-4">
          <MDX components={getMDXComponents()} />
        </div>
      </article>
    </main>
  );
}

export function generateStaticParams() {
  return source.getPages().map(({ slugs }) => ({ slug: slugs[0] }));
}

export async function generateMetadata({ params }: PageProps): Promise<Metadata> {
  const { slug } = await params;
  const page = source.getPage([slug]);
  if (!page) notFound();
  return pageMetadata(page.data.seoTitle ?? page.data.title, page.data.description, `${page.url}/`, {
    modifiedTime: page.data.lastModified,
  });
}
