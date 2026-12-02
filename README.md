# WOLF//OVERRIDE - A Game Coming Soon from MrDemonWolf, Inc.

![WOLF//OVERRIDE cover showing WOLF and the engineer at a steel door](art/press/wolf-override-cover.jpg)

WOLF//OVERRIDE is a side-view game by Nathanial Henniges, in
development at MrDemonWolf, Inc. You play the engineer, and WOLF is a
mechanical wolf companion. This repository holds the Godot project,
with a short playable opening, and the game's website and press kit.

Coming soon. Follow along while it is built.

## Features

- **Playable opening:** a short scene that runs from the charging bay
  to the workshop.
- **Three save slots:** checkpoints save automatically, each slot shows
  how far it reached, and deleting one asks for confirmation.
- **Settings:** separate audio levels, large captions, reduced motion,
  a frame limit that matches the display or caps at 30, 60 or 120 FPS,
  floor reflections, fullscreen on desktop and keep-awake on phones and
  tablets.
- **Keyboard, controller and touch:** the menus and the walk work with
  each of them.
- **Test builds:** Mac (Apple silicon), Windows x64 and ARM64, and
  Android, plus an iPhone and iPad build through Xcode.
- **Creator friendly:** written permission to stream and monetize your
  gameplay, and a press kit with logos and a creator thumbnail.

## Getting Started

The full player guide is
[Play the opening](https://wolfoverride.mrdemonwolf.dev/docs/get-game/).

1. Open the
   [Test builds workflow](https://github.com/MrDemonWolf/wolf-override/actions/workflows/builds.yml)
   and sign in to GitHub.
2. Open the latest successful run and download the build for your
   device.
3. Unzip it and start the game. On Android, sideload the APK inside the
   zip.
4. Choose **Play**, then an empty save slot.

To run the source instead, open `apps/game/project.godot` in Godot
4.7.2 and run the project.

## Usage

- **Controls:** keyboard, controller and touch inputs are in the
  [controls table](https://wolfoverride.mrdemonwolf.dev/docs/get-game/#controls)
  and in the game under **Settings**, **Controls**.
- **Saves and settings:** where the game keeps its files, and how to
  remove them, is on the
  [privacy page](https://wolfoverride.mrdemonwolf.dev/docs/privacy/).
- **Streaming and videos:** see the
  [creator permission](https://wolfoverride.mrdemonwolf.dev/docs/creators/)
  and the [press kit](https://wolfoverride.mrdemonwolf.dev/design-system/).

## Tech Stack

| Layer           | Technology                                                  |
| --------------- | ----------------------------------------------------------- |
| Game engine     | Godot 4.7.2, typed GDScript, GL Compatibility renderer      |
| Sound and voice | Synthesized by project scripts; eSpeak NG voice with FFmpeg |
| Website         | Next.js 16, Fumadocs, MDX, Tailwind CSS 4, TypeScript       |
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
- `bun run docs:dev` - the website on a local development server
- `bun run docs:check` - MDX and Next types, then TypeScript
- `bun run docs:test` - the website's unit tests
- `bun run docs:build` - static export of the website, then its export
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
- **Records:** the [current handoff](docs/next-session.md), the
  [decision log](docs/decisions.md), the
  [game interface guide](apps/game/ui/README.md) and the
  [asset register](apps/game/assets/manifest.json).

## Project Structure

```text
wolf-override/
├── apps/
│   ├── game/          # Godot 4.7.2 project: scenes, UI, saves, tests, assets
│   └── docs/          # Website, player guide and press kit (Next.js, Fumadocs)
├── art/               # Editable prop art and the portrait cover
├── docs/              # Decisions, handoff and project records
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
  is provisional promotional art: a painting made with OpenAI image
  generation, with the approved logo set over it. It belongs to
  MrDemonWolf, Inc., all rights reserved, and is not covered by the GPL.
  Its final rights review is open.
- **Game art:** the opening's paintings and props, the provisional logo
  and the earlier prototype's sprites, title art, room plates and
  station props are AI-assisted. Each file's source is in
  [the asset register](apps/game/assets/manifest.json). They are not
  covered by the GPL, and their final rights review is open.
- **Design-note images:** the concept art, mock-ups and game captures in
  the design notes (now in git history; see `docs/NOTES.md`) have the
  same status.
- **Fonts:** Montserrat (game and site) and Roboto (site) use the SIL
  Open Font License 1.1, with the license text beside each copy; game
  builds carry Montserrat's. The Roboto and Noto Sans CJK license texts
  and the controller prompt icons' CC0 and MIT notices in the game
  folder belong to assets the earlier prototype shipped (see
  [Fonts in use](https://wolfoverride.mrdemonwolf.dev/docs/credits/#fonts-in-use)).
- **Sound recordings:** the processed recordings from the earlier
  prototype are CC0, credited on the credits page.
- **Branding:** the MrDemonWolf, Inc. logo and mascot are the
  company's branding, all rights reserved, and are not covered by the
  GPL.
- **Privacy:** the game sends nothing over the network. The
  [privacy page](https://wolfoverride.mrdemonwolf.dev/docs/privacy/)
  lists what the game and site store and how to remove it.

[Legal and licensing](https://wolfoverride.mrdemonwolf.dev/docs/legal/)
has the full details, and
[Credits](https://wolfoverride.mrdemonwolf.dev/docs/credits/#art-in-the-playable-opening)
lists how each piece of the opening's art was made.

## Contact

- [Open an issue](https://github.com/MrDemonWolf/wolf-override/issues)
- [Report a security problem privately](SECURITY.md)
- [Join my server](https://mrdwolf.net/discord)
- [MrDemonWolf, Inc.](https://www.mrdemonwolf.com)

Made with love by [MrDemonWolf, Inc.](https://www.mrdemonwolf.com)
