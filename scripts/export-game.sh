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
# in a single .universal executable. Prepare the Apple slice before Godot signs the app.
python3 -I "$root/scripts/package_test_build.py" macos-template "$template_dir/macos.zip" \
  "$root/apps/game/.godot/desktop-templates/macos-arm64.zip"
isolate_godot_home "$godot_home"

# Licence notices shipped beside each build: Godot engine and third-party notices pinned to 4.7.2.
notices="$work/notices"
mkdir -p "$notices"
curl --fail --location --retry 3 --silent --show-error \
  https://raw.githubusercontent.com/godotengine/godot/4.7.2-stable/LICENSE.txt -o "$notices/GODOT_LICENSE.txt"
curl --fail --location --retry 3 --silent --show-error \
  https://raw.githubusercontent.com/godotengine/godot/4.7.2-stable/COPYRIGHT.txt -o "$notices/GODOT_COPYRIGHT.txt"
(cd "$notices" && sha256_check <<'SUMS'
b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80  GODOT_LICENSE.txt
cb1980c88089573bcacd7221d777c689bb8bbd778799f24c27fca0fe5f774d6d  GODOT_COPYRIGHT.txt
SUMS
)

import_game "$godot" "$logs" "$limit"

# Godot prints this, as a plain line rather than a WARNING, when an export needs ICU line-breaking data
# (a Chinese, Japanese, Korean or Thai translation is registered) and the templates lack
# icudt_godot.dat: it then packs the editor's own copy, which may not match the template's ICU version.
icu_fallback='Using editor embedded text server data'

# export_preset PRESET PATH LOG: a debug export that must finish cleanly. Godot exits 0 even when an
# export "completed with warnings" (a failed macOS signature is only a warning), so the log decides; the
# ICU fallback above fails it too.
export_preset() {
  local rc=0
  bounded "$limit" "$godot" --headless --path apps/game --export-debug "$1" "$2" > "$3" 2>&1 || rc=$?
  if [ "$rc" -eq 124 ]; then
    echo "The $1 export did not finish within ${limit}s (see $3)" >&2
    return 1
  fi
  if [ "$rc" -ne 0 ] || grep -qE "$godot_error_lines|completed with warnings|^WARNING:|$icu_fallback" "$3"; then
    echo "The $1 export failed or reported problems (see $3):" >&2
    grep -E "$godot_error_lines|completed with warnings|^WARNING:|$icu_fallback" "$3" >&2 || true
    return 1
  fi
}

# export_and_package PLATFORM PRESET FILENAME: isolate each export, including its console wrapper.
export_and_package() {
  local platform="$1" preset="$2" target="$work/$1/$3"
  mkdir -p "$work/$platform"
  export_preset "$preset" "$target" "$logs/export-$platform.log"
  python3 -I "$root/scripts/package_test_build.py" "$platform" "$target" \
    "$out/wolf-override-$platform-debug-$short.zip" "$notices" "$commit"
}

export_and_package macos "macOS" WOLF-OVERRIDE.zip
export_and_package windows "Windows Desktop" WOLF-OVERRIDE.exe
export_and_package windows-arm64 "Windows Desktop ARM64" WOLF-OVERRIDE.exe
ls -l "$out"/wolf-override-*-debug-"$short".zip
