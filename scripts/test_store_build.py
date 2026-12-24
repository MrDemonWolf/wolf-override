"""Run python3 -B -m unittest scripts.test_store_build. No SDK, signing key or store access."""

import json
import os
import plistlib
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from scripts import store_build as store


class StoreBuildTests(unittest.TestCase):
    """Exercise the real presets, a disposable counter and the metadata readers."""

    def test_number_once_for_both_platforms(self):
        """Run the CLI on scratch data, including a newer number found in a store."""
        with tempfile.TemporaryDirectory() as folder:
            counter = Path(folder) / "store-version.json"
            counter.write_text('{"version":"1.0.0","build":1}')
            with patch.object(store, "COUNTER", counter):
                for arguments, expected in [([], 2), (["--after", "8"], 9), (["--after", "1"], 10)]:
                    with patch("sys.argv", ["tool", "bump", *arguments]):
                        store.main()
                    self.assertEqual(json.loads(counter.read_text()), {"version": "1.0.0", "build": expected})
                with patch("sys.argv", ["tool", "bump", "--after", "9999"]), self.assertRaises(ValueError):
                    store.main()
                self.assertEqual(json.loads(counter.read_text())["build"], 10)

    def test_presets(self):
        """Require a scoped change to each platform and reject a missing or ambiguous setting."""
        source = store.PRESET.read_text()
        result = store.stamped(source, "1.2.3", 42)
        for field in ['application/short_version="1.2.3"', 'application/version="42"',
                      'version/name="1.2.3"', "version/code=42", "gradle_build/export_format=1",
                      "package/signed=false"]:
            self.assertEqual(result.splitlines().count(field), 1)
        for value in ["", "version/code=1\nversion/code=2"]:
            with self.assertRaises(ValueError):
                store.stamped(source.replace("version/code=1", value), "1.2.3", 42)
        with patch("sys.argv", ["tool", "stage", str(store.PRESET)]), self.assertRaises(ValueError):
            store.main()

    def test_stale_and_debug_artifacts(self):
        """Read a real plist and substitute manifest output only at the bundletool boundary."""
        with tempfile.TemporaryDirectory(suffix=".app") as folder:
            app = Path(folder)
            (app / "Info.plist").write_bytes(plistlib.dumps({
                "CFBundleIdentifier": store.PACKAGE, "CFBundleShortVersionString": "1.0.0", "CFBundleVersion": "1",
            }))
            store.verify(app, "1.0.0", 1)
            with self.assertRaises(ValueError):
                store.verify(app, "1.0.0", 2)
        xml = (f'<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="{store.PACKAGE}" '
               'android:versionName="1.0.0" android:versionCode="1"><application/></manifest>')
        bundle = Path("candidate.aab")
        with patch("subprocess.check_output", return_value=xml):
            store.verify(bundle, "1.0.0", 1)
            with self.assertRaises(ValueError):
                store.verify(bundle, "1.0.1", 1)
        for invalid in [xml.replace(store.PACKAGE, "other.game"), xml.replace("<application", '<application android:debuggable="true"')]:
            with patch("subprocess.check_output", return_value=invalid), self.assertRaises(ValueError):
                store.verify(bundle, "1.0.0", 1)

    def test_store_guards_and_android_log_paths(self):
        """Use a disposable Git checkout and stop at template setup before exporting or signing."""
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            tools = root / "bin"
            scripts = root / "scripts"
            preset = root / "apps/game/export_presets.cfg"
            tools.mkdir()
            scripts.mkdir()
            preset.parent.mkdir(parents=True)
            shutil.copyfile(store.PRESET, preset)
            for name in ("export-mobile.sh", "godot-helpers.sh", "store_build.py"):
                shutil.copyfile(store.ROOT / "scripts" / name, scripts / name)
            (scripts / "store-version.json").write_text('{"version":"1.0.0","build":1}')

            # Only SDK commands are simulated. Git checks real paths and archives the fixture.
            uname = tools / "uname"
            uname.write_text("#!/bin/sh\necho Darwin\n")
            uname.chmod(0o755)
            for executable in ("bin/keytool", "bin/bundletool", "bin/xcrun", "platform-tools/adb",
                               "build-tools/fake/apksigner", "build-tools/fake/aapt",
                               "scripts/get-export-templates.sh"):
                path = root / executable
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text('#!/bin/sh\necho "Unexpected tool call: $0" >&2\nexit 99\n')
                path.chmod(0o755)

            def git(*arguments):
                """Run Git in the fixture with signing and hooks disabled."""
                return subprocess.check_output(
                    ["git", "-C", folder, "-c", "commit.gpgsign=false", "-c", "core.hooksPath=/dev/null",
                     "-c", "user.name=Store build test", "-c", "user.email=fixture@example.invalid",
                     *arguments],
                    text=True,
                ).strip()

            git("init", "--quiet", "--template=")
            git("add", "--", "apps/game", "scripts")
            git("commit", "--quiet", "-m", "Store build inputs")
            revision = git("rev-parse", "HEAD")[:8]

            def run(output, mode, tool_root, platform="android"):
                """Run preflight with stub tools or a deliberately missing SDK."""
                return subprocess.run(
                    ["bash", str(scripts / "export-mobile.sh"), f"{platform}-store", str(output)],
                    env={"PATH": f"{tools}{os.pathsep}{os.environ['PATH']}", "HOME": str(root),
                         "JAVA_HOME": str(tool_root), "ANDROID_HOME": str(tool_root),
                         "STORE_UNSIGNED": "1" if mode == "unsigned" else "0"},
                    capture_output=True, text=True, check=False,
                )

            for path in (preset, scripts / "store-version.json", scripts / "godot-helpers.sh"):
                original = path.read_bytes()
                try:
                    path.write_bytes(original + b"\n")
                    for platform in ("android", "ios"):
                        with self.subTest(dirty=path.name, platform=platform):
                            result = run(root / "dirty", "unsigned", root, platform)
                            self.assertEqual(result.returncode, 1, result.stderr)
                            self.assertIn("Commit the game and packaging scripts", result.stderr)
                finally:
                    path.write_bytes(original)

            for mode, other in (("signed", "unsigned"), ("unsigned", "signed")):
                with self.subTest(mode=mode):
                    output = root / mode
                    release = output / f"android-1.0.0-1-{revision}"
                    bundles = {"signed": release / f"wolf-override-1.0.0-1-{revision}.aab",
                               "unsigned": release / f"wolf-override-1.0.0-1-{revision}-unsigned.aab"}
                    release.mkdir(parents=True)
                    bundles[other].write_bytes(b"previous candidate")
                    previous_logs = release / "logs" / f"android-{other}" / "run.previous"
                    previous_logs.mkdir(parents=True)
                    (previous_logs / "export.log").write_text("previous log")
                    attempts = release / "logs" / f"android-{mode}"
                    for _ in range(2):
                        result = run(output, mode, root)
                        self.assertEqual(result.returncode, 99, result.stderr)
                        self.assertIn("Unexpected tool call: scripts/get-export-templates.sh", result.stderr)
                        self.assertIn(f"Play export logs: {attempts}/run.", result.stdout)
                    self.assertEqual(len(list(attempts.glob("run.*"))), 2)
                    self.assertEqual((previous_logs / "export.log").read_text(), "previous log")
                    self.assertEqual(bundles[other].read_bytes(), b"previous candidate")

                    bundles[mode].write_bytes(b"existing candidate")
                    result = run(output, mode, root / "missing-sdk")
                    self.assertEqual(result.returncode, 1, result.stderr)
                    self.assertIn(f"A candidate already exists at {bundles[mode]}", result.stderr)
                    self.assertEqual(bundles[mode].read_bytes(), b"existing candidate")
                    self.assertEqual(len(list(attempts.glob("run.*"))), 2)
