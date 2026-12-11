#!/usr/bin/env bash
# Create a signed ARM64 Android debug APK, or an Xcode project and unsigned iPhone/iPad device build.
# Usage: scripts/export-mobile.sh android|ios OUTPUT_DIR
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

target="${1:-}"
if [[ "$target" != android && "$target" != ios ]] || [[ $# != 2 ]]; then
  echo "Usage: scripts/export-mobile.sh android|ios OUTPUT_DIR" >&2
  exit 2
fi
mkdir -p "$2/logs"
out="$(cd "$2" && pwd)"
root="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=scripts/godot-helpers.sh
source "$root/scripts/godot-helpers.sh"
cd "$root"

# Resolve host tools and the persistent debug key before isolate_godot_home replaces HOME.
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

# Point Godot at the persistent debug key (see the header) in the variables Godot 4.7.2 reads for
# debug signing (platform/android/export/export_plugin.cpp: _get_keystore_path and get_or_env).
# Without them, the isolated Godot home below makes Godot generate a new random key on every build.
# Resolved here because isolate_godot_home replaces HOME.
if [[ "$target" == android ]]; then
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
scripts/get-export-templates.sh "$data_home" "$target"
isolate_godot_home "$data_home"
mkdir -p "$out/logs/$target"
import_game "$godot_bin" "$out/logs/$target" "$timeout_s"
export_log="$out/logs/$target/export.log"

if [[ "$target" == android ]]; then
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
  export_preset "$godot_bin" "$timeout_s" iOS "$project" "$export_log"
  python3 -I scripts/add_ios_icon.py "$project"
  build_log="$out/logs/ios/xcodebuild.log"
  if ! bounded "$timeout_s" xcodebuild -project "$project" -scheme WolfOverride -configuration Debug \
      -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath "$stage/derived" \
      CONFIGURATION_BUILD_DIR="$stage/products" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
      CODE_SIGN_IDENTITY= DEVELOPMENT_TEAM= build > "$build_log" 2>&1; then
    tail -n 40 "$build_log" >&2
    echo "Xcode could not build the device target. See $build_log." >&2
    exit 1
  fi
  app="WolfOverride.app"
  python3 -I scripts/package_test_build.py verify-ios "$stage/products/$app"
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
  echo "Unsigned iPhone and iPad debug app: $out/ios-build/$app"
fi
