# WOLF//OVERRIDE story reset

The full game targets roughly three hours. Nathanial's story decisions for the opening are in the [decision log](decisions.md) (November 30 and December 1, 2026).

What the build shows today: the engineer repairs WOLF's charging contact and finds a blocked order in the fault log, targeting the council chair and signed by the Director. On the wall screen the Director gives his motive and tells the engineer to delete the log. The engineer leaves for the workshop radio to warn her. Over the radio the Director orders WOLF to kill the engineer and opens the cage. WOLF refuses by cutting the call at the intercom switch, leaves the cage on his own and follows the engineer to the workshop, where the facility locks down. Once WOLF settles, the engineer can use the emergency radio from anywhere in the workshop.

The trust beat starts when WOLF pulls back during the repair. The engineer pauses and waits for him to return to the pad before finishing.

## First opening playtest

Run the project in `apps/game` with Godot 4.7.2. The MrDemonWolf, Inc. studio ident shows loading progress on launch. Choose **Play** on a first visit or **Save slots** with a readable game, then an empty slot to see the game title over the bay. Settings and Credits are available from the title and pause menus. The opening plays through WOLF’s choice to stay in the workshop. When WOLF pauses in the doorway, move the engineer with the Left and Right arrows, A and D, the left stick or D-pad, or the touch arrows. Esc, controller Start/Menu or B, or Android Back pauses; in menus Esc, B and Android Back go back one level.

The selected slot saves at the start of the bay, at the workshop doorway and when WOLF settles. Once you can walk, stopping or pausing saves the engineer’s position. Finishing the first manual radio call saves the replay prompt for that slot. Older slots without a completed call still show the amber marker. Use **Continue** on the title to resume the latest readable checkpoint or choose a different game under **Save slots**. **Delete save** asks for confirmation and clears that slot.

Supported playtest targets and input instructions are in [Play the opening](../apps/docs/content/docs/get-game.mdx). No hands-on playtest result is recorded yet; the recorded checks are headless tests, rendered stills, exports and phone installs.

PR #157 builds on the original workshop greybox. WOLF charges wirelessly between two fixed glazed walls. The grille at the left end lifts after the crossbolt retracts. WOLF backs out, then turns in the aisle. Check whether the lock release, open threshold and WOLF’s refusal read as three distinct actions on the phone. In the workshop, WOLF pauses in the doorway, walks in, looks back at the closing shutter and settles on a timer; the engineer's position does not change what he does. The engineer's walk ends a small gap short of wherever WOLF stands (`walk_max()` in `workshop.gd`): the whole room is open while he waits in the doorway, the engineer backs away ahead of him as he walks in, still facing him unless the player walks away, and the lane ends about x 438 once he settles, so they never walk through him. Older saves resume where they were unless that spot is inside or past WOLF. Whether WOLF should react to where the engineer stands is open for Nathanial. The workshop has captioned dialogue. When the radio marker appears, press Enter, Space or controller A, or tap the radio. The engineer walks to the receiver. Walking becomes available again after the call. The next story beat remains open. On the first hands-on pass, watch for the earliest moment when Nathanial hesitates or reads WOLF's action differently than intended.

## Lessons for the next playable scene

1. Draw the room around the action. Nathanial’s November corridor review identified exposed pipe ends and floating station labels. In the archived bypass frame, the label and button prompt are clearer than the physical connection between the wheel and door. Sketch the wall, pipe run, hand-height control and light source together. Review one frame at player scale before commissioning more art.
2. Make the physical action carry the story. Try a greybox where the player can tell what WOLF chose from what he does. Record where Nathanial first hesitates and what he thinks happened before adding a tutorial or another station.
3. Keep proof specific. A scripted route can verify that the engineer gets through a door alone. A still can show whether a control is visible. Nathanial playing the scene on a separate save is how to learn whether the choice reads and feels worthwhile.

## Recovery and evidence

The review started on clean main at [b4d15656](https://github.com/MrDemonWolf/wolf-override/tree/b4d15656eb6313c81623cf7ecd04aed91dd658ba), the merge of PR #154. That tree contains the complete previous prototype and its [October handoff](https://github.com/MrDemonWolf/wolf-override/blob/b4d15656eb6313c81623cf7ecd04aed91dd658ba/docs/next-session.md). For a read-only look at an old file, use `git show b4d15656:path/to/file`.

Astra reviewed the runtime dependencies, repo records and connected Notion hierarchy. All 93 pages linked from the repo notes index were among the 384 retrieved. Close reading focused on the hub, canon, play notes and handoff. Attachments and discussions were outside this pass. The short canon page lags the AI reference on the engineer’s prior work, and the Build Plan still describes already-merged work as open. Use dated owner decisions for the former and Git history for the latter. Existing stills and November play reports informed the review. The review added no new hands-on, export or device evidence. The November 17 local receipts and previews are in `.work/handoff-2026-11-17/` on Nathanial's Mac.

Find the project log in [Notion](https://app.notion.com/p/3e6d61481c7b810d956eef52c00f76ec) and the original design sources in the [notes index](NOTES.md). Older briefs, alternate story outlines and UI implementation queues are reference material. The rewrite's plot so far is the set of dated decisions in the [decision log](decisions.md); everything past the workshop is still open.

The reset passed headless Godot 4.7.2 import and startup, macOS and Windows debug packaging, plus the public site's type checks, tests and static export. Headless browser checks covered the landing page, project guide and press page at phone and desktop widths. Those results describe the reset snapshot.
