# Apple app icon

Open WolfIcon.icon in Icon Composer. The package pairs the vector mascot with a separate navy gradient. The original vector layers remain available as references. Xcode builds the iPhone and iPad renditions from this package.

The active layer is `Assets/Wolf-mascot.svg`. The other layers are historical references. Run `bun run brand:build` at the repository root after changing this vector, the title lettering or the corridor painting. This also refreshes the Android themed icon and verifies both adaptive foregrounds against the circular safe zone.

After editing the Apple artwork, rebuild the checked-in Mac catalog and legacy icon on a Mac with Xcode 26 or later. Run from this folder:

```sh
xcrun actool WolfIcon.icon --compile macos --platform macosx --target-device mac --minimum-deployment-target 12.0 --app-icon WolfIcon --output-partial-info-plist /tmp/wolf-icon-info.plist
```

The desktop exporter uses these files before signing so Linux CI can package the same Mac icon. The .gdignore keeps the design files outside the game resource pack.
