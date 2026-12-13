# WOLF//OVERRIDE game quality guide

This is the public, spoiler-safe guide for people and coding agents working on the game. `PRIVATE_AGENTS.md`, `PROJECT_CONTEXT.md` and the records under `docs/` hold provisional story and design decisions (design notes and research live in Notion, indexed in `docs/NOTES.md`); they are tracked here. Later approved discoveries may appear in their authored gameplay scenes, but keep them out of the opening, marketing, public guide copy and unrelated build output.

## Build a playable scene, not a longer status message

For each bounded gameplay change, identify the player's immediate goal, the action they can take, the response they can see or hear, and the resulting state. When WOLF helps, disagrees or refuses, show an authored action or reaction as well as dialogue. Keep him independent and keep an engineer-only path through essential objectives.

- Make each interactive station recognizable before the player presses a key. Pair color with a label, shape or motion; show idle, available and completed states where those distinctions matter.
- Tie feedback to real state changes. Use a small number of coherent reactions such as a contact light, seal motion, copy confirmation or room transition. Do not show fake loading, progress or consequences.
- Let players read consequential dialogue and choices at their own pace. Keep controls and text readable over the scene. Do not make trust, identity or refusal remove essential controls.
- Style the public site mostly with Tailwind CSS (`@theme` tokens and utilities); avoid adding new bespoke CSS classes.
- Give every interactive control a visible keyboard or controller focus indicator inside its borders. Make Pause and Back work during player-paced dialogue.
- Give a chapter beat a beginning, escalation and short aftermath. Preserve quiet moments that let the engineer and WOLF feel present together. Do not add a new system merely to dress up one scene.
- Use the existing Godot 4.7 project, typed GDScript, built-in nodes and InputMap. Add audio or art only with source and rights status in `apps/game/assets/manifest.json`; do not invent credits for people, music or tools that were not involved.

## Review the whole action before handing over a build

For changes to art, animation or framing, capture the same moments before and after with [the off-screen renderer](tools/render/README.md). Inspect the images at play size. Include the approach, contact, release and recovery, plus the frames on either side of a pose change or camera cut.

- **Scale and depth.** Keep the engineer, WOLF and equipment at a consistent scale across rooms. Use the camera for close-ups. In illustrated 2D scenes, keep moving reflections and background layers separate from the surfaces actors touch.
- **Physical contact.** Trace the head, hands, boots, paws and carried objects through the action. Check both sides of a doorway. Leave clearance around hardware and make sure a hand or paw reaches the control before it moves.
- **Visual focus.** Check that the player can see who is speaking, what changed and where to look next. Fit portraits inside their displays without stretching them. Clear obsolete overlays before the next shot.
- **Small screens.** Compare desktop, 667×375 and wide landscape phone views. Show the real HUD and a long caption at both text sizes. Check that reduced motion and low power still communicate the action.

Fix visible problems and render the affected moments again. Add a regression check for measurable faults such as clearance or clipping. Include matched views in the handoff and flag any movement that still needs hands-on review.

When a second reviewer would help, give them the rendered sequence and ask where the action becomes unclear. Assign one editor per file and check the combined result before reporting it.

## Prove what the player experiences

Run the relevant headless checks after code changes. For a claim about movement, pacing, readability, controls or WOLF's behavior, the affected route must also be played by hand with a separate test save. Nathanial does that play; coding agents never open a Godot or game window on his Mac and use `godot --headless` and `tools/render/render.sh` instead. Record what was observed and which paths remain unplayed. A still render or headless test does not prove game feel. Exports and devices need their own checks.

Keep public copy accurate about what is playable today. Nathanial Henniges originated the game and core story; research informs craft and does not replace that credit. Detailed story drafts stay in Notion and the tracked agent files.

Credit Nathanial's original concept, core story and creative vision explicitly. Add outside research to both in-game credits and the public source list only after consulting it; say what it informed. Keep reviewed suggestions distinct from implemented features. Referenced developers are research sources, not project contributors or endorsers.

## Craft references

Keep the public docs in `apps/docs/content/docs` in sync with the playable source build as it changes. For player-facing updates, review and update the relevant beginner tutorial, controls/settings/save guides, and chapter walkthrough. Add a spoiler-light first-play explanation when a new core mechanic needs onboarding; keep puzzle solutions clearly labeled as spoilers. Update the public website changelog for implemented changes: add one-line bullets under **Next version (in development)** in the same pull request, keep each line's honesty note (what was approved, what was not played by hand or tried on a device), and leave long detail for the version's Full notes block. Versions are development versions (`0.MINOR.0`, one per milestone, the number in `apps/game/project.godot`), not releases; distinguish source changes from downloadable releases and keep private plot drafts out. Keep credits, references, tools, asset rights, and legal pages accurate when those details change. Link new or moved guide pages from the docs index or relevant topic page so players can find them.

Before finishing a gameplay or docs task, check that links and claims match the current source build, run the docs checks/build when docs change, and include docs/changelog updates with the implementation when player-facing behavior changed.

- [Game Accessibility Guidelines: identify interactive elements](https://gameaccessibilityguidelines.com/give-a-clear-indication-that-interactive-elements-are-interactive/) and [player-paced text](https://gameaccessibilityguidelines.com/allow-players-to-progress-through-text-prompts-at-their-own-pace/)
- [Fumito Ueda on companion storytelling in *The Last Guardian*](https://blog.playstation.com/2016/06/21/the-last-guardian-5-storytelling-secrets/)
- [Godot 4.7 animation tracks](https://docs.godotengine.org/en/4.7/tutorials/animation/animation_track_types.html)
- [IGDA game crediting guidelines](https://igda.org/resources-archive/igda-game-crediting-guidelines-10-1-march-2023-update/)
