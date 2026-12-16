import { gameVersion } from '@/lib/version';
import { Callout } from './page-components';

/** Show the Godot project version at build time. */
export function CurrentVersion() {
  return <Callout title={`Source milestone ${gameVersion()}`}>Playtest downloads follow the latest successful build.</Callout>;
}
