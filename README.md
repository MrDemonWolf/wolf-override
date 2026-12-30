# WOLF//OVERRIDE - An Illustrated Sci-Fi Adventure

![WOLF//OVERRIDE cover showing the engineer facing W.O.L.F. in the underground repair bay](art/press/wolf-override-cover.jpg)

WOLF//OVERRIDE is a free, illustrated 2D sci-fi adventure by
Nathanial Henniges, in development at MrDemonWolf, Inc. You play the
engineer who helped build W.O.L.F., a rescue robot with a mind of his own.

You helped build W.O.L.F. to find people. This time, he’s looking for you.

[Download the playtest](https://wolfoverride.mrdemonwolf.dev/play/#downloads)
· [Changelog](https://wolfoverride.mrdemonwolf.dev/changelog/)
· [Press kit](https://wolfoverride.mrdemonwolf.dev/press/)

## Features

- **Playable opening** starts with Nate beside W.O.L.F. in the repair bay.
  Open the kit, watch his reaction and give him room.
- **Three save slots** use automatic checkpoints and show each slot’s
  progress.
- **Accessibility and display settings** include large captions, reduced
  motion, separate audio levels and a low-power mode.
- **Keyboard, controller and touch** support navigation and movement.
- **Test builds** cover Apple silicon Macs, Windows x64 and ARM64,
  and Android. The source builds for iPhone and iPad through Xcode.
- **Creator resources** include permission to stream and monetize
  gameplay, plus cover art, logos and a thumbnail.

## Getting Started

1. Open [Download the playtest](https://wolfoverride.mrdemonwolf.dev/play/#downloads)
   and choose your platform. GitHub requires sign-in for test builds.
2. Unzip the download. On Android, install the APK inside the ZIP.
3. Open the game and choose **New Game**. If you already have a save,
   choose **Save slots**. Pick an empty slot to start.

For iPhone and iPad, build the project through Xcode with Apple
development signing. The [mobile export script](scripts/export-mobile.sh)
can prepare the unsigned Xcode project.

To run the source instead, open `apps/game/project.godot` in Godot
4.7.2 and run the project.

## Usage

- **Controls:** keyboard, controller and touch inputs are in the
  [controls table](https://wolfoverride.mrdemonwolf.dev/play/#controls)
  and in the game under **Settings**, **Controls**.
- **Saves and settings:** where the game keeps its files, and how to
  remove them, is on the
  [Privacy Policy](https://wolfoverride.mrdemonwolf.dev/privacy/).
- **Credits:** open **Credits** from the title or pause menu. The
  [website credits](https://wolfoverride.mrdemonwolf.dev/credits/) list
  art, audio sources, licenses and the AI disclosure.
- **Streaming and videos:** see the
  [creator permission](https://wolfoverride.mrdemonwolf.dev/creators/)
  and the [press kit](https://wolfoverride.mrdemonwolf.dev/press/).

## Tech Stack

| Layer           | Technology                                                  |
| --------------- | ----------------------------------------------------------- |
| Game engine     | Godot 4.7.2, typed GDScript, GL Compatibility renderer      |
| Sound and voice | Project scripts for effects; Kokoro for speech, with FFmpeg on the radio |
| Website         | Astro, MDX, Tailwind CSS 4, TypeScript, React               |
| Package manager | Bun 1.4.2                                                   |
| Checks and CI   | GitHub Actions, headless Godot, Python 3 scripts            |
| Hosting         | GitHub Pages                                                |
| Captures        | Godot in a Docker container (`tools/render`)                |

## Development

### Prerequisites

- Godot 4.7.2 stable (`GODOT_BIN` overrides the binary name)
- Bun 1.4.2
- Python 3 (standard library only)
- Docker, through Colima on macOS, only for rendered captures

### Setup

1. Clone the repository:

   ```bash
   git clone https://github.com/MrDemonWolf/wolf-override.git
   cd wolf-override
   ```

2. Install the website's packages:

   ```bash
   bun install --frozen-lockfile
   ```

3. Run the game checks:

   ```bash
   bun run game:check
   ```

### Development Scripts

- `bun run game:check` - changelog export check, Godot import and the
  headless opening route, with isolated user data
- `bun run check:copies` - fails on code copied since `origin/main`
- `bun run website:dev` - the website on a local development server
- `bun run website:check` - Astro, MDX and TypeScript diagnostics
- `bun run website:test` - the website's unit tests
- `bun run website:build` - static export of the website, then its export
  and link checks
- `python3 scripts/export_changelog.py` - copies the website changelog
  into the game

### Code Quality

- **Headless checks:** Godot runs without a window, and rendered
  captures run in a container, so no game window opens.
- **No copied code:** `scripts/check-copies.py` runs on every pull
  request.
- **Rules:** [AGENTS.md](AGENTS.md), [AGENT.md](AGENT.md) and
  [CONTRIBUTING.md](CONTRIBUTING.md) cover code, docs, credits and
  testing claims.
- **Project hub:** the [WOLF//OVERRIDE project hub](https://app.notion.com/p/3e6d61481c7b818b9a39d4641d781bdb) holds the
  current handoff, decisions and research.
- **Repository references:** the [game interface guide](apps/game/ui/README.md)
  and the [asset register](apps/game/assets/manifest.json).

## Project Structure

```text
wolf-override/
├── apps/
│   ├── game/          # Godot 4.7.2 project: scenes, UI, saves, tests, assets
│   └── website/       # Marketing website, playtest info and press kit (Astro, MDX)
├── art/               # Editable prop art and the portrait cover
├── scripts/           # Check, export and changelog scripts
├── tools/render/      # Container renderer for captures without a window
├── AGENT.md           # Shared quality guide for people and agents
├── AGENTS.md          # Repository rules
├── CONTRIBUTING.md    # How to contribute
└── SECURITY.md        # How to report a security problem
```

The [retired prototype](https://github.com/MrDemonWolf/wolf-override/tree/b4d15656)
and its guides stay in the repository's history.

## License

![GitHub license](https://img.shields.io/github/license/mrdemonwolf/wolf-override.svg?style=for-the-badge&logo=github)

- **Code and docs:** Copyright 2026 MrDemonWolf, Inc., under
  [GPL-3.0-or-later](LICENSE).
- **Cover art:** the cover above (`art/press/wolf-override-cover.jpg`)
  uses the current AI-assisted title painting and the two-line game
  logo. It belongs to
  MrDemonWolf, Inc., all rights reserved, and is not covered by the GPL.
  Its final rights review is open.
- **Game art:** the opening's paintings and props, the provisional logo
  and the earlier prototype's sprites, title art, room plates and
  station props are AI-assisted. Each file's source is in
  [the asset register](apps/game/assets/manifest.json). They are not
  covered by the GPL, and their final rights review is open.
- **Design-note images:** the archived concept art, mock-ups and game
  captures have the same status.
- **Fonts:** Montserrat (game and site) and Roboto (site) use the SIL
  Open Font License 1.1, with the license text beside each copy; game
  builds carry Montserrat's. The Roboto and Noto Sans CJK license texts
  and the controller prompt icons' CC0 and MIT notices in the game
  folder belong to assets the earlier prototype shipped (see
  [Fonts in use](https://wolfoverride.mrdemonwolf.dev/credits/#fonts-in-use)).
- **Sound recordings:** the current refusal sound and the earlier
  prototype’s processed recordings use CC0 source recordings. The
  [sound credits](https://wolfoverride.mrdemonwolf.dev/credits/#sound-recordings)
  name each source.
- **Branding:** the MrDemonWolf, Inc. logo and mascot are the
  company's branding, all rights reserved, and are not covered by the
  GPL.

[Legal and licensing](https://wolfoverride.mrdemonwolf.dev/legal/) explains
how the code and assets are licensed. The
[Terms of Service](https://wolfoverride.mrdemonwolf.dev/terms/) apply to
the game and project site. The
[Privacy Policy](https://wolfoverride.mrdemonwolf.dev/privacy/) describes
local saves and settings, what happens when you visit the site and how
to remove local data.

## Contact

- [Open an issue](https://github.com/MrDemonWolf/wolf-override/issues)
- [Report a security problem privately](SECURITY.md)
- [Join my server](https://mrdwolf.net/discord)
- [MrDemonWolf, Inc.](https://www.mrdemonwolf.com)

Made with love by [MrDemonWolf, Inc.](https://www.mrdemonwolf.com)
