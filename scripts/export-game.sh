#!/usr/bin/env bash
# Export the Apple silicon, Windows x64 and Windows ARM64 debug test builds and package each as one zip with its licence notices.
# Usage: scripts/export-game.sh OUTPUT_DIR
#   GODOT_BIN     the godot binary (default: godot on PATH); must be 4.7.2 to match the templates
#   GODOT_HOME    the isolated Godot data home holding the export templates; it is filled with
#                 scripts/get-export-templates.sh when they are missing (default: a temporary folder)
#   GODOT_TEMPLATE_ARCHIVE optionally reuse a local, checksum-verified upstream template .tpz
#   BUILD_COMMIT  the commit named in the zips (default: the checked-out commit)
#   EXPORT_TIMEOUT seconds an import pass or an export may take (default: 600)
# Writes wolf-override-{macos,windows,windows-arm64}-debug-<commit>.zip and logs in OUTPUT_DIR/logs/.
# Also rebuilds apps/game/.export-templates/macos-arm64.zip, the Apple silicon template the macOS preset reads.
set -euo pipefail

out="${1:?usage: scripts/export-game.sh OUTPUT_DIR}"
root="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=scripts/godot-helpers.sh
source "$root/scripts/godot-helpers.sh"
godot="${GODOT_BIN:-godot}"
limit="${EXPORT_TIMEOUT:-600}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
logs="$out/logs"
mkdir -p "$logs"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

cd "$root"
commit="${BUILD_COMMIT:-$(git rev-parse HEAD)}"
short="${commit:0:7}"
godot_home="${GODOT_HOME:-$work/godot-home}"
"$root/scripts/get-export-templates.sh" "$godot_home"
template_dir="$(godot_template_dir "$godot_home")"
# The arm64 preset expects a .arm64 template binary. Upstream ships both architectures
# in a single .universal executable. Prepare the Apple slice, with the Mac icon catalog,
# before Godot signs the app. The preset reads it from res://.export-templates/, a
# git-ignored folder Godot's resource scan skips (it starts with a dot) and that, unlike
# the .godot cache, survives a cache reset; apps/game/apple-icons/README.md explains how an
# editor export gets it. Rebuilt on every run so it always carries the current Assets.car.
python3 -I "$root/scripts/package_test_build.py" macos-template "$template_dir/macos.zip" \
  "$root/apps/game/.export-templates/macos-arm64.zip"
isolate_godot_home "$godot_home"

notices="$work/notices"
fetch_export_notices "$notices"

import_game "$godot" "$logs" "$limit"

# export_and_package PLATFORM PRESET FILENAME: isolate each export, including its console wrapper.
export_and_package() {
  local platform="$1" preset="$2" target="$work/$1/$3"
  mkdir -p "$work/$platform"
  export_preset "$godot" "$limit" "$preset" "$target" "$logs/export-$platform.log"
  python3 -I "$root/scripts/package_test_build.py" "$platform" "$target" \
    "$out/wolf-override-$platform-debug-$short.zip" "$notices" "$commit"
}

export_and_package macos "macOS" WOLF-OVERRIDE.zip
export_and_package windows "Windows Desktop" WOLF-OVERRIDE.exe
export_and_package windows-arm64 "Windows Desktop ARM64" WOLF-OVERRIDE.exe
ls -l "$out"/wolf-override-*-debug-"$short".zip
