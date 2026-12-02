#!/usr/bin/env python3
"""Attach the shared Icon Composer package to a freshly exported Godot Xcode project.

Usage: python3 -I scripts/add_ios_icon.py PATH.xcodeproj
scripts/export-mobile.sh ios runs it after the Xcode export. No environment variables;
Python 3 standard library only. Edits PATH.xcodeproj/project.pbxproj in place and copies
apps/game/apple-icons/WolfIcon.icon beside it.
"""
import shutil
import sys
from pathlib import Path

if len(sys.argv) != 2 or not sys.argv[1].endswith(".xcodeproj"):
    sys.exit("Usage: python3 -I scripts/add_ios_icon.py PATH.xcodeproj (the project Godot's iOS export wrote)")
project = Path(sys.argv[1])
pbx = project / "project.pbxproj"
source = Path(__file__).resolve().parents[1] / "apps/game/apple-icons/WolfIcon.icon"
# Godot generates four references for the splash and legacy icon catalog. Give the
# independent Composer resource matching file, build, group and resources-phase entries.
lines = pbx.read_text().splitlines(keepends=True)
out = []
count = 0
for line in lines:
    out.append(line.replace("ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;", "ASSETCATALOG_COMPILER_APPICON_NAME = WolfIcon;"))
    if "/* Images.xcassets" in line:
        out.append(line.replace("Images.xcassets", "WolfIcon.icon").replace("folder.assetcatalog", "folder.iconcomposer.icon")
                   .replace("D07CD44E1C5D589C00B7FB28", "AB0110010000000000000001")
                   .replace("D07CD44D1C5D589C00B7FB28", "AB0110010000000000000002"))
        count += 1
if count != 4 or not any("APPICON_NAME = WolfIcon;" in line for line in out):
    sys.exit("Unexpected Godot Xcode project structure; check the icon references.")
shutil.copytree(source, project.parent / project.stem / source.name)
pbx.write_text("".join(out))
