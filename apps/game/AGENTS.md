# Godot project

Read the [current handoff](../../docs/next-session.md) before story or gameplay work. Cold launch runs `scenes/studio_logo.tscn`. It loads the title shell and both rooms. Begin opens the charging bay.

- Keep the [asset register](assets/manifest.json) and licence texts for the retired prototype. Historical paths resolve at commit `b4d15656`.
- Keep the existing player save files intact. The opening stores its preferences separately and writes no story progress.
- Use the pinned Godot version. Run `scripts/check-game.sh` from the repository root to check startup headlessly. Nathanial handles hands-on play and device checks.
