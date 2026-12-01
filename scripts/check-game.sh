#!/usr/bin/env bash
# Import and exercise the playable opening using headless Godot with isolated user data.
# Usage: scripts/check-game.sh
# GODOT_BIN selects the executable, SUITE_TIMEOUT bounds each command in seconds,
# and CHECK_LOG_DIR preserves the diagnostics outside the temporary work directory.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=scripts/godot-helpers.sh
source "$root/scripts/godot-helpers.sh"
cd "$root"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
logs="${CHECK_LOG_DIR:-$work/logs}"
mkdir -p "$logs"
godot="${GODOT_BIN:-godot}"
limit="${SUITE_TIMEOUT:-120}"
isolate_godot_home "$work/home"

python3 scripts/export_changelog.py --output "$work/changelog.txt"
if ! cmp -s "$work/changelog.txt" apps/game/assets/changelog.txt; then
  echo "Regenerate the changelog with python3 scripts/export_changelog.py" >&2
  exit 1
fi
import_game "$godot" "$logs" "$limit"
# Run a headless entry point and fail even if a Godot script error leaves the process status at zero.
check_runtime() {
  local name="$1"
  shift
  if ! bounded "$limit" "$godot" --headless --path apps/game "$@" > "$logs/$name.log" 2>&1 ||
     grep -qE "$godot_error_lines|instances were leaked at exit" "$logs/$name.log"; then
    cat "$logs/$name.log" >&2
    echo "Godot $name failed. Check the diagnostics above." >&2
    return 1
  fi
}
# The first process starts the configured main scene, waits for title music, then gives
# the real-time mixer its shutdown callbacks. The second process runs the interactive route.
export WOLF_TEST_USER_ROOT="$work/home"
runtime_args=(--fixed-fps 60 --script res://tests/opening_test.gd)
check_runtime boot "${runtime_args[@]}" -- --boot-only
check_runtime opening "${runtime_args[@]}"
echo "Passed headless import, startup, opening route and changelog checks."
