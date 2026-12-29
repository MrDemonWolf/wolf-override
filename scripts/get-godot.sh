#!/usr/bin/env bash
# Download and checksum the pinned Godot editor used by headless project and export checks.
# Usage: scripts/get-godot.sh DIR on an x86_64 Linux or Apple silicon macOS build host.
# Print the executable path; in GitHub Actions, write GODOT_BIN to GITHUB_ENV for later steps.
# GITHUB_ACTIONS keeps the verified archive for the post-job cache save.
set -euo pipefail

dir="${1:?usage: scripts/get-godot.sh DIR}"
root="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=scripts/godot-helpers.sh
source "$root/scripts/godot-helpers.sh"

release="Godot_v${godot_release}"
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64)
    asset="${release}_linux.x86_64"
    executable="$asset"
    sha256="cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4"
    ;;
  Darwin-arm64)
    asset="${release}_macos.universal"
    executable="Godot.app/Contents/MacOS/Godot"
    sha256="c58a24e31d720be9d62f60cb5627c4e695fb72f21b0cfe1bc9ccaa9a3b3ba63e"
    ;;
  *) echo "No pinned editor for this build host." >&2; exit 1 ;;
esac
url="https://github.com/godotengine/godot-builds/releases/download/${godot_release}/$asset.zip"

mkdir -p "$dir"
dir="$(cd "$dir" && pwd)"
# A corrupt cache entry must never reach unzip. Retry once from the pinned release.
verify_editor_archive() {
  printf '%s  %s\n' "$sha256" "$dir/godot.zip" | sha256_check
}
if [[ ! -f "$dir/godot.zip" ]] || ! verify_editor_archive; then
  curl --fail --location --retry 3 --silent --show-error "$url" -o "$dir/godot.zip"
  verify_editor_archive
fi
unzip -q -o "$dir/godot.zip" -d "$dir"
if [[ -z "${GITHUB_ACTIONS:-}" ]]; then rm -f "$dir/godot.zip"; fi
godot_bin="$dir/$executable"
chmod +x "$godot_bin"
"$godot_bin" --version
if [ -n "${GITHUB_ENV:-}" ]; then
  echo "GODOT_BIN=$godot_bin" >> "$GITHUB_ENV"
fi
echo "$godot_bin"
