"""Run python3 -B -m unittest scripts.test_store_build. No SDK, signing key or store access."""

import json
import plistlib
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
