#!/usr/bin/env bash
# Build a debug APK, a Play AAB, or an Xcode project and unsigned iPhone/iPad device app. Never uploads.
# Usage: scripts/export-mobile.sh android|ios|android-store|ios-store OUTPUT_DIR
# Store exports require the game and packaging scripts to match HEAD. The game builds from an isolated copy.
# android-store requires bundletool. It signs locally on macOS with the game's Keychain item.
# STORE_UNSIGNED=1 checks the AAB without accessing the upload key. GRADLE_USER_HOME selects the cache.
# Android reads JAVA_HOME (JDK 17) and ANDROID_HOME or ANDROID_SDK_ROOT (Android SDK with build-tools).
# CI=true requires a persistent key. GITHUB_ACTOR selects the setup hint for a Dependabot build.
# iOS requires macOS with Xcode and an iPhoneOS SDK. No developer account or connected device is needed.
# GODOT_BIN, GODOT_HOME, GODOT_TEMPLATE_ARCHIVE and EXPORT_TIMEOUT work as in scripts/export-game.sh.
# Only the verified project's standard output names are replaced. Godot and Xcode logs stay in OUTPUT_DIR/logs.
#
# Android signing: every APK is signed with one persistent debug key, so a tester can install a new
# build over the last one and keep its saves (Android refuses an update signed by a different key,
# and uninstalling deletes the app's save slots and settings). Key material is never committed.
# The key comes from the first of:
#   ANDROID_DEBUG_KEYSTORE_BASE64      a keystore file in base64; the builds workflow passes it from the
#                                      repository secret of that name. Decoded into the temporary stage
#                                      folder, which is deleted on exit.
#   GODOT_ANDROID_KEYSTORE_DEBUG_PATH  a keystore file on this machine
#   ~/.android/debug.keystore          the Android SDK's standard debug key; keytool creates it with the
#                                      SDK's usual values when it is missing. Refused in CI (CI=true),
#                                      where every run starts with a new home folder.
# GODOT_ANDROID_KEYSTORE_DEBUG_USER and GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD give the key alias and
# password (default androiddebugkey and android, the SDK debug key's values). To make the CI key once:
#   keytool -genkeypair -keystore wolf-override-debug.keystore -alias androiddebugkey -storepass android \
#     -keypass android -keyalg RSA -keysize 2048 -validity 10950 -dname "CN=Android Debug,O=Android,C=US"
#   base64 < wolf-override-debug.keystore | gh secret set ANDROID_DEBUG_KEYSTORE_BASE64
#   base64 < wolf-override-debug.keystore | gh secret set ANDROID_DEBUG_KEYSTORE_BASE64 --app dependabot
# (Dependabot pull requests see only Dependabot secrets, so without the second copy their Android
# leg fails) then keep the keystore file somewhere safe outside the repository. After the export, the APK's
# signing certificate must match that key's certificate, and the log prints its SHA-256 digest.
set -euo pipefail

if [[ $# != 2 || ! "$1" =~ ^(android|ios)(-store)?$ ]]; then
  echo "Usage: scripts/export-mobile.sh android|ios|android-store|ios-store OUTPUT_DIR" >&2
  exit 2
fi
target="${1%-store}"
mode=debug
if [[ "$1" == *-store ]]; then mode=release; fi
mkdir -p "$2/logs"
out="$(cd "$2" && pwd)"
root="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=scripts/godot-helpers.sh
source "$root/scripts/godot-helpers.sh"
cd "$root"

# Resolve host paths before isolate_godot_home replaces HOME.
host_home="$HOME"
templates="$target"
store_tool="$root/scripts/store_build.py"
if [[ "$mode" == release ]]; then
  # The game is archived from HEAD, but the counter, icon and export helpers also affect the candidate.
  dirty="$(git status --porcelain --untracked-files=all -- apps/game scripts)"
  if [[ -n "$dirty" ]]; then
    echo "Commit the game and packaging scripts before preparing a store build." >&2
    exit 1
  fi
  unset ANDROID_DEBUG_KEYSTORE_BASE64 GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD
  revision="$(git rev-parse HEAD)"
  if [[ "$target" == android ]]; then
    # Resolve the requested output before checking tools or unpacking the game snapshot.
    stamp="$(python3 -I "$store_tool" show)"
    candidate_id="$stamp-${revision:0:8}"
    filename="wolf-override-$candidate_id"
    play_mode=signed
    bundle_name="$filename.aab"
    if [[ "${STORE_UNSIGNED:-0}" == 1 ]]; then
      play_mode=unsigned
      bundle_name="$filename-unsigned.aab"
    fi
    destination="$out/android-$candidate_id/$bundle_name"
    if [[ -e "$destination" || -L "$destination" ]]; then
      echo "A candidate already exists at $destination. Verify it or choose a different output directory." >&2
      exit 1
    fi
  fi
fi
if [[ "$target" == android ]]; then
  sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
  if [[ "$(uname -s)" == Darwin ]]; then
    sdk="${sdk:-$HOME/Library/Android/sdk}"
    JAVA_HOME="${JAVA_HOME:-$(/usr/libexec/java_home -v 17)}"
  fi
  export ANDROID_HOME="$sdk" JAVA_HOME
  if [[ ! -x "${JAVA_HOME:-}/bin/keytool" || ! -x "$sdk/platform-tools/adb" ]]; then
    echo "Set JAVA_HOME to JDK 17 and ANDROID_HOME to an SDK containing platform-tools and build-tools." >&2
    exit 1
  fi
  # Use any installed build-tools version that can inspect both the signature and manifest.
  build_tools=""
  for candidate in "$sdk"/build-tools/*; do
    if [[ -x "$candidate/apksigner" && -x "$candidate/aapt" ]]; then
      build_tools="$candidate"
      break
    fi
  done
  if [[ -z "$build_tools" ]]; then
    echo "The Android SDK needs build-tools with apksigner and aapt." >&2
    exit 1
  fi
  if [[ "$mode" == release ]]; then
    templates=play
    command -v bundletool >/dev/null || { echo "Install bundletool to validate Play exports." >&2; exit 1; }
    if [[ "$play_mode" == signed && ( "$(uname -s)" != Darwin || "${CI:-}" == true ) ]]; then
      echo "Play signing runs locally on macOS. Use STORE_UNSIGNED=1 to check the bundle elsewhere." >&2
      exit 1
    fi
  fi
elif ! xcrun --sdk iphoneos --show-sdk-path >/dev/null; then
  echo "Select an Xcode installation with an iPhoneOS SDK before running the iOS build." >&2
  exit 1
fi

# Build in a fresh directory. Failed exports can leave an incomplete APK or project at their destination.
stage="$(mktemp -d "$out/.mobile-export.XXXXXX")"
# A failed second rename must put back the last verified pair. A separate backup directory
# also protects the old files if a disk error prevents the rollback itself.
recovery=""
restore_product() {
  local staged="$1" current="$2" previous="$3"
  if [[ ! -e "$staged" && -e "$current" ]]; then mv "$current" "$staged" || return 1; fi
  if [[ -e "$previous" ]]; then mv "$previous" "$current" || return 1; fi
}
cleanup() {
  local rc=$?
  if [[ -n "$recovery" ]]; then
    if restore_product "$stage/products/WolfOverride.app" "$out/ios-build/WolfOverride.app" "$recovery/app" &&
       restore_product "$stage/ios-project" "$out/ios-project" "$recovery/project"; then
      rmdir "$recovery"
    else
      echo "Could not finish restoring the previous iOS build. Its backups remain in $recovery." >&2
    fi
  fi
  rm -rf "$stage"
  return "$rc"
}
trap cleanup EXIT

# Sign only a validated release, after Godot and Gradle exit. The Keychain password reaches
# jarsigner in its environment, never a command argument, log, project file or CI job.
sign_play_bundle() (
  set +x
  local unsigned="$1" signed="$2" alias_name=wolf-override-upload
  local key="$host_home/Library/Application Support/MrDemonWolf/WOLF OVERRIDE/Android Signing/$alias_name.p12"
  local password fingerprint
  if [[ ! -r "$key" ]]; then
    echo "The WOLF//OVERRIDE upload key is unavailable. Use STORE_UNSIGNED=1 for a local check." >&2
    exit 1
  fi
  # Resolve the user's Keychain with the host home while Godot keeps its isolated home.
  password="$(HOME="$host_home" security find-generic-password -a "$alias_name" -s com.mrdemonwolf.wolfoverride.google-play-upload -w)"
  local options=(-keystore "$key" -storetype PKCS12 -storepass:env WOLF_PLAY_PASS)
  WOLF_PLAY_PASS="$password" "$JAVA_HOME/bin/jarsigner" "${options[@]}" -signedjar "$signed" "$unsigned" "$alias_name"
  WOLF_PLAY_PASS="$password" "$JAVA_HOME/bin/jarsigner" -verify -strict "${options[@]}" "$signed" "$alias_name"
  # Public SHA-256 of the dedicated upload certificate. Rotate only with Play's upload key.
  fingerprint="$("$JAVA_HOME/bin/keytool" -printcert -jarfile "$signed" -rfc | openssl x509 -outform DER |
    shasum -a 256 | cut -d' ' -f1)"
  if [[ "$fingerprint" != 61f4ad9508c04b20d55c915fc5027659085f7c3fa1f61c15a36a37a58490812d ]]; then
    echo "Unexpected Play upload certificate. Check the WOLF//OVERRIDE key." >&2
    exit 1
  fi
)

# Point Godot at the persistent debug key (see the header) in the variables Godot 4.7.2 reads for
# debug signing (platform/android/export/export_plugin.cpp: _get_keystore_path and get_or_env).
# Without them, the isolated Godot home below makes Godot generate a new random key on every build.
# Resolved here because isolate_godot_home replaces HOME.
if [[ "$target" == android && "$mode" == debug ]]; then
  export GODOT_ANDROID_KEYSTORE_DEBUG_USER="${GODOT_ANDROID_KEYSTORE_DEBUG_USER:-androiddebugkey}"
  export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD="${GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD:-android}"
  if [[ -n "${ANDROID_DEBUG_KEYSTORE_BASE64:-}" ]]; then
    keystore="$stage/debug.keystore"
    (umask 077 && printf '%s' "$ANDROID_DEBUG_KEYSTORE_BASE64" | base64 --decode > "$keystore")
    # Godot reads the file. Do not pass a second copy to every subsequent child process.
    unset ANDROID_DEBUG_KEYSTORE_BASE64
  elif [[ -n "${GODOT_ANDROID_KEYSTORE_DEBUG_PATH:-}" ]]; then
    keystore="$GODOT_ANDROID_KEYSTORE_DEBUG_PATH"
  elif [[ "${CI:-}" == true ]]; then
    scope="Actions"
    if [[ "${GITHUB_ACTOR:-}" == 'dependabot[bot]' ]]; then scope="Dependabot"; fi
    echo "CI has no persistent Android debug key. A different key would prevent in-place updates." >&2
    echo "Set ANDROID_DEBUG_KEYSTORE_BASE64 in the repository's $scope secrets. Use the same key" >&2
    echo "for Actions and Dependabot. See the header of scripts/export-mobile.sh." >&2
    exit 1
  else
    keystore="$HOME/.android/debug.keystore"
    if [[ ! -e "$keystore" ]]; then
      mkdir -p "$HOME/.android"
      "$JAVA_HOME/bin/keytool" -genkeypair -keystore "$keystore" -alias "$GODOT_ANDROID_KEYSTORE_DEBUG_USER" \
        -storepass:env GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD -keypass:env GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD \
        -keyalg RSA -keysize 2048 -validity 10950 -dname "CN=Android Debug,O=Android,C=US"
    fi
  fi
  if [[ ! -f "$keystore" ]]; then
    echo "No Android debug keystore at $keystore. See the header of scripts/export-mobile.sh." >&2
    exit 1
  fi
  # Godot runs from apps/game, so hand it an absolute path.
  keystore="$(cd "$(dirname "$keystore")" && pwd)/$(basename "$keystore")"
  export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$keystore"
  # SHA-256 of the key's DER certificate: the digest apksigner reports for an APK it signed.
  if ! expected_cert="$("$JAVA_HOME/bin/keytool" -exportcert -keystore "$keystore" \
      -alias "$GODOT_ANDROID_KEYSTORE_DEBUG_USER" -storepass:env GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD |
      python3 -I -c 'import hashlib, sys; print(hashlib.sha256(sys.stdin.buffer.read()).hexdigest())')"; then
    echo "Could not read the debug key from $keystore; check its alias and password." >&2
    exit 1
  fi
fi
godot_bin="${GODOT_BIN:-godot}"
timeout_s="${EXPORT_TIMEOUT:-600}"
data_home="${GODOT_HOME:-$stage/godot-home}"
if [[ "$mode" == release ]]; then
  if [[ "$godot_bin" == */* && "$godot_bin" != /* ]]; then godot_bin="$root/$godot_bin"; fi
  git archive "$revision" apps/game | tar -xf - -C "$stage"
  staged_stamp="$(python3 -I "$store_tool" stage "$stage/apps/game/export_presets.cfg")"
  # A counter change after preflight would send the bundle to a path for a different build.
  if [[ "$templates" == play && "$staged_stamp" != "$stamp" ]]; then
    echo "The store counter changed during export setup. Check the current build before retrying." >&2
    exit 1
  fi
  stamp="$staged_stamp"
  out="$out/$target-$stamp-${revision:0:8}"
  mkdir -p "$out"
fi
log_dir="$out/logs/$target"
if [[ "$templates" == play ]]; then
  log_dir="$log_dir-$play_mode"
  mkdir -p "$log_dir"
  # A unique directory keeps a retry or concurrent build from changing another attempt's logs.
  log_dir="$(mktemp -d "$log_dir/run.XXXXXX")"
  echo "Play export logs: $log_dir"
fi
scripts/get-export-templates.sh "$data_home" "$templates"
if [[ "$mode" == release ]]; then
  data_home="$(cd "$data_home" && pwd)"
  cd "$stage"
  if [[ "$target" == android ]]; then
    # Install before importing. Installing during export makes the editor rescan mid-build.
    template_dir="$(godot_template_dir "$data_home")"
    build=apps/game/android/build
    mkdir -p "$build"
    touch "$build/.gdignore"
    cp "$template_dir/version.txt" apps/game/android/.build_version
    unzip -q "$template_dir/android_source.zip" -d "$build"
    chmod +x "$build/gradlew"
  fi
fi
isolate_godot_home "$data_home"
mkdir -p "$log_dir"
import_game "$godot_bin" "$log_dir" "$timeout_s"
export_log="$log_dir/export.log"

if [[ "$templates" == play ]]; then
  unsigned="$stage/$filename-unsigned.aab"
  export_preset "$godot_bin" "$timeout_s" Android "$unsigned" "$export_log" release
  python3 -I "$root/scripts/package_test_build.py" verify-android "$unsigned"
  artifact="$unsigned"
  if [[ "$play_mode" == signed ]]; then
    python3 -I "$store_tool" check "$unsigned"
    artifact="$stage/$filename.aab"
    sign_play_bundle "$unsigned" "$artifact"
  fi
  bundletool validate --bundle="$artifact" > "$log_dir/bundle.txt"
  python3 -I "$store_tool" check "$artifact"
  # Hard linking within the output volume refuses to replace an earlier candidate, even in a race.
  if ! python3 -I -c 'import os, sys; os.link(sys.argv[1], sys.argv[2])' "$artifact" "$destination"; then
    echo "Could not publish $destination. Check that the path is available or choose a different output directory." >&2
    exit 1
  fi
  echo "Verified local bundle: $destination"
  # The validated stamp is version-build. Play lists versionCode first in the release name.
  printf 'Google Play release name: %s (%s)\n' "${stamp##*-}" "${stamp%-*}"
elif [[ "$target" == android ]]; then
  filename="wolf-override-android-arm64-debug.apk"
  export_preset "$godot_bin" "$timeout_s" Android "$stage/$filename" "$export_log"
  "$build_tools/apksigner" verify --verbose --print-certs "$stage/$filename" > "$out/logs/android/signature.txt"
  cat "$out/logs/android/signature.txt"
  # apksigner prints "Signer #1 certificate SHA-256 digest:" up to build-tools 35 and
  # "V3.0 Signer: certificate SHA-256 digest:" from 36 on; accept either form.
  signed_cert="$(sed -nE 's/^.*[Ss]igner.* certificate SHA-256 digest: ([0-9a-f]{64})$/\1/p' \
    "$out/logs/android/signature.txt" | sort -u)"
  if [[ "$signed_cert" != "$expected_cert" ]]; then
    echo "The APK is signed with certificate '${signed_cert//$'\n'/ }', not the persistent debug key" >&2
    echo "$expected_cert from $keystore. Godot may have ignored GODOT_ANDROID_KEYSTORE_DEBUG_PATH." >&2
    exit 1
  fi
  echo "Signed with the persistent debug key, certificate SHA-256 $expected_cert"
  "$build_tools/aapt" dump badging "$stage/$filename" > "$out/logs/android/manifest.txt"
  python3 -I scripts/package_test_build.py verify-android "$stage/$filename"
  mv -f "$stage/$filename" "$out/$filename"
  echo "Signed ARM64 debug APK: $out/$filename"
else
  mkdir "$stage/ios-project"
  project="$stage/ios-project/WolfOverride.xcodeproj"
  export_preset "$godot_bin" "$timeout_s" iOS "$project" "$export_log" "$mode"
  python3 -I "$root/scripts/add_ios_icon.py" "$project"
  build_log="$out/logs/ios/xcodebuild.log"
  configuration=Debug
  if [[ "$mode" == release ]]; then configuration=Release; fi
  if ! bounded "$timeout_s" xcodebuild -project "$project" -scheme WolfOverride -configuration "$configuration" \
      -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath "$stage/derived" \
      CONFIGURATION_BUILD_DIR="$stage/products" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
      CODE_SIGN_IDENTITY= DEVELOPMENT_TEAM= build > "$build_log" 2>&1; then
    tail -n 40 "$build_log" >&2
    echo "Xcode could not build the device target. See $build_log." >&2
    exit 1
  fi
  app="WolfOverride.app"
  python3 -I "$root/scripts/package_test_build.py" verify-ios "$stage/products/$app"
  if [[ "$mode" == release ]]; then
    python3 -I "$store_tool" check "$stage/products/$app"
  fi
  mkdir -p "$out/ios-build"
  # Serialise the two-file update without holding a lock during compilation.
  backup="$out/.previous-ios-build"
  if ! mkdir "$backup"; then
    echo "Another iOS export is publishing or left recovery files in $backup." >&2
    exit 1
  fi
  recovery="$backup"
  if [[ -e "$out/ios-project" ]]; then mv "$out/ios-project" "$recovery/project"; fi
  if [[ -e "$out/ios-build/$app" ]]; then mv "$out/ios-build/$app" "$recovery/app"; fi
  mv "$stage/ios-project" "$out/ios-project"
  mv "$stage/products/$app" "$out/ios-build/$app"
  recovery=""
  rm -rf "$backup"
  echo "Xcode project: $out/ios-project/WolfOverride.xcodeproj"
  echo "Unsigned iPhone and iPad $mode app: $out/ios-build/$app"
fi
