import { gameVersion } from '@/lib/version';
import { Callout } from './page-components';

/** Show the Godot project version at build time. */
export function CurrentVersion() {
  return <Callout title={`Current version: ${gameVersion()}`}>This is the version recorded in the Godot project.</Callout>;
}
