import { docs } from 'fumadocs-mdx:collections/server';
import { loader } from 'fumadocs-core/source';

/** Keep public player and reference URLs compatible with existing game builds. */
export const source = loader({
  baseUrl: '/docs',
  source: docs.toFumadocsSource(),
});
