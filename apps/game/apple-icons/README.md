# Apple app icon

Open WolfIcon.icon in Icon Composer. Its two vector layers are the approved wolf mark split in two, in the for-dark-bg colours that suit the navy fill:

- **Wolf armour** is the front group, so the head covers the ring exactly as it does in `apps/docs/public/wolf-override-mark.svg`.
- **Signal ring** is the back group, stroked `#8BE3FF`.

Icon Composer draws the first group in `icon.json` in front. Keep that order, and check the result against the approved mark before committing.

Xcode builds the iPhone and iPad renditions from this package.

After editing the artwork, rebuild the checked-in Mac catalog and legacy icon on a Mac with Xcode 26 or later. Run from this folder:

```sh
xcrun actool WolfIcon.icon --compile macos --platform macosx --target-device mac --minimum-deployment-target 12.0 --app-icon WolfIcon --output-partial-info-plist /tmp/wolf-icon-info.plist
```

The desktop exporter uses these files before signing so Linux CI can package the same Mac icon. The .gdignore keeps the design files outside the game resource pack.

## Mac template for editor exports

The macOS preset builds for Apple silicon only. Godot's official template ships one universal executable, so the preset reads a prepared template instead: `apps/game/.export-templates/macos-arm64.zip`. It holds the arm64 slice and this folder's `macos/Assets.car`. Git ignores it, and it lives outside the `.godot` cache, so clearing the cache keeps it.

- `scripts/export-game.sh` rebuilds it on every run.
- Without it, an export from the editor stops with "Custom debug template not found".
- To build only the template, install the official 4.7.2 templates, then run from the repository root:

```sh
python3 scripts/package_test_build.py macos-template "$HOME/Library/Application Support/Godot/export_templates/4.7.2.stable/macos.zip" apps/game/.export-templates/macos-arm64.zip
```

On Linux the official templates are in `~/.local/share/godot/export_templates/4.7.2.stable/`. Build the template again after rebuilding `Assets.car`.
