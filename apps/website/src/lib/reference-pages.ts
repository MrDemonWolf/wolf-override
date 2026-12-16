/** MDX modules are keyed by their filename, which is the public slug. */
export const referencePages = import.meta.glob('../content/*.mdx', {
  import: 'default',
});

export const referenceSlugs = Object.keys(referencePages).map((path) => path.slice('../content/'.length, -'.mdx'.length));
