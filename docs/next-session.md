# WOLF OVERRIDE story reset

PR #155 merged the reset. Nathanial has begun exploring the opening in conversation with Astra. Keep the story ideas and dialogue there while working on gameplay and room design.

## Next gameplay design pass

Test one room in greybox. Give it two clear areas, an arrival threshold and a work area, with an unobstructed route between them. Frame both at player scale before adding props.

1. Hand control to the engineer with the threshold already visible. Walking up, stopping or stepping back should all work immediately.
2. Have the companion approach the work area independently. A change of stance can invite a single contextual interaction. Waiting or backing away leaves the invitation available.
3. Show the result on the object itself. Let the player move again immediately. Pair any sound cue with visible movement.
4. During the first hands-on test, ask the player where they thought they could go, what invited them to act and who initiated the interaction. Use the first point of confusion to revise the layout.

This is a design proposal. The empty scene remains the implementation baseline. The [archived decisions](archive/prototype-decisions.md) preserve the previous storyline.

## Current foundation

- Nathanial chose a bare Godot project. It opens a single empty scene at `apps/game/scenes/main.tscn`. The previous chapter, art, dialogue, title, settings, and gameplay tools are in the prototype baseline below.
- The repository keeps the name, Nathanial's authorship, credits, license, full asset register and matching engine pin. Review individual prototype files at the baseline if a later scene needs a particular idea or implementation.
- The empty scene has no save code. Use a separate save filename for the next playable build when it needs one.
- Run `scripts/check-game.sh` to verify setup and startup. Run the public docs checks when editing the site.

## Lessons for the next playable scene

1. Draw the room around the action. Nathanial’s November corridor review identified exposed pipe ends and floating station labels. In the archived bypass frame, the label and button prompt are clearer than the physical connection between the wheel and door. Sketch the wall, pipe run, hand-height control and light source together. Review one frame at player scale before commissioning more art.
2. Make the physical action carry the story. Try a greybox where the player can tell what WOLF chose from what he does. Record where Nathanial first hesitates and what he thinks happened before adding a tutorial or another station.
3. Keep proof specific. A scripted route can verify that the engineer gets through a door alone. A still can show whether a control is visible. Nathanial playing the scene on a separate save is how to learn whether the choice reads and feels worthwhile.

## Recovery and evidence

The review started on clean main at [b4d15656](https://github.com/MrDemonWolf/wolf-override/tree/b4d15656eb6313c81623cf7ecd04aed91dd658ba), the merge of PR #154. That tree contains the complete previous prototype and its [October handoff](https://github.com/MrDemonWolf/wolf-override/blob/b4d15656eb6313c81623cf7ecd04aed91dd658ba/docs/next-session.md). For a read-only look at an old file, use `git show b4d15656:path/to/file`.

Astra reviewed the runtime dependencies, repo records and connected Notion hierarchy. All 93 pages linked from the repo notes index were among the 384 retrieved. Close reading focused on the hub, canon, play notes and handoff. Attachments and discussions were outside this pass. The short canon page lags the AI reference on the engineer’s prior work, and the Build Plan still describes already-merged work as open. Use dated owner decisions for the former and Git history for the latter. Existing stills and November play reports informed the review. The review added no new hands-on, export or device evidence. The November 17 local receipts and previews are in `.work/handoff-2026-11-17/` on Nathanial's Mac.

Find the project log in [Notion](https://app.notion.com/p/3e6d61481c7b810d956eef52c00f76ec) and the original design sources in the [notes index](NOTES.md). Older briefs, alternate story outlines and UI implementation queues are reference material. The rewrite has no approved replacement plot yet.

The reset passed headless Godot 4.7.2 import and startup, macOS and Windows debug packaging, plus the public site's type checks, tests and static export. Headless browser checks covered the landing page, project guide and press page at phone and desktop widths. Native execution, iOS and hands-on play still need their own checks when there is a playable scene.
