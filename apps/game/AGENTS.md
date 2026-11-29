# Godot project

Read the [current handoff](../../docs/next-session.md) before story or gameplay work. The entry scene is `scenes/main.tscn`. It opens the title menu, then loads the charging bay and workshop.

- Keep the [asset register](assets/manifest.json) and licence texts for the retired prototype. Historical paths resolve at commit `b4d15656`.
- Keep the existing player save files intact. The opening stores its preferences separately and writes no story progress.
- Use the pinned Godot version. Run `scripts/check-game.sh` from the repository root to check startup headlessly. Nathanial handles hands-on play and device checks.
