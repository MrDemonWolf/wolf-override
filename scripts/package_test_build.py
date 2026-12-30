#!/usr/bin/env python3
"""Check Godot exports and package debug builds as test-build zips with licence notices.

Usage:
    python3 scripts/package_test_build.py macos   EXPORT.zip OUTPUT.zip NOTICES_DIR COMMIT
    python3 scripts/package_test_build.py windows|windows-arm64 EXPORT.exe OUTPUT.zip NOTICES_DIR COMMIT
    python3 scripts/package_test_build.py android EXPORT.apk OUTPUT.zip NOTICES_DIR COMMIT
    python3 scripts/package_test_build.py macos-template STOCK.zip ARM64.zip
    python3 scripts/package_test_build.py verify-ios APP | verify-android APK_OR_AAB

Checks the packaged project, developer-file exclusions, macOS signature and
executable mode, CPU architecture, and the embedded Windows pack and console launcher.
Licence notices are included alongside the executable.
Standard library only; no environment variables.
"""

from __future__ import annotations

import plistlib
import re
import shutil
import struct
import sys
import tempfile
import zipfile
from datetime import datetime, timezone
from pathlib import Path

# Godot's macOS export names the app, its executable and its pack after application/config/name
# passed through OS::get_safe_dir_name (platform/macos/export/export_plugin.cpp, 4.7.2-stable), which
# turns the two title slashes into hyphens for filesystem-safe bundle and executable names.
EXE = "WOLF--OVERRIDE"
APP = f"{EXE}.app"
# The opening loader uses scene paths, and the rooms depend on a shared GDScript base.
# The export can report success even when it omits scripts loaded from another script.
REQUIRED_IN_PACK = [
    "scenes/studio_logo.tscn.remap", "ui/credits.tscn.remap", "assets/brand/studio-logo-boot.png",
    "ui/corridor_cover.tscn.remap",
    "assets/audio/wolf-paw.wav.import",
    "assets/audio/studio-ident.wav.import", "assets/audio/workshop-bed.wav.import",
    "project.binary", "assets/changelog.txt", "assets/fonts/Montserrat-OFL.txt",
    "assets/rooms/workshop.png.import", "assets/rooms/dock-mid.png.import",
    "assets/brand/title-bay.png.import", "assets/brand/game-wordmark.png.import", "assets/characters/wolf-stand.png.import",
    "assets/brand/settings-gallery.webp.import", "assets/brand/save-gallery.webp.import",
    "scenes/repair.tscn.remap", "assets/repair/nate_repair.png.import", "assets/repair/wolf_repair.png.import",
    "assets/audio/nate-space.wav.import", "scenes/main.tscn.remap", "scenes/charging_bay.tscn.remap", "scenes/workshop.tscn.remap",
    "default_bus_layout.tres.remap", "ui/mixer_fader.tscn.remap",
    "ui/dock_console.tres.remap", "ui/save_summary.tscn.remap", "ui/settings_panel.tscn.remap",
    "ui/cover_wordmark.tscn.remap", "ui/room_prompt.gdc", "ui/touch_controls.gdc",
    "storage/opening_saves.gdc", "ui/opening_settings.gdc", "ui/mixer_fader.gdc", "scenes/greybox_room.gdc",
    "scenes/workshop_passage.tscn.remap", "assets/doors/workshop-slide.png.import",
]
FORBIDDEN_IN_PACK = re.compile(
    r"^(tests|tools|review|capture|trial|assets/trial|art-source)/|\.md$|^assets/manifest\.json$"
)
# The site's one page on downloading and opening a test build (moved out of the testing page in October 2026).
TEST_BUILDS_URL = "https://wolfoverride.mrdemonwolf.dev/play/"
CREDITS_URL = "https://wolfoverride.mrdemonwolf.dev/credits/"
LEGAL_URL = "https://wolfoverride.mrdemonwolf.dev/legal/"
SOURCE_URL = "https://github.com/MrDemonWolf/wolf-override/tree/{commit}"
GAME_LICENSE = Path(__file__).resolve().parent.parent / "LICENSE"

def fail(message: str) -> None:
    print(f"package_test_build: {message}", file=sys.stderr)
    sys.exit(1)


# CPU identifiers from Mach-O machine.h and the PE/COFF Machine Types table.
CPU_TYPE_ARM64 = 0x0100000C
WINDOWS_MACHINE = {"windows": 0x8664, "windows-arm64": 0xAA64}
PLATFORMS = {
    "macos": "macOS (Apple silicon)",
    "android": "Android (ARM64)",
    "windows": "Windows x64",
    "windows-arm64": "Windows ARM64",
}


def check_arm64_macho(data: bytes) -> None:
    """Require a thin, little-endian arm64 Mach-O executable as used on Apple silicon."""
    if len(data) < 32 or struct.unpack_from("<II", data) != (0xFEEDFACF, CPU_TYPE_ARM64):
        fail("expected a single-architecture Apple silicon Mach-O executable")


def arm64_slice(data: bytes) -> bytes:
    """Extract the exact arm64 member of the stock Godot universal Mach-O."""
    magic, count = struct.unpack_from(">II", data)
    if magic != 0xCAFEBABE:
        fail("the stock macOS template does not contain a universal binary")
    for index in range(count):
        cpu, _subtype, start, length, _alignment = struct.unpack_from(">IIIII", data, 8 + 20 * index)
        if cpu == CPU_TYPE_ARM64:
            if start + length > len(data):
                fail("the arm64 slice extends beyond the macOS template executable")
            member = data[start:start + length]
            check_arm64_macho(member)
            return member
    fail("no arm64 member in the macOS template")


def prepare_macos_template(stock: Path, destination: Path) -> None:
    """Provide Godot's architecture-named executables from its official universal zip on any host."""
    destination.parent.mkdir(parents=True, exist_ok=True)
    names = {f"macos_template.app/Contents/MacOS/godot_macos_{mode}.universal" for mode in ("debug", "release")}
    with tempfile.TemporaryDirectory(dir=destination.parent) as folder:
        ready = Path(folder) / "arm64.zip"
        with zipfile.ZipFile(stock) as source, zipfile.ZipFile(ready, "w") as output:
            if not names.issubset(source.namelist()):
                fail("missing the stock macOS debug or release universal executable")
            icons = GAME_LICENSE.parent / "apps/game/apple-icons/macos"
            output.write(icons / "Assets.car", "macos_template.app/Contents/Resources/Assets.car")
            for info in source.infolist():
                data = source.read(info)
                if info.filename in names:
                    data = arm64_slice(data)
                    info.filename = info.filename.removesuffix(".universal") + ".arm64"
                output.writestr(info, data)
        ready.replace(destination)


def check_windows_machine(data: bytes, platform: str, name: str) -> None:
    """Verify the PE signature, COFF CPU and PE32+ optional header of each shipped executable."""
    if len(data) < 64 or data[:2] != b"MZ":
        fail(f"{name} is missing its DOS executable header")
    offset, = struct.unpack_from("<I", data, 0x3C)
    if offset + 26 > len(data) or data[offset:offset + 4] != b"PE\0\0":
        fail(f"{name} is missing its PE/COFF header")
    machine, = struct.unpack_from("<H", data, offset + 4)
    magic, = struct.unpack_from("<H", data, offset + 24)
    if machine != WINDOWS_MACHINE[platform] or magic != 0x20B:
        fail(f"{name} is not a {PLATFORMS[platform]} PE32+ executable (machine 0x{machine:04x})")


def pack_paths(data: bytes) -> list[str]:
    """File paths in a Godot 4 pack, standalone or embedded at the end of an executable."""
    start = 0
    if data[:4] != b"GDPC":
        if data[-4:] != b"GDPC":
            fail("no Godot pack found")
        (size,) = struct.unpack_from("<Q", data, len(data) - 12)
        start = len(data) - 12 - size
    magic, version, _major, _minor, _patch, flags, _file_base, directory = struct.unpack_from("<4sIIIIIQQ", data, start)
    if magic != b"GDPC" or version not in (3, 4):
        fail(f"unsupported pack format {version}")
    if flags & 1:
        fail("the pack directory is encrypted; these checks need it readable")
    position = start + directory
    (count,) = struct.unpack_from("<I", data, position)
    position += 4
    paths = []
    for _ in range(count):
        (length,) = struct.unpack_from("<I", data, position)
        position += 4
        paths.append(data[position : position + length].rstrip(b"\0").decode("utf-8"))
        position += length + 8 + 8 + 16 + 4
    return paths


def check_pack(data: bytes, label: str) -> int:
    paths = [path.removeprefix("res://") for path in pack_paths(data)]
    return check_project_paths(paths, label)


def check_project_paths(paths: list[str], label: str) -> int:
    """Check the shared runtime contents of standalone PCK files and Android APK assets."""
    # Godot embeds the configured boot PNG automatically. A second raw copy breaks APK signing.
    if paths.count("assets/brand/studio-logo-boot.png") != 1:
        fail(f"{label} must contain exactly one copy of the startup splash")
    missing = [path for path in REQUIRED_IN_PACK if path not in paths]
    if missing:
        fail(f"{label} pack is missing {', '.join(missing)} (check the preset's include filter)")
    unwanted = sorted(path for path in paths if FORBIDDEN_IN_PACK.search(path))
    if unwanted:
        fail(f"{label} pack holds files the game does not use at run time: {', '.join(unwanted)}")
    return len(paths)


def verify_android(artifact: Path) -> None:
    """Require the ARM64 engine and the game assets installed with an APK or Godot Play bundle."""
    bundle = artifact.suffix == ".aab"
    # Godot's Gradle template keeps the engine in base and ships the pack at install time.
    lib_root = "base/lib/" if bundle else "lib/"
    asset_root = "assetPackInstallTime/assets/" if bundle else "assets/"
    with zipfile.ZipFile(artifact) as archive:
        entries = archive.namelist()
        if len(entries) != len(set(entries)):
            fail("the Android export contains duplicate ZIP paths")
        libraries = [path.removeprefix(lib_root) for path in entries if path.startswith(lib_root) and path.endswith(".so")]
        if {path.split("/")[0] for path in libraries} != {"arm64-v8a"}:
            fail("expected only ARM64 native libraries in the Android export")
        if "arm64-v8a/libgodot_android.so" not in libraries:
            fail("the Android export is missing the ARM64 Godot engine")
        paths = [path.removeprefix(asset_root) for path in entries if path.startswith(asset_root)]
        files = check_project_paths(paths, "Android")
    print(f"Android ARM64: verified {files} game asset entries")


def verify_ios(app: Path) -> None:
    """Check the unsigned device app produced by Xcode for the iPhone and iPad family."""
    with (app / "Info.plist").open("rb") as info:
        metadata = plistlib.load(info)
    if metadata.get("CFBundleSupportedPlatforms") != ["iPhoneOS"] or set(metadata.get("UIDeviceFamily", [])) != {1, 2}:
        fail("the iOS app must target both iPhone and iPad devices")
    if metadata.get("CFBundleIdentifier") != "com.mrdemonwolf.wolfoverride":
        fail("unexpected iOS bundle identifier")
    if (app / "embedded.mobileprovision").exists() or (app / "_CodeSignature").exists():
        fail("expected an unsigned iOS device build")
    executable = metadata["CFBundleExecutable"]
    with (app / executable).open("rb") as binary:
        check_arm64_macho(binary.read(32))
    files = check_pack((app / f"{executable}.pck").read_bytes(), "iOS")
    print(f"iOS {metadata['MinimumOSVersion']}+: ARM64, iPhone + iPad, {files} game asset entries")


def readme(platform: str, commit: str) -> str:
    built = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
    return f"""WOLF//OVERRIDE test build
Platform: {PLATFORMS[platform]}
Commit: {commit}
Built: {built}

This is an automatic DEBUG test build of the source game, made for testing while the game is in
development. This development package is intended for playtesting. Check the platform and CPU above before installing.

Project and build availability: {TEST_BUILDS_URL}

Original concept, core story and creative vision: Nathanial Henniges.
Credits, references and asset sources: {CREDITS_URL}

The game's code is free software under the GNU General Public License, version 3 or later
(WOLF-OVERRIDE-LICENSE.txt in this folder). Its source for this exact build:
{SOURCE_URL.format(commit=commit)}

The art and other media have separate rights from the code. The GPL does not grant a licence to
reuse them; their sources and status are listed on the legal page: {LEGAL_URL}

This folder holds the licence notices for software inside the build:
- WOLF-OVERRIDE-LICENSE.txt: the game's code (GNU GPL version 3 or later)
- GODOT_LICENSE.txt: Godot Engine (MIT licence), https://godotengine.org/license
- GODOT_COPYRIGHT.txt: the third-party components inside Godot Engine
"""


def add_notices(archive: zipfile.ZipFile, notices: Path, platform: str, commit: str) -> None:
    for name in ["GODOT_LICENSE.txt", "GODOT_COPYRIGHT.txt"]:
        source = notices / name
        if not source.is_file():
            fail(f"missing notice {source}")
        archive.write(source, f"licenses/{name}")
    if not GAME_LICENSE.is_file():
        fail(f"missing the game's licence {GAME_LICENSE}")
    archive.write(GAME_LICENSE, "licenses/WOLF-OVERRIDE-LICENSE.txt")
    info = zipfile.ZipInfo("licenses/README.txt", datetime.now(timezone.utc).timetuple()[:6])
    info.compress_type = zipfile.ZIP_DEFLATED
    info.external_attr = 0o644 << 16
    archive.writestr(info, readme(platform, commit))


def package_macos(export: Path, output: Path, notices: Path, commit: str) -> None:
    with zipfile.ZipFile(export) as archive:
        entries = {info.filename: info for info in archive.infolist()}
        binary = entries.get(f"{APP}/Contents/MacOS/{EXE}")
        if binary is None or not (binary.external_attr >> 16) & 0o111:
            fail("the macOS app's executable is missing or lost its executable bit")
        check_arm64_macho(archive.read(binary))
        if f"{APP}/Contents/_CodeSignature/CodeResources" not in entries:
            fail("the macOS app has no signature (Godot's built-in ad-hoc signing did not run)")
        files = check_pack(archive.read(f"{APP}/Contents/Resources/{EXE}.pck"), "macOS")
    shutil.copyfile(export, output)
    # Appending leaves Godot's entries, their permission bits and the app's signature untouched.
    with zipfile.ZipFile(output, "a", compression=zipfile.ZIP_DEFLATED) as archive:
        add_notices(archive, notices, "macos", commit)
    print(f"macOS arm64: {files} files in the pack; app signed ad hoc; wrote {output.name}")


def package_windows(platform: str, export: Path, output: Path, notices: Path, commit: str) -> None:
    console = export.with_name(f"{export.stem}.console.exe")
    if not console.is_file():
        fail(f"missing the debug console wrapper {console.name}")
    data = export.read_bytes()
    check_windows_machine(data, platform, export.name)
    check_windows_machine(console.read_bytes(), platform, console.name)
    files = check_pack(data, PLATFORMS[platform])
    with zipfile.ZipFile(output, "w", compression=zipfile.ZIP_DEFLATED) as archive:
        archive.write(export, export.name)
        archive.write(console, console.name)
        add_notices(archive, notices, platform, commit)
    print(f"{PLATFORMS[platform]}: {files} files in the embedded pack; wrote {output.name}")


def main() -> None:
    if len(sys.argv) == 3 and sys.argv[1] == "verify-ios":
        verify_ios(Path(sys.argv[2]))
        return
    if len(sys.argv) == 3 and sys.argv[1] == "verify-android":
        verify_android(Path(sys.argv[2]))
        return
    if len(sys.argv) == 4 and sys.argv[1] == "macos-template":
        prepare_macos_template(Path(sys.argv[2]), Path(sys.argv[3]))
        return
    if len(sys.argv) != 6 or sys.argv[1] not in PLATFORMS:
        fail("usage: package_test_build.py macos|windows|windows-arm64|android EXPORT OUTPUT NOTICES_DIR COMMIT")
    platform, export, output, notices, commit = sys.argv[1], Path(sys.argv[2]), Path(sys.argv[3]), Path(sys.argv[4]), sys.argv[5]
    if not export.is_file():
        fail(f"missing export {export}")
    if platform == "macos":
        package_macos(export, output, notices, commit)
    elif platform == "android":
        # export-mobile.sh verifies the actual APK signature and ARM64 libraries before packaging.
        with zipfile.ZipFile(output, "w", compression=zipfile.ZIP_STORED) as archive:
            archive.write(export, export.name)
            add_notices(archive, notices, platform, commit)
        print(f"Android ARM64: wrote {output.name}")
    else:
        package_windows(platform, export, output, notices, commit)


if __name__ == "__main__":
    main()
