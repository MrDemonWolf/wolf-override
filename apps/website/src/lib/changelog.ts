import source from '@/content/changelog.mdx?raw';
import { changelogMilestones } from './changelog-source.mjs';

/** Version paths stay stable as new milestones are added. */
export const versions = changelogMilestones(source).map((version) => ({
  ...version,
  href: `/changelog/${version.version}/`,
}));
