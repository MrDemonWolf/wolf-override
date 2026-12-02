# WOLF//OVERRIDE story reset

The full game targets roughly three hours. The opening establishes WOLF as a rescue project, the council chair as the Director’s political target and the engineer as the person who intends to warn her. The Director redirects WOLF to kill the engineer. WOLF refuses and finds the engineer before the facility locks down. The emergency radio is the next proposed playable objective.

## First opening playtest

Run the project in `apps/game` with Godot 4.7.2. The MrDemonWolf, Inc. studio ident shows loading progress on launch. Choose **Play** at the cover menu, then an empty slot to see the game title over the bay. Settings and Credits are available from the title and pause menus. The opening plays through WOLF’s choice to stay in the workshop. When WOLF pauses in the doorway, move the engineer with Left and Right or the touch arrows. Escape pauses or returns to the menu.

The selected slot saves at the start of the bay, at the workshop doorway and when WOLF settles. Once you can walk, stopping or pausing saves the engineer’s position. Select an occupied slot and choose **Continue** to resume. **Delete save** asks for confirmation and clears that slot.

Supported playtest targets and input instructions are in the [player guide](../apps/docs/content/docs/get-game.mdx).

PR #157 builds on the original workshop greybox. WOLF charges wirelessly between two fixed glazed walls. The grille at the right end lifts after the crossbolt retracts. Check whether the lock release, open threshold and WOLF’s refusal read as three distinct actions on the phone. The playtest ends after he looks back at the closing workshop door and settles by choice. The larger story and workshop dialogue are open. On the first hands-on pass, watch for the earliest moment when Nathanial hesitates or reads WOLF's action differently than intended.

## Lessons for the next playable scene

1. Draw the room around the action. Nathanial’s November corridor review identified exposed pipe ends and floating station labels. In the archived bypass frame, the label and button prompt are clearer than the physical connection between the wheel and door. Sketch the wall, pipe run, hand-height control and light source together. Review one frame at player scale before commissioning more art.
2. Make the physical action carry the story. Try a greybox where the player can tell what WOLF chose from what he does. Record where Nathanial first hesitates and what he thinks happened before adding a tutorial or another station.
3. Keep proof specific. A scripted route can verify that the engineer gets through a door alone. A still can show whether a control is visible. Nathanial playing the scene on a separate save is how to learn whether the choice reads and feels worthwhile.

## Recovery and evidence

The review started on clean main at [b4d15656](https://github.com/MrDemonWolf/wolf-override/tree/b4d15656eb6313c81623cf7ecd04aed91dd658ba), the merge of PR #154. That tree contains the complete previous prototype and its [October handoff](https://github.com/MrDemonWolf/wolf-override/blob/b4d15656eb6313c81623cf7ecd04aed91dd658ba/docs/next-session.md). For a read-only look at an old file, use `git show b4d15656:path/to/file`.

Astra reviewed the runtime dependencies, repo records and connected Notion hierarchy. All 93 pages linked from the repo notes index were among the 384 retrieved. Close reading focused on the hub, canon, play notes and handoff. Attachments and discussions were outside this pass. The short canon page lags the AI reference on the engineer’s prior work, and the Build Plan still describes already-merged work as open. Use dated owner decisions for the former and Git history for the latter. Existing stills and November play reports informed the review. The review added no new hands-on, export or device evidence. The November 17 local receipts and previews are in `.work/handoff-2026-11-17/` on Nathanial's Mac.

Find the project log in [Notion](https://app.notion.com/p/3e6d61481c7b810d956eef52c00f76ec) and the original design sources in the [notes index](NOTES.md). Older briefs, alternate story outlines and UI implementation queues are reference material. The rewrite has no approved replacement plot yet.

The reset passed headless Godot 4.7.2 import and startup, macOS and Windows debug packaging, plus the public site's type checks, tests and static export. Headless browser checks covered the landing page, project guide and press page at phone and desktop widths. Those results describe the reset snapshot.
