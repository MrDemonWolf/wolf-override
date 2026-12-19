#!/usr/bin/env bash
# Install the official Godot 4.7.2 files used by one platform group into an isolated data home.
# Usage: scripts/get-export-templates.sh GODOT_HOME [desktop|android|play|ios]
# GODOT_TEMPLATE_ARCHIVE optionally supplies a local copy of the pinned upstream .tpz.
# The archive and every extracted file must pass checksum verification before installation.
set -euo pipefail

data_home="${1:?usage: scripts/get-export-templates.sh GODOT_HOME [desktop|android|play|ios]}"
group="${2:-desktop}"
root="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=scripts/godot-helpers.sh
source "$root/scripts/godot-helpers.sh"
dest="$(godot_template_dir "$data_home")"
manifest="$(export_template_manifest "$group")"
if verify_export_templates "$dest" "$group" 2>/dev/null; then
  echo "$group export templates already installed in $dest"
  exit 0
fi

mkdir -p "$dest"
stage="$(mktemp -d "$dest/.install.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
archive="${GODOT_TEMPLATE_ARCHIVE:-}"
if [[ -z "$archive" ]]; then
  archive="$stage/templates.tpz"
  curl --fail --location --retry 3 --silent --show-error \
    "https://github.com/godotengine/godot-builds/releases/download/${godot_release}/Godot_v${godot_release}_export_templates.tpz" -o "$archive"
fi
sha512="ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079"
printf '%s  %s\n' "$sha512" "$archive" | sha512_check

entries=()
while read -r _digest filename; do
  entries+=("templates/$filename")
done <<< "$manifest"
unzip -q -j "$archive" "${entries[@]}" -d "$stage"
verify_export_templates "$stage" "$group"
for entry in "${entries[@]}"; do
  mv -f "$stage/${entry##*/}" "$dest/"
done
echo "Installed verified $group templates in $dest"
