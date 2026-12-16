import type { Metadata, Viewport } from 'next';
import type { ReactNode } from 'react';
import localFont from 'next/font/local';
import './global.css';
import { siteDescription, siteUrl, titleTemplate } from '@/lib/seo';
import { gameName, studioName } from '@/lib/brand';
import { contentSecurityPolicy } from '@/lib/csp';

// Latin-subset WOFF2 builds of the OFL fonts; licence texts sit beside them in ./fonts.
const roboto = localFont({
  src: './fonts/roboto-latin-wght400-700.woff2',
  weight: '400 700',
  style: 'normal',
  display: 'swap',
  variable: '--font-roboto',
});

const montserrat = localFont({
  src: './fonts/montserrat-latin-wght500-800.woff2',
  weight: '500 800',
  style: 'normal',
  display: 'swap',
  variable: '--font-montserrat',
});

export const metadata: Metadata = {
  metadataBase: new URL(`${siteUrl}/`),
  applicationName: gameName.name,
  authors: [{ name: 'Nathanial Henniges', url: 'https://mrdemonwolf.com' }],
  creator: 'Nathanial Henniges',
  publisher: studioName,
  // GitHub Pages cannot set a custom response header; apply the policy to every exported page.
  referrer: 'strict-origin-when-cross-origin',
  // One robots meta for every crawler; a separate googlebot copy said the same thing twice.
  robots: { index: true, follow: true, 'max-image-preview': 'large' },
  title: {
    default: gameName.name,
    template: titleTemplate,
  },
  // Pages without their own description (the 404) use the same one as the landing page.
  description: siteDescription,
  // The root ICO supports hostname lookups. Keep the press kit’s original SVG separate.
  icons: {
    icon: [
      { url: '/favicon.ico', type: 'image/x-icon', sizes: '16x16 32x32 48x48 64x64 96x96' },
      { url: '/wolf-override-mark-96.png', type: 'image/png', sizes: '96x96' },
      { url: '/wolf-override-mark.svg', type: 'image/svg+xml', sizes: 'any' },
    ],
    apple: { url: '/apple-touch-icon.png', sizes: '180x180' },
  },
};

/** Browser UI colour (mobile address bar): the landing page's --color-ink background. */
export const viewport: Viewport = {
  themeColor: '#080f1b',
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="en" className={`${roboto.variable} ${montserrat.variable}`}>
      <head>
        {/* GitHub Pages cannot send a CSP header, so every page carries the policy as a meta tag (lib/csp.ts). */}
        <meta httpEquiv="Content-Security-Policy" content={contentSecurityPolicy(process.env.NODE_ENV === 'development')} />
      </head>
      <body>
        <a className="skip-link" href="#main-content">Skip to content</a>
        {children}
      </body>
    </html>
  );
}
