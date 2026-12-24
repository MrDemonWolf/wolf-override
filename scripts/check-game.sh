#!/usr/bin/env bash
# Import and exercise the playable opening using headless Godot with isolated user data. A run fails on
# any Godot error or object leaked at exit, and the script first proves it can see a single leak and that
# the game's clean quit needs its wait for the audio mixer.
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
# Run a headless entry point and fail even if a Godot script error or a leak leaves the process status at zero.
check_runtime() {
  local name="$1"
  shift
  if ! godot_run_logged "$logs/$name.log" bounded "$limit" "$godot" --headless --path apps/game "$@"; then
    echo "Godot $name failed. Check the diagnostics above." >&2
    return 1
  fi
}
# Prove the log check against the pinned binary before trusting it: a throwaway project that leaks
# exactly one Node, and does nothing else, must fail it. One leak is the case a plural-only pattern once
# let through, and a Godot upgrade that rewords the warning fails here instead of passing every leak
# silently. The probe must also run without errors: an error line would satisfy godot_log_failed on its
# own, so a broken probe could hide a leak pattern that no longer matches.
check_leak_gate() {
  local probe="$work/leak-probe"
  mkdir -p "$probe"
  echo 'config_version=5' > "$probe/project.godot"
  cat > "$probe/leak_one.gd" <<'GDSCRIPT'
extends SceneTree
## Leaks one Node on purpose so scripts/check-game.sh can confirm its log check sees it.


func _initialize() -> void:
	Node.new()
	quit()
GDSCRIPT
  local log="$logs/leak-probe.log"
  bounded "$limit" "$godot" --headless --path "$probe" --script res://leak_one.gd > "$log" 2>&1 || true
  if grep -qE "$godot_error_lines" "$log"; then
    cat "$log" >&2
    echo "The leak probe itself failed, so it proves nothing about the leak check. See its log above." >&2
    return 1
  fi
  if ! godot_log_failed "$log"; then
    cat "$log" >&2
    echo "The Godot log check missed a single leaked object. Update godot_leak_lines in scripts/godot-helpers.sh." >&2
    return 1
  fi
}
check_leak_gate
export WOLF_TEST_USER_ROOT="$work/home"
# The ident run uses ident_args in real time; the others fix simulation at 60 frames per second.
ident_args=(--script res://tests/opening_test.gd -- --close-at-ident)
runtime_args=(--fixed-fps 60 --script res://tests/opening_test.gd)
# check_quit_waits_for_mixer NAME SOUND ARGS...: prove the leak check guards the game's wait for the mixer.
# The test run ARGS gets --skip-mixer-wait, a broken copy of MixerSync.stop_sounds_and_quit (made in memory)
# that quits without that wait. Its exit must leak SOUND, a stream and its playback, and nothing else: any
# script error, failed expectation, other ERROR line or other resource fails this check. The test leaves
# just after a mix callback, so the mixer cannot release the sound by luck. The filters after a pipe read
# all their input (no -q), so pipefail never sees an early reader's SIGPIPE.
check_quit_waits_for_mixer() {
  local log="$logs/$1-without-wait.log" sound="res://assets/audio/$2"
  shift 2
  bounded "$limit" "$godot" --headless --verbose --path apps/game "$@" --skip-mixer-wait > "$log" 2>&1 || true
  if grep -qE 'SCRIPT ERROR|Parse Error|^FAIL' "$log" ||
     grep -E '^ERROR:' "$log" | grep -vxF 'ERROR: 1 resources still in use at exit.' > /dev/null ||
     grep -E '^Resource still in use:' "$log" | grep -vxF "Resource still in use: $sound (AudioStreamWAV)" > /dev/null ||
     grep -E '^Leaked instance:' "$log" | grep -vE '^Leaked instance: AudioStream(PlaybackWAV|WAV):' > /dev/null ||
     ! grep -qF 'WARNING: 2 ObjectDB instances were leaked at exit' "$log" ||
     ! grep -qxF "Resource still in use: $sound (AudioStreamWAV)" "$log"; then
    cat "$log" >&2
    echo "Quitting without the mixer wait did not leak $sound alone, so the leak check may miss a broken quit. See the log above." >&2
    return 1
  fi
}
# The boot process starts the configured main scene, checks the title and its music, then leaves by
# Android Back on the title. The settings process closes the window in Settings while its test tone plays,
# in a user directory of its own: moving a fader saves the preferences, and the opening run expects none.
# The ident process freezes the loading scene after its resource request and closes the window while
# the first-launch cue is in the mixer. The opening process runs
# the interactive route and ends by closing the window mid-walk. All of them quit through
# MixerSync.stop_sounds_and_quit, so a sound it fails to release fails them.
check_runtime boot "${runtime_args[@]}" -- --boot-only
(
  isolate_godot_home "$work/settings-home"
  export WOLF_TEST_USER_ROOT="$work/settings-home"
  check_runtime settings "${runtime_args[@]}" -- --boot-only --close-in-settings
)
check_quit_waits_for_mixer boot title-theme.wav "${runtime_args[@]}" -- --boot-only
check_runtime ident "${ident_args[@]}"
check_quit_waits_for_mixer ident studio-ident.wav "${ident_args[@]}"
# Boot the game itself, without the test script, the way the Windows startup job boots the exported build.
if ! godot_boot_check "$logs/boot-check.log" bounded "$limit" "$godot" --path apps/game; then
  echo "The game's own boot check failed. Check the diagnostics above." >&2
  exit 1
fi
check_runtime opening "${runtime_args[@]}"
check_runtime repair --fixed-fps 60 --script res://tests/repair_test.gd
echo "Passed headless import, startup, clean quit, opening and repair routes, and changelog checks."
