# Security policy

WOLF//OVERRIDE has a Godot project, automatic test builds and a static
website. Report issues with project code, the test builds, the website
build or the repository's GitHub Actions workflows here. Report problems in
Godot and other third-party services to those projects.

## Supported versions

| Version                                   | Supported                              |
| ----------------------------------------- | -------------------------------------- |
| `main` branch                             | Yes; fixes land here first             |
| Test builds from `main` (Test builds run) | Yes, the same as `main`                |
| Store or tagged releases                  | None exist yet                         |
| Forks and builds made from other branches | No                                     |

The [Test builds workflow](https://github.com/MrDemonWolf/wolf-override/actions/workflows/builds.yml)
packages debug builds of `main`, not release-signed, for macOS (Apple silicon),
Windows x64 and ARM64, and Android ARM64. GitHub keeps each run's files
for 14 days. A fix ships in the next test build after it lands on `main`.

## Reporting a vulnerability

Please do not open a public issue or pull request for a security problem.

GitHub private vulnerability reporting is enabled for this repository
(checked December 2, 2026), and it is the preferred route:

1. Open the repository's **Security** tab on GitHub.
2. Choose **Report a vulnerability**.
3. Fill in the form. Only you and the repository's maintainers can see it.

If you cannot use GitHub, contact Nathanial Henniges privately through a
direct message on the [Discord server](https://mrdwolf.net/discord), or the
contact options on [mrdemonwolf.com](https://www.mrdemonwolf.com). Say in
the first line that it is a security report and keep the details for the
private reply.

Include what you can of:

- the affected file, page or build, and the commit or workflow run you
  looked at;
- steps to observe the issue and any relevant logs;
- what an attacker could do with it;
- how you would like to be credited, if at all.

## What to expect

This is a one-person, part-time project with AI-assisted development, so
timelines are aims rather than guarantees:

- an acknowledgement within seven days;
- a fix on `main` when one is ready, with a plain-language note in the
  [changelog](https://wolfoverride.mrdemonwolf.dev/changelog/) that
  leaves out exploit details until the fix has landed;
- credit in the changelog entry if you want it.

There is no bug bounty.

## Scope notes

- **Local files.** The game reads and writes its own files in the
  user-data folder: three save slots (`opening_slot_1.json` to
  `opening_slot_3.json`) and the settings file (`opening_settings.json`),
  each parsed as size-limited JSON with type checks, plus their brief
  `.tmp` and `.bak` copies. An `opening_settings.cfg` from an earlier
  build is read once as plain text and never through Godot's ConfigFile,
  which can run code. A crafted file in that
  folder that crashes the game, runs code or corrupts another slot is in
  scope. The
  [privacy page](https://wolfoverride.mrdemonwolf.dev/privacy/) says
  where the folder is on each device.
- **Links that leave the game.** The in-game Credits page opens fixed
  website links in the system browser. A way to make it open anything else is in
  scope.
- **No network code.** The game has no accounts, online features or
  telemetry, and sends nothing over the network.
- **The website** loads no third-party scripts and saves no browser
  preferences. The Play page requests public build metadata from GitHub. See the
  [privacy page](https://wolfoverride.mrdemonwolf.dev/privacy/).
- **Dependency advisories** for the docs site are handled by updating the
  pinned packages on `main`; a report that names a specific reachable
  problem is more useful than a bare advisory link.
