# Development checks

1. From the repository root, run `scripts/check-game.sh` to check the Godot project without opening a window.
2. Run `bun run website:check` to check the website types.
3. Run `bun run website:test` for the website tests.
4. Run `bun run website:build` to export the static site and check its pages and links.

## Build a test package

1. Run `scripts/export-game.sh .work/desktop` for the Apple silicon MacBook build and both Windows architectures.
2. Run `scripts/export-mobile.sh android .work/android` with a configured Android SDK and JDK 17 for the ARM64 APK.
3. On a Mac with Xcode, run `scripts/export-mobile.sh ios .work/ios` for the Xcode project and unsigned device build.

The [changelog](../apps/website/src/content/changelog.mdx) records evidence from earlier versions. A headless check verifies project behavior. Timing, controls and game feel require hands-on play of a playable build.
