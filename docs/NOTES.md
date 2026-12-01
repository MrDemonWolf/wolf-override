# Notes index

Since 2026-10-16 the project's design notes, research write-ups, reviews and plans live in Notion, which is their source of truth. They are private (they hold story spoilers), so the links below open only for project members. Write new notes there through Codex, not here.

The repository keeps the rules and records that agents and builds need: `AGENTS.md`, `AGENT.md`, `PRIVATE_AGENTS.md`, `PROJECT_CONTEXT.md`, `docs/decisions.md`, `docs/next-session.md`, `docs/exports.md`, `docs/legal-release.md`, `docs/sources.md`, the two `SOURCES.md` source lists under `docs/research-2026-10/`, the prototype wording records in `docs/research-2026-10/approved/`, the asset register (`apps/game/assets/manifest.json`) and the public credits page.

Every moved file is still in git history at commit `1cf8d73`: open one with `git show 1cf8d73:<path>` or on GitHub at `https://github.com/MrDemonWolf/wolf-override/tree/1cf8d73c4703f8d8dfb693c41fc57c62c43118e3/docs`. Comments in code and the asset register write such paths as `1cf8d73:docs/...` or as those GitHub links. Images, prompts, logs and research tools were not copied into Notion; each Notion page links them at that commit, and every source, tool and model credit moved with its note.

- [Notes & Research](https://app.notion.com/p/3fbd61481c7b81228069c3438442a480): the index page in Notion
- [Inbox (temporary notes)](https://app.notion.com/p/3fbd61481c7b81799e00c9bc7b2c61a0): quick notes waiting to be sorted
- [Nathanial's play notes (2026-11-06)](https://app.notion.com/p/410d61481c7b819b9ed4c3364ef3fc5b): his own notebook for hands-on Mac and iPhone play sessions, a checklist per block and a dated session log; linked from the Game Hub
- [Migration record (2026-10-16)](https://app.notion.com/p/3fbd61481c7b81569636d2063f0acf00): the migration plan and the map from every moved path to its Notion page
- [Rescue Dispatch extension playtest and pre-integration audit](https://app.notion.com/p/428d61481c7b8124a06fe6eb013fb343)
- [Twitch: category, Drops and integration (2026-10-16)](https://app.notion.com/p/3fbd61481c7b818c9af4dcfb19b031bd): how to get a Twitch category, Twitch Drops and Twitch integration ideas
- [Website SEO (October 2026)](https://app.notion.com/p/3fed61481c7b8190a987cc31ef06ea28): what the SEO work changed on the site (PRs #84, #85, #86, #108, #109), Nathanial's to-do list (Search Console, Bing, profile links) and the full researched plan with its sources
- [Localization (2026-10-16)](https://app.notion.com/p/3fbd61481c7b81cbbcd5cf9cc9ea0c48): the 10-language plan, design, translation pipeline and research, with its [decisions](https://app.notion.com/p/3fbd61481c7b814b8942ebf6e427926c) (adopted October 16, `docs/decisions.md` L10N-01); the tools, data, evidence and prototype stay on the `codex/localization-research` branch at `520cad1`, and the build starts with `apps/game/scripts/i18n.gd` and `apps/game/i18n/languages.json`
- Story canon (2026-10-26), two pages under [Story & characters](https://app.notion.com/p/3fcd61481c7b81619248f56376333d31): [Story canon — For Nathanial](https://app.notion.com/p/405d61481c7b81cbbb0af666eb815d3f) and [Story canon — AI reference](https://app.notion.com/p/405d61481c7b81fd8cc5cd5be0b4c4f0); the superseded story pages sit under [Story archive](https://app.notion.com/p/405d61481c7b81e9a8a2e6087ef64d51). The repo records those prototype decisions in `docs/archive/prototype-decisions.md`, "Story canon (October 26, 2026)". Start new work at the [story reset handoff](next-session.md).

- [UI/UX research and design brief (Nov 2026)](https://app.notion.com/p/413d61481c7b810ab135eed9ffc5256a): the design brief, the 8 research reports with their fact-checks and the 5 gap reports; the adopted direction is recorded in `docs/playtest-bugs-2026-11.md` (PR #152), and the prototype HTML mockups are available at `b4d15656:mockups/`
- [Story and art craft rules](https://app.notion.com/p/408d61481c7b80bfab36dd1f37c509c1): evidence source/limits, character knowledge, distinct voices, independent WOLF and Look 2 staging. Read for scene drafts; research examples do not approve plot choices. Nathanial's later surviving-evidence and freight-lift decisions supersede its older open questions.

## Asset sources

| Old location | Notion page |
| --- | --- |
| `docs/research-2026-10/sources/cage-design-2026-10-11` | [Asset sources: cage-design-2026-10-11](https://app.notion.com/p/3fbd61481c7b81d1a302c75a33c89795) (6 parts) |
| `docs/research-2026-10/sources/corridor-additions-2026-10-14` | [Asset sources: corridor-additions-2026-10-14](https://app.notion.com/p/3fbd61481c7b81b48f31f3f44d763ab9) (9 parts) |
| `docs/research-2026-10/sources/corridor-door-end-2026-10-12` | [Asset sources: corridor-door-end-2026-10-12](https://app.notion.com/p/3fbd61481c7b81aebf75d0e54613df70) (9 parts) |
| `docs/research-2026-10/sources/death-screen-2026-10-11` | [Asset sources: death-screen-2026-10-11](https://app.notion.com/p/3fbd61481c7b818782d1eb9ea9beb80c) |
| `docs/research-2026-10/sources/doors-2026-10-14` | [Asset sources: doors-2026-10-14](https://app.notion.com/p/3fbd61481c7b8142be3ec61e3805053c) (8 parts) |
| `docs/research-2026-10/sources/doors-A` | [Asset sources: doors-A](https://app.notion.com/p/3fbd61481c7b81228d4ece0be8a6d345) |
| `docs/research-2026-10/sources/doors-edge-v2-rejected` | [Asset sources: doors-edge-v2-rejected](https://app.notion.com/p/3fbd61481c7b81f5a380c3580b12bce8) |
| `docs/research-2026-10/sources/doors-rejected-rounds` | [Asset sources: doors-rejected-rounds](https://app.notion.com/p/3fbd61481c7b81fab576d9cfb10d5618) |
| `docs/research-2026-10/sources/doors-shutter-approved` | [Asset sources: doors-shutter-approved](https://app.notion.com/p/3fbd61481c7b81618dbff43acec40aca) |
| `docs/research-2026-10/sources/junction-art` | [Asset sources: junction-art](https://app.notion.com/p/3fbd61481c7b81bd92b2c0900e8bf381) |
| `docs/research-2026-10/sources/landing-mobbin-2026-10-15` | [Asset sources: landing-mobbin-2026-10-15](https://app.notion.com/p/3fbd61481c7b812ca89fccf207c2aa3d) |
| `docs/research-2026-10/sources/look2-hq` | [Asset sources: look2-hq](https://app.notion.com/p/3fbd61481c7b81b1ac06d981d99aa98d) (15 parts) |
| `docs/research-2026-10/sources/opening-hatch-r3-removed` | [Asset sources: opening-hatch-r3-removed](https://app.notion.com/p/3fbd61481c7b818cbd88f12efee63aae) |
| `docs/research-2026-10/sources/pin-codes-2026-10-11` | [Asset sources: pin-codes-2026-10-11](https://app.notion.com/p/3fbd61481c7b8130956addcda8ddd967) (5 parts) |
| `docs/research-2026-10/sources/props-2026-10-08` | [Asset sources: props-2026-10-08](https://app.notion.com/p/3fbd61481c7b81f2b215de7c7ebe1dee) |
| `docs/research-2026-10/sources/sentry-v2` | [Asset sources: sentry-v2](https://app.notion.com/p/3fbd61481c7b8133bfd3f6765a3cf7dd) |
| `docs/research-2026-10/sources/shutter-door-layers-2026-10-11` | [Asset sources: shutter-door-layers-2026-10-11](https://app.notion.com/p/3fbd61481c7b8155a420e1e804181c01) (2 parts) |
| `docs/research-2026-10/sources/sound-picks` | [Asset sources: sound-picks](https://app.notion.com/p/3fbd61481c7b81e78d8edec17c0b1401) |
| `docs/research-2026-10/sources/sprites-2026-10-08` | [Asset sources: sprites-2026-10-08](https://app.notion.com/p/3fbd61481c7b8195b3dce5b6f85a4a74) |
| `docs/research-2026-10/sources/style-test-look1-rejected` | [Asset sources: style-test-look1-rejected](https://app.notion.com/p/3fbd61481c7b815daf6bcfe7d609cb37) |
| `docs/research-2026-10/sources/style-test-look2` | [Asset sources: style-test-look2](https://app.notion.com/p/3fbd61481c7b8177b1e8d24e346380af) |
| `docs/research-2026-10/sources/title-art-a-rejected` | [Asset sources: title-art-a-rejected](https://app.notion.com/p/3fbd61481c7b814dbdb7d63a202bced7) |
| `docs/research-2026-10/sources/title-art-b` | [Asset sources: title-art-b](https://app.notion.com/p/3fbd61481c7b81639a01d7689589a2fa) |
| `docs/research-2026-10/sources/walk-2026-10-11` | [Asset sources: walk-2026-10-11](https://app.notion.com/p/3fbd61481c7b813c9707c0bd69522b33) |
| `docs/research-2026-10/sources/walk-final-2026-10-11` | [Asset sources: walk-final-2026-10-11](https://app.notion.com/p/3fbd61481c7b814086c6ea314eff8a5c) |
| `docs/research-2026-10/sources/walk-first-pass-2026-10-10` | [Asset sources: walk-first-pass-2026-10-10](https://app.notion.com/p/3fbd61481c7b81de9ac0e71775ef4617) (2 parts) |
| `docs/research-2026-10/sources/walk-rig-rejected-2026-10-10` | [Asset sources: walk-rig-rejected-2026-10-10](https://app.notion.com/p/3fbd61481c7b810ea7adc0ebd0350ee1) |

## Design notes and reviews

| Old location | Notion page |
| --- | --- |
| `docs/art-and-voice.md` | [Art and voice](https://app.notion.com/p/3fbd61481c7b81bdacaad37580309c41) |
| `docs/camera-terminal-ui-review.md` | [Camera terminal ui review](https://app.notion.com/p/3fbd61481c7b814b90e6f7086f841e1c) |
| `docs/chatgpt-story-handoff.md` | [Chatgpt story handoff](https://app.notion.com/p/3fbd61481c7b81389054ceffc4706a6e) (rewritten 2026-10-26 as the October prototype brief; the Sep 30 brief is [archived](https://app.notion.com/p/405d61481c7b813591d0d6f81b730d54), not canon) |
| `docs/docs-review.md` | [Docs review](https://app.notion.com/p/3fbd61481c7b8155852bfbe914ba1bda) |
| `docs/duplicates-audit.md` | [Duplicates audit](https://app.notion.com/p/3fbd61481c7b81ecb2f7ea9ba1c016c7) |
| `docs/game-bible.md` | [Game bible](https://app.notion.com/p/3fbd61481c7b819f85defc462c8f9fff) (story rewritten 2026-10-26; its old Details are archived, not canon) |
| `docs/marketing-research-review.md` | [Marketing research review](https://app.notion.com/p/3fbd61481c7b81b08543ffb7b4554c4c) |
| `docs/marketing-ui-review.md` | [Marketing ui review](https://app.notion.com/p/3fbd61481c7b81aeaa2be130784cf530) |
| `docs/setup-macos.md` | [Setup macos](https://app.notion.com/p/3fbd61481c7b8123bdd5cff035c7750c) |
| `docs/story-map.md` | [Story map](https://app.notion.com/p/3fbd61481c7b8124a125f52c6da905af) (story rewritten 2026-10-26; its old Details are archived, not canon) |
| `docs/ui-gameplay-audit.md` | [Ui gameplay audit](https://app.notion.com/p/3fbd61481c7b8180a62deb3afc3391df) |

## How it should play

| Old location | Notion page |
| --- | --- |
| `docs/research-2026-10/how-it-should-play/topics/audio-feel.md` | [How it should play: audio feel](https://app.notion.com/p/3fbd61481c7b81a1868ec70ba6e0fa56) (2 parts) |
| `docs/research-2026-10/how-it-should-play/AUDIT.md` | [How it should play: AUDIT](https://app.notion.com/p/3fbd61481c7b8127b0d8e3a54a85cc19) |
| `docs/research-2026-10/how-it-should-play/topics/companion-play.md` | [How it should play: companion play](https://app.notion.com/p/3fbd61481c7b811a91fddea6fee61198) (2 parts) |
| `docs/research-2026-10/how-it-should-play/topics/controls-feel.md` | [How it should play: controls feel](https://app.notion.com/p/3fbd61481c7b8141ab04cdac4caf347a) (2 parts) |
| `docs/research-2026-10/how-it-should-play/drafts-2026-10-13.md` | [How it should play: drafts 2026 10 13](https://app.notion.com/p/3fbd61481c7b81888988cced4b6a14f1) (2 parts) |
| `docs/research-2026-10/how-it-should-play/drafts-wolf-space-2026-10-14.md` | [How it should play: drafts wolf space 2026 10 14](https://app.notion.com/p/3fbd61481c7b813e9948e754a46b1e04) |
| `docs/research-2026-10/how-it-should-play/topics/failure-difficulty.md` | [How it should play: failure difficulty](https://app.notion.com/p/3fbd61481c7b81f8a6bdf669ac6a2280) (2 parts) |
| `docs/research-2026-10/how-it-should-play/topics/gap-pass.md` | [How it should play: gap pass](https://app.notion.com/p/3fbd61481c7b819a8541c5fffab298a8) |
| `docs/research-2026-10/how-it-should-play/human` | [How it should play: human](https://app.notion.com/p/3fbd61481c7b81719d2fc466ca7cb2d0) (2 parts) |
| `docs/research-2026-10/how-it-should-play/topics/level-architecture.md` | [How it should play: level architecture](https://app.notion.com/p/3fbd61481c7b816f8929ed288c0cafea) (2 parts) |
| `docs/research-2026-10/how-it-should-play/topics/loop-pacing.md` | [How it should play: loop pacing](https://app.notion.com/p/3fbd61481c7b8100a7a3d22083aba9a4) (2 parts) |
| `docs/research-2026-10/how-it-should-play/topics/mobile-performance.md` | [How it should play: mobile performance](https://app.notion.com/p/3fbd61481c7b8188bc6bf928afdd9dbe) (2 parts) |
| `docs/research-2026-10/how-it-should-play/topics/narrative-in-play.md` | [How it should play: narrative in play](https://app.notion.com/p/3fbd61481c7b811dba0cf10e776a52bd) (2 parts) |
| `docs/research-2026-10/how-it-should-play/NEEDS.md` | [How it should play: NEEDS](https://app.notion.com/p/3fbd61481c7b814c988ef2fb33f09801) (4 parts) |
| `docs/research-2026-10/how-it-should-play/topics/onboarding.md` | [How it should play: onboarding](https://app.notion.com/p/3fbd61481c7b81d9bb6fc8885d1e590a) (2 parts) |
| `docs/research-2026-10/how-it-should-play/PLAN.md` | [How it should play: PLAN](https://app.notion.com/p/3fbd61481c7b815d9419f70eaabf7745) |
| `docs/research-2026-10/how-it-should-play/topics/playtesting-human.md` | [How it should play: playtesting human](https://app.notion.com/p/3fbd61481c7b816aa364df9a0c270233) (2 parts) |
| `docs/research-2026-10/how-it-should-play/playthrough` | [How it should play: playthrough](https://app.notion.com/p/3fbd61481c7b8147aa37d54851e2f177) (3 parts) |
| `docs/research-2026-10/how-it-should-play/topics/puzzles.md` | [How it should play: puzzles](https://app.notion.com/p/3fbd61481c7b81c9b114c301cc6f4283) (2 parts) |
| `docs/research-2026-10/how-it-should-play/topics/readable-image.md` | [How it should play: readable image](https://app.notion.com/p/3fbd61481c7b81c0ab91e18bbd1fc04e) |
| `docs/research-2026-10/how-it-should-play/README.md` | [How it should play: README](https://app.notion.com/p/3fbd61481c7b814bbcffdbf2b71b6539) |

## Research 2026-10

| Old location | Notion page |
| --- | --- |
| `docs/research-2026-10/art-bible.md` | [Art bible](https://app.notion.com/p/3fbd61481c7b816bb925eada60c535df) (1 parts) |
| `docs/research-2026-10/art-direction/REAL-LOOK.md` | [Art direction](https://app.notion.com/p/3fbd61481c7b8106a645da2fd8b95904) |
| `docs/research-2026-10/codex-design-review.md` | [Codex design review](https://app.notion.com/p/3fbd61481c7b81e7b860ff614d35537b) |
| `docs/research-2026-10/data` | [Data](https://app.notion.com/p/3fbd61481c7b814e8fddf9c1f8b22a48) (2 parts) |
| `docs/research-2026-10/design-reference-25-games.md` | [Design reference 25 games](https://app.notion.com/p/3fbd61481c7b8151907aea6c54af3db0) (2 parts) |
| `docs/research-2026-10/lighter-game` | [Lighter game](https://app.notion.com/p/3fbd61481c7b811296c9feef8b418403) (6 parts) |
| `docs/research-2026-10/README.md` | [Research overview](https://app.notion.com/p/3fbd61481c7b8190851df9455f8eb9b8) |

## Research notes

| Old location | Notion page |
| --- | --- |
| `docs/research-2026-10/notes/README.md` | [Research notes overview](https://app.notion.com/p/3fbd61481c7b81ea9a09e3da527611b9) |
| `docs/research-2026-10/notes/art-audit` | [Research notes: art audit](https://app.notion.com/p/3fbd61481c7b817fa691caf95cfd5a87) |
| `docs/research-2026-10/notes/ci-builds` | [Research notes: ci builds](https://app.notion.com/p/3fbd61481c7b81719e17d7c56a2825e3) (2 parts) |
| `docs/research-2026-10/notes/deps` | [Research notes: deps](https://app.notion.com/p/3fbd61481c7b813bbd99df990a9002d9) |
| `docs/research-2026-10/notes/lighter-game-baseline` | [Research notes: lighter game baseline](https://app.notion.com/p/3fbd61481c7b81a9a497d54b9b82f58c) |
| `docs/research-2026-10/notes/logic` | [Research notes: logic](https://app.notion.com/p/3fbd61481c7b8169afc0c0f632990639) |
| `docs/research-2026-10/notes/notion` | [Research notes: notion](https://app.notion.com/p/3fbd61481c7b8167b581c6eb81b3948e) |
| `docs/research-2026-10/notes/perf-audit` | [Research notes: perf audit](https://app.notion.com/p/3fbd61481c7b819dae0dd10aaef66857) |
| `docs/research-2026-10/notes/pull-requests` | [Research notes: pull requests](https://app.notion.com/p/3fbd61481c7b8189bdb9cae505e810d6) |
| `docs/research-2026-10/notes/review-pages` | [Research notes: review pages](https://app.notion.com/p/3fbd61481c7b81508e2dd3feb5f532e2) (4 parts) |
| `docs/research-2026-10/notes/reviews` | [Research notes: reviews](https://app.notion.com/p/3fbd61481c7b816e97dcc307f7832b6d) |
| `docs/research-2026-10/notes/studio-logo` | [Research notes: studio logo](https://app.notion.com/p/3fbd61481c7b8125aa13da3a028dec07) |
