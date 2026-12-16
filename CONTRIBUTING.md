# Contributing to WOLF//OVERRIDE

Thanks for your interest. WOLF//OVERRIDE is a game project in development by
Nathanial Henniges, developed by MrDemonWolf, Inc. with AI assistance
under his direction and review. Contributions are welcome when they keep
the project bootable and describe what has been checked. Keep private story material out of public build output. [AGENT.md](AGENT.md) is the shared quality guide
for people and coding agents; read it before gameplay, site or README
work.

## Before you start

- Open an [issue](https://github.com/MrDemonWolf/wolf-override/issues)
  for anything larger than a small fix, so the direction can be agreed
  first. Bug reports should include the OS, Godot version, input method
  and steps.
- Keep the creative direction: WOLF is an independent companion, the
  engineer is the sole playable character, and essential progress always
  has an engineer-only fallback.
- Work in small, playable steps. One focused change per branch.

## Set up and run the checks

You need Godot **4.7.2 stable** (`GODOT_BIN` overrides the binary name),
Python 3 (standard library only) and Bun **1.4.2** for the docs site.

```bash
git clone https://github.com/MrDemonWolf/wolf-override.git
cd wolf-override
bun install --frozen-lockfile
```

In Orca, [the shared setup](orca.yaml) runs that install before the agent
starts in a new worktree. If your local setup also installs dependencies,
choose one source under **Hooks & cleanup** to avoid running it twice.

Run the game checks and the docs checks from the repository root before
opening a pull request:

```bash
bun run game:check   # changelog export check, Godot import and headless startup
bun run check:copies # no new copied code since origin/main
bun run website:check   # MDX and Next types, then TypeScript
bun run website:test    # docs unit tests
bun run website:build   # static export plus the export checks
```

`bun run game:check` starts Godot headlessly with isolated user data.
For future changes affecting movement, pacing, readability or WOLF's
behaviour, record headless results and ask Nathanial to play the affected
route with a separate test save.

Don't copy code. When two places need the same logic, move it into one
shared file that both use and delete the copy. Run `bun run check:copies` to catch new duplicated code.

Follow the [website instructions](apps/website/AGENTS.md) when editing a public
page. Run `bun run website:check`, `bun run website:test` and `bun run website:build`.

### Build a test package

Run these from the repository root:

1. `scripts/export-game.sh .work/desktop` builds for Apple silicon Mac and Windows x64 and ARM64.
2. `scripts/export-mobile.sh android .work/android` builds the ARM64 APK with a configured Android SDK and JDK 17.
3. `scripts/export-mobile.sh ios .work/ios` prepares the Xcode project on a Mac with Xcode. Physical-device testing requires Apple development signing.

## Branches and pull requests

- Branch from `main` and open a pull request against it. `main` is
  protected by a repository ruleset: it cannot be deleted or force-pushed,
  and the `godot` check (Game checks workflow) and the `build` check
  (Deploy Website workflow) must pass before a change lands.
- Keep the Godot pin, the existing asset records and the engineer-only viewpoint intact.
- When a change touches the game, the site or the tools, add one-line
  bullets to `apps/website/src/content/changelog.mdx` under
  **Next version (in development)**, in the right group (Gameplay, Art,
  Audio, Accessibility, Settings, Website, Development), run
  `python3 scripts/export_changelog.py` and commit the regenerated
  `apps/game/assets/changelog.txt` in the same pull request. End each
  line with how it was checked, for example "Headless checks only; not
  played by hand." The export, and so `bun run game:check`, fails on a
  line without one. Update the Play page when the available builds, controls or first steps change.
- Versions are development versions, `0.MINOR.0`, cut once per
  milestone: Next version becomes `0.N.0 - <date>` and
  `application/config/version` in `apps/game/project.godot` is set to the
  same number. The export fails when the two differ.
- Write plain, spoiler-free commit messages and pull request text. If you
  used an AI coding tool, say so in the pull request; the credits page
  lists the tools used in the build.

## Licence of contributions

Game code and public documentation are licensed under
[GPL-3.0-or-later](LICENSE). By submitting a contribution you agree that
your code and docs are offered under the same licence. The bundled Roboto
and Montserrat fonts stay under the SIL Open Font License 1.1, and
artwork is tracked separately (see below).

## Assets and provenance

Every image, sound, font or other media file needs an entry in the
[asset register](apps/game/assets/manifest.json) before it is added to the
game or the site. Each entry records at least the fields the register's
`future_entry_fields` note lists: `asset_id`, `path`, `source_or_tool`,
`terms_reference`, `rights_review_status`, `modifications` and
`implementation_status`. Existing entries also keep a `source_reference`
for the prompt, review sheet or download; follow their example.

AI-generated art is accepted only with a rights note: the tool and date,
the references used, confirmation that a person reviewed and approved it,
and the statement that its commercial rights review is open and that it is
not covered by the code and docs GPL. Do not add music, recorded audio or
third-party art without a licence that allows redistribution, and do not
invent credits for people, music or tools that were not involved.

## Private story material

Detailed story drafts, future plot decisions and planning notes live in
the [WOLF//OVERRIDE project hub](https://app.notion.com/p/3e6d61481c7b818b9a39d4641d781bdb). Keep spoilers out of the website,
unrelated player-facing text and build output. Public copy describes what is
playable today.

## Credit

The original game concept, core story and creative vision belong to
Nathanial Henniges; keep that credit unchanged in the game, the site and
the README. Research references are craft sources, not contributors.
Contributors are listed in the Git history and, for sustained or notable
work, on the
[credits page](https://wolfoverride.mrdemonwolf.dev/credits/).

Security problems go through [SECURITY.md](SECURITY.md), not public
issues.
