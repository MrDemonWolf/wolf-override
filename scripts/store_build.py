#!/usr/bin/env python3
"""Share one store version and build number across the two Godot mobile exports.

Usage: python3 -I scripts/store_build.py show | bump [--after N] | stage PRESET | check APP_OR_AAB
Only bump writes the tracked counter. Stage edits the disposable export copy.
Check reads the compiled metadata, using bundletool from PATH for Android.
"""

import argparse
import json
import plistlib
import re
import subprocess
from pathlib import Path
from xml.etree import ElementTree


ROOT = Path(__file__).resolve().parents[1]
COUNTER = ROOT / "scripts/store-version.json"
PRESET = ROOT / "apps/game/export_presets.cfg"
PACKAGE = "com.mrdemonwolf.wolfoverride"
ANDROID = "{http://schemas.android.com/apk/res/android}"


def validate(version: str, build: int) -> None:
    """Keep the public version numeric and the shared counter in Apple's four-digit first component."""
    if not isinstance(version, str) or not re.fullmatch(r"[1-9][0-9]*\.[0-9]+\.[0-9]+", version):
        raise ValueError("Expected a store version such as 1.0.0")
    if type(build) is not int or not 1 <= build <= 9999:
        raise ValueError("Store build must be an integer from 1 to 9999")


def stamped(source: str, version: str, build: int) -> str:
    """Set only the store fields. A missing or ambiguous Godot setting must stop the export."""
    validate(version, build)
    # Android export format 1 means AAB. Offline signing keeps the upload key out of Gradle.
    values = {
        "iOS": {"application/short_version": version, "application/version": str(build)},
        "Android": {"version/name": version, "version/code": build, "package/signed": False,
                    "gradle_build/use_gradle_build": True, "gradle_build/export_format": 1},
    }
    sections = re.split(r"(?m)(?=^\[preset\.[0-9]+\]$)", source)
    for platform, fields in values.items():
        matches = [i for i, part in enumerate(sections) if f'platform="{platform}"' in part.splitlines()]
        if len(matches) != 1:
            raise ValueError(f"Expected one {platform} preset")
        i = matches[0]
        for key, value in fields.items():
            line = f"{key}={json.dumps(value)}"
            pattern = rf"(?m)^{re.escape(key)}=.*$"
            sections[i], count = re.subn(pattern, line, sections[i])
            # Godot omits this field for the default APK format.
            if key == "gradle_build/export_format" and count == 0:
                sections[i] = re.sub(r"(?m)^gradle_build/use_gradle_build=true$", rf"\g<0>\n{line}", sections[i])
            elif count != 1:
                raise ValueError(f"Expected one {key} in the {platform} preset")
    return "".join(sections)


def verify(path: Path, version: str, build: int) -> None:
    """Read actual metadata from a device app or Play bundle. Never infer versions from filenames."""
    if path.suffix == ".app":
        info = plistlib.loads((path / "Info.plist").read_bytes())
        actual = tuple(info[k] for k in ("CFBundleIdentifier", "CFBundleShortVersionString", "CFBundleVersion"))
    elif path.suffix == ".aab":
        manifest = subprocess.check_output(["bundletool", "dump", "manifest", f"--bundle={path}"])
        app = ElementTree.fromstring(manifest)
        application = app.find("application")
        if application is None or application.get(ANDROID + "debuggable", "false") != "false":
            raise ValueError("Expected a release application in the Play bundle")
        actual = (app.get("package"), app.get(ANDROID + "versionName"), app.get(ANDROID + "versionCode"))
    else:
        raise ValueError("Expected a .app or .aab")
    if actual != (PACKAGE, version, str(build)):
        raise ValueError(f"Found {actual}, expected {PACKAGE} {version} ({build})")


def next_build(current: int, after: int) -> int:
    """Skip any numbers already used in either store, including discarded uploads."""
    if after < 0:
        raise ValueError("The previous highest store build cannot be negative")
    return max(current, after) + 1


def main() -> None:
    """Reserve a number once per candidate and share it between separate local exports."""
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("show")
    commands.add_parser("bump").add_argument("--after", type=int, default=0)
    for name in ("stage", "check"):
        commands.add_parser(name).add_argument("path", type=Path)
    args = parser.parse_args()
    original = COUNTER.read_text()
    data = json.loads(original)
    version, build = data["version"], data["build"]
    validate(version, build)
    if args.command == "bump":
        build = next_build(build, args.after)
        validate(version, build)
        data["build"] = build
        # Exclusive creation prevents two local preparations from claiming the same number.
        pending = COUNTER.with_suffix(".pending")
        output = pending.open("x")
        try:
            with output:
                if COUNTER.read_text() != original:
                    raise ValueError("The counter changed. Check the current build before retrying")
                output.write(json.dumps(data) + "\n")
            pending.replace(COUNTER)
        except BaseException:
            pending.unlink(missing_ok=True)
            raise
    elif args.command == "stage":
        if args.path.samefile(PRESET) or args.path.read_bytes() != PRESET.read_bytes():
            raise ValueError("Stage requires an untouched copy of the current mobile presets")
        args.path.write_text(stamped(PRESET.read_text(), version, build))
    elif args.command == "check":
        verify(args.path, version, build)
    print(f"{version}-{build}")


if __name__ == "__main__":
    try:
        main()
    except (KeyError, OSError, ValueError, ElementTree.ParseError, subprocess.CalledProcessError) as error:
        raise SystemExit(f"Store build: {error}") from None
