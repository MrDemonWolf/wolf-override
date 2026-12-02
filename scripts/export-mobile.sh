#!/usr/bin/env bash
# Create a signed ARM64 Android debug APK, or an Xcode project and unsigned iPhone/iPad device build.
# Usage: scripts/export-mobile.sh android|ios OUTPUT_DIR
# Android reads JAVA_HOME (JDK 17) and ANDROID_HOME or ANDROID_SDK_ROOT (Android SDK with build-tools).
# iOS requires macOS with Xcode and an iPhoneOS SDK. No developer account or connected device is needed.
# GODOT_BIN, GODOT_HOME, GODOT_TEMPLATE_ARCHIVE and EXPORT_TIMEOUT work as in scripts/export-game.sh.
# Only the verified project's standard output names are replaced. Godot and Xcode logs stay in OUTPUT_DIR/logs.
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

# Resolve host tools before isolating Godot's home and generating its private debug keystore.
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
  "$build_tools/apksigner" verify --verbose "$stage/$filename"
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
