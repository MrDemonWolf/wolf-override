# Scripts agent instructions (`scripts`)

**What this file is for:** the rules for the repository's check and export scripts. The repository rules in the root [AGENTS.md](../AGENTS.md) apply first; this file does not repeat them.

## What each script is for

| Script | Job |
|---|---|
| `check-game.sh` | Imports the project and boots its main scene headlessly |
| `check-copies.py` | Fails on copied code (6 or more matching lines in two places) |
| `check-website-export.sh`, `check-website-links.py` | Guard the built site in `apps/website/dist` |
| `export_changelog.py` | Copies the website changelog into `apps/game/assets/changelog.txt`; fails when a Next version line does not say how it was checked |
| `make_app_icons.py` | Renders launcher icons and favicons from the Apple Icon Composer wolf |
| `make_brand.py` | `bun run brand:build` rebuilds the icons, title, logo library and promotional artwork. Add `--store-dir .work/store/branding` for Play, IGDB and GitHub exports. Use `--web-previews-only` to resize the existing screenshots and cover for the homepage. |
| `export-game.sh`, `export-mobile.sh`, `get-godot.sh`, `get-export-templates.sh`, `package_test_build.py` | Builds and test packages |
| `store_build.py`, `store-version.json` | Shared store version and build number. Run `bun run ship:prep` once per new candidate, then `bun run ship:android` and `bun run ship:ios` for the same revision. |
| `add_ios_icon.py` | Puts the shared Icon Composer icon into the Xcode project; `export-mobile.sh ios` runs it |
| `export_prop_art.py` | Exports the layered prop paintings in `art/props` to the game's PNGs and the field kit's atlas regions |
| `generate_opening_audio.py` | Synthesizes the opening's original sound effects, room beds and studio ident |
| `render_opening_voices.py` | Renders the opening's spoken lines with Kokoro into the game WAVs |
| `godot-helpers.sh` | Shared shell functions; source it instead of copying them |

## Rules

- Start every script with a header comment: what it does, its usage line and its environment variables.
- Put a shell function used twice in `godot-helpers.sh`.
- Nothing here may open a window. Use `godot --headless`, or `tools/render/render.sh` when pixels are needed.
- A script that CI runs must fail loudly: `set -euo pipefail`, a non-zero exit and a message that says what to do next.
- Keep scratch output in the git-ignored `.work/` folder and delete it when the job ends.
- Store builds use the same number across Play and TestFlight. Compare both stores first. If either is ahead, use `bun run ship:prep --after N` with the highest number. Commit the new counter before packaging. Change the public version deliberately. The Godot development milestone stays separate.
- Use the Google Play release name printed by `bun run ship:android`. Build 1 of version 1.0.0 is `1 (1.0.0)`. Keep download filenames unchanged.
- Run `bun run ship:check PATH` to compare a compiled AAB or device app with the counter. Android signs locally with the WOLF upload key unless `STORE_UNSIGNED=1`. The iOS output is unsigned. No command uploads or distributes a build. If the destination already exists, check that file first. To repeat a local check, pass another output directory to `scripts/export-mobile.sh`.
- Each Android store export prints its log directory. Find the attempt under `logs/android-signed/run.*` or `logs/android-unsigned/run.*` inside the candidate directory.
- `export-game.sh` also builds the Apple silicon template the macOS preset reads. An editor export needs it first; see [the Apple icon README](../apps/game/apple-icons/README.md).
