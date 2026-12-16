# Godot project

For a new menu or gameplay screen, follow the [interface design system](ui/README.md). Check the shortest supported landscape layout with touch enabled, including the last scrollable row and the route back. For machinery, review a closed, releasing and open view at player scale with WOLF in the shot.

Read the current handoff in the [WOLF//OVERRIDE project hub](https://app.notion.com/p/3e6d61481c7b818b9a39d4641d781bdb) before story or gameplay work. Cold launch runs `scenes/studio_logo.tscn`. It loads the title shell and both rooms. Play opens three local save slots. An empty slot starts the charging bay.

- Keep the [asset register](assets/manifest.json) and licence texts for the retired prototype. Historical paths resolve at commit `b4d15656`.
- Keep the existing player save files intact. The opening uses separate files for its three versioned checkpoints and for preferences. A confirmed deletion clears only the selected opening slot.
- Use the pinned Godot version. Run `scripts/check-game.sh` from the repository root to check startup headlessly. Nathanial handles hands-on play and device checks.
- Start new Node scripts with the project’s **WOLF//OVERRIDE Script** template in Godot’s Create Script dialog. Replace the opening `##` comment with the script’s purpose and contract. Use the same comment when writing a script by hand.

Use the [Godot interface guide](ui/README.md) for menu typography, control variants, input focus, display safe areas and audio routing.

The [charging bay prop sources](../../art/props/README.md) include the layered paintings and their export commands. Edit the source as well as supplying the runtime PNGs.
