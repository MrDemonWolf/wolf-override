# shellcheck shell=bash
# Shared helpers for the scripts that drive the pinned Godot binary headlessly.
# Source this file from bash; do not run it. The scripts in this folder source it, and so do the
# windows-startup and mobile jobs in .github/workflows/builds.yml.

# Godot uses a dot in editor output and template paths, a dash in release URLs.
godot_version=4.7.2.stable
godot_release="${godot_version%.stable}-stable"

# isolate_godot_home DIR: point Godot's user and editor data at DIR, so a run never touches real saves,
# editor settings or export templates. Godot resolves them from HOME on macOS and XDG_* on Linux.
isolate_godot_home() {
  mkdir -p "$1"
  export HOME="$1" XDG_DATA_HOME="$1/.local/share" XDG_CONFIG_HOME="$1/.config"
}

# bounded SECONDS COMMAND...: run COMMAND, stopping it after SECONDS. Returns the command's status, or
# 124 when it was stopped for running too long. Linux has `timeout`; macOS has none by default (Homebrew's
# coreutils adds `gtimeout`), so fall back to perl, whose alarm survives exec and ends the command.
bounded() {
  local limit="$1" start="$SECONDS" rc=0
  shift
  if command -v timeout >/dev/null 2>&1; then
    timeout --kill-after=10 "$limit" "$@" || rc=$?
  elif command -v gtimeout >/dev/null 2>&1; then
    gtimeout --kill-after=10 "$limit" "$@" || rc=$?
  else
    perl -e 'alarm shift; exec { $ARGV[0] } @ARGV or die "cannot run $ARGV[0]: $!\n"' "$limit" "$@" || rc=$?
  fi
  if [ "$rc" -ne 0 ] && [ $((SECONDS - start)) -ge "$limit" ]; then
    rc=124
  fi
  return "$rc"
}

# Lines Godot prints for errors, script errors and parse errors.
godot_error_lines='^ERROR:|SCRIPT ERROR|Parse Error'
# Lines Godot prints at shutdown when objects outlive the main loop. Godot 4.7.2 words one leak in the
# singular ("1 ObjectDB instance was leaked at exit") and more in the plural ("2 ObjectDB instances were
# leaked at exit"), so match the ending both share; a pattern for the plural alone let one leak through.
godot_leak_lines='leaked at exit'

# godot_log_failed LOG: succeed (status 0) when LOG holds a Godot error, script error, parse error or leak
# at exit. Godot can exit with status 0 after any of these, so every runtime check reads its log as well.
godot_log_failed() {
  grep -qE "$godot_error_lines|$godot_leak_lines" "$1"
}

# godot_run_logged LOG COMMAND...: run COMMAND (a Godot binary and its arguments, optionally wrapped in
# bounded) with its stdout and stderr in LOG. Returns 1 and prints LOG to stderr when COMMAND exits non-zero
# or godot_log_failed finds a failure in LOG; returns 0 otherwise. Capture the streams instead of passing
# --log-file: Godot 4.7.2 closes that file before it reports objects leaked at exit, so the warning reaches
# stdout but never the file. Used by scripts/check-game.sh and godot_boot_check.
godot_run_logged() {
  local log="$1"
  shift
  if ! "$@" > "$log" 2>&1 || godot_log_failed "$log"; then
    cat "$log" >&2
    return 1
  fi
}

# godot_boot_check LOG COMMAND...: boot the game headlessly with `-- --boot-check`, so main.gd waits until
# the title score is in the mixer and then leaves through quit_cleanly, the exit a player's Quit takes.
# COMMAND is a Godot binary with --path, or an exported debug build, plus its arguments, optionally wrapped
# in bounded. Returns 1, printing LOG to stderr, unless the run passes godot_run_logged (so a leak at exit
# fails it), loaded res://scenes/main.tscn and printed main.gd's BOOT_CHECK_PASSED line. Used by
# scripts/check-game.sh and the Windows startup job in builds.yml.
godot_boot_check() {
  local log="$1"
  shift
  godot_run_logged "$log" "$@" --headless --verbose -- --boot-check || return 1
  if ! grep -q "Completed load for: 'res://scenes/main[.]tscn'" "$log" ||
     ! grep -qF "Boot check: the title is up with its score playing; quitting cleanly." "$log"; then
    cat "$log" >&2
    echo "The boot check never reached the title with its score playing." >&2
    return 1
  fi
}

# Import apps/game once from the repository root. Print the Godot log on failure
# so diagnostics survive automatic cleanup of the isolated user directory.
import_game() {
  local godot="$1" logs="$2" limit="$3" version
  if ! version=$(bounded "$limit" "$godot" --headless --version) ||
     [[ "${version}." != "$godot_version."* ]]; then
    echo "Expected Godot $godot_version, got ${version:-no version} from $godot. Set GODOT_BIN to the pinned editor." >&2
    return 1
  fi
  if ! bounded "$limit" "$godot" --headless --path apps/game --import > "$logs/import.log" 2>&1 ||
     grep -qE "$godot_error_lines" "$logs/import.log"; then
    cat "$logs/import.log" >&2
    echo "Godot import failed. Check the project resources." >&2
    return 1
  fi
}

# sha256_check / sha512_check: verify "HASH  FILE" lines on stdin, printing only mismatches. Uses sha*sum
# where it exists (GNU on Linux; recent macOS ships BSD versions with the same -c) and shasum otherwise.
sha256_check() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum -c - > /dev/null; else shasum -a 256 -c - > /dev/null; fi
}
sha512_check() {
  if command -v sha512sum >/dev/null 2>&1; then sha512sum -c - > /dev/null; else shasum -a 512 -c - > /dev/null; fi
}

# godot_template_dir GODOT_HOME: where Godot 4.7.2 looks for export templates under that data home.
godot_template_dir() {
  if [ "$(uname -s)" = "Darwin" ]; then
    echo "$1/Library/Application Support/Godot/export_templates/$godot_version"
  else
    echo "$1/.local/share/godot/export_templates/$godot_version"
  fi
}

# export_template_manifest GROUP: SHA-256 checksums for the unmodified members of the
# pinned Godot 4.7.2 archive. Each platform receives the shared version and ICU data.
export_template_manifest() {
  case "${1:-desktop}" in
    desktop) cat <<'SUMS'
88df5e2e6fee99088699be66e6d42e4da4fb0c5619d054297d755a49558a4792  macos.zip
51498b72b3a237f882ebd7d1787f06a4bc1eaf0572daab93837adcfd3cfdc107  windows_debug_x86_64.exe
5514c7645ee897a01f540d3cf22ede5badf92394521a08bfab66a54d7369e6e6  windows_debug_x86_64_console.exe
37108f059e3650e84ffef6f233ea45df765e9e9bdca1ae1199cf77b913b0228e  windows_debug_arm64.exe
2b1d5d083f25ddfca3399fbe1a44543659b6e636c127da1b0837c3191e927bc6  windows_debug_arm64_console.exe
SUMS
      ;;
    android) echo '59e0073f0fa59f552684a861d8f4266b0b34b488a140d6657eac7dd70d1a0a0d  android_debug.apk' ;;
    play) echo 'a15416b528efb0a19a7d187e4d9f4e5336d0689144b111329fb4bd12c4447ad3  android_source.zip' ;;
    ios) echo 'fd3280d10dc75356dded006f6f8813f40a5aebd32d128592b781256d8ffbdff4  ios.zip' ;;
    *) echo "Unknown export template group '$1'; use desktop, android, play or ios." >&2; return 1 ;;
  esac
  cat <<'SUMS'
38885c88f75abbc797a1db7559719800279a00cfb9fa8b2e2868a7f6f84bad2e  version.txt
64e407b570a21a4b740531a14cd95f0cefc46cef3d8224fd09a0dd386fb7016a  icudt_godot.dat
SUMS
}

# verify_export_templates DIR [GROUP]: ensure every file for the requested export matches
# its upstream checksum. Additional installed platforms may share the same directory.
verify_export_templates() {
  (cd "$1" && export_template_manifest "${2:-desktop}" | sha256_check)
}

# fetch_export_notices DIR: fetch the two pinned upstream notices packaged with test builds.
fetch_export_notices() {
  local notices="$1"
  mkdir -p "$notices"
  curl --fail --location --retry 3 --silent --show-error \
    "https://raw.githubusercontent.com/godotengine/godot/${godot_release}/LICENSE.txt" -o "$notices/GODOT_LICENSE.txt"
  curl --fail --location --retry 3 --silent --show-error \
    "https://raw.githubusercontent.com/godotengine/godot/${godot_release}/COPYRIGHT.txt" -o "$notices/GODOT_COPYRIGHT.txt"
  (cd "$notices" && sha256_check <<'SUMS'
b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80  GODOT_LICENSE.txt
cb1980c88089573bcacd7221d777c689bb8bbd778799f24c27fca0fe5f774d6d  GODOT_COPYRIGHT.txt
SUMS
  )
}

# export_preset GODOT TIMEOUT PRESET TARGET LOG [debug|release]: export from a root with apps/game.
# Godot can return zero after a signing warning or an ICU fallback, so inspect its log too.
export_preset() {
  local godot="$1" limit="$2" preset="$3" target="$4" log="$5" rc=0
  local errors="$godot_error_lines|completed with warnings|^WARNING:|Using editor embedded text server data"
  bounded "$limit" "$godot" --headless --path apps/game "--export-${6:-debug}" "$preset" "$target" > "$log" 2>&1 || rc=$?
  if [ "$rc" -ne 0 ] || grep -qE "$errors" "$log"; then
    echo "Export failed for $preset (status $rc, see $log)." >&2
    grep -E "$errors" "$log" >&2 || true
    return 1
  fi
}
