"""Exercise release validation without signing identities or changing the repo."""
import plistlib
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]


class MetadataTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root / "scripts").mkdir()
        (self.root / "Resources").mkdir()
        self.script = self.root / "scripts/release-metadata.py"
        shutil.copyfile(ROOT / "scripts/release-metadata.py", self.script)
        self.info = {
            "CFBundleShortVersionString": "1.2.3",
            "CFBundleVersion": "42",
            "CFBundleIdentifier": "dev.newtv1.mac",
        }

    def run_validator(self, *args):
        (self.root / "Resources/Info.plist").write_bytes(plistlib.dumps(self.info))
        return subprocess.run(
            [sys.executable, "-O", str(self.script), *args],
            text=True, capture_output=True, check=False,
        )

    def assert_rejected(self, expected, *args):
        result = self.run_validator(*args)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(expected, result.stderr)

    def prepare_helpers(self):
        app = self.root / "dist/Newtv1.app/Contents"
        (app / "Resources").mkdir(parents=True)
        (app / "MacOS").mkdir()
        for name in ("Newtv1BrowserHost", "Newtv1ScreenReader"):
            (app / "MacOS" / name).write_bytes(name.encode())
        shutil.copyfile(ROOT / "Resources/Newtv1.entitlements", self.root / "Resources/Newtv1.entitlements")
        (app / "Info.plist").write_bytes(plistlib.dumps(self.info))
        return app

    def test_modified_helper_rejected_before_distribution(self):
        app = self.prepare_helpers()
        result = self.run_validator("--prepare-bundle")
        self.assertEqual(result.returncode, 0, result.stderr)
        (app / "MacOS/Newtv1BrowserHost").write_bytes(b"replacement")
        self.assert_rejected("Stale helper metadata", "--artifact", "unused.dmg")

    def test_unexpected_entitlement_rejected(self):
        self.prepare_helpers()
        path = self.root / "Resources/Newtv1.entitlements"
        entitlements = plistlib.loads(path.read_bytes())
        entitlements["com.apple.security.get-task-allow"] = True
        path.write_bytes(plistlib.dumps(entitlements))
        self.assert_rejected("Review unexpected entitlements", "--prepare-bundle")

    def test_invalid_update_key(self):
        self.prepare_helpers()
        (self.root / "Resources/UpdateKey.pub").write_bytes(b"invalid")
        self.assert_rejected("Expected a raw Ed25519 public key", "--prepare-bundle")

    def test_matching_tag(self):
        result = self.run_validator("--tag", "v1.2.3")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("1.2.3 (42)", result.stdout)

    def test_mismatched_tag_even_with_optimization(self):
        self.assert_rejected("Release tag does not match", "--tag", "v1.2.2")

    def test_malformed_version(self):
        self.info["CFBundleShortVersionString"] = "1.2/latest"
        self.assert_rejected("Version must be")

    def test_invalid_build(self):
        self.info["CFBundleVersion"] = "0"
        self.assert_rejected("Build must be")

    def test_wrong_bundle(self):
        self.info["CFBundleIdentifier"] = "unrelated.app"
        self.assert_rejected("Unexpected bundle")

    def test_stale_packaged_metadata_before_signing(self):
        app = self.root / "dist/Newtv1.app/Contents"
        app.mkdir(parents=True)
        packaged = dict(self.info, CFBundleVersion="41")
        (app / "Info.plist").write_bytes(plistlib.dumps(packaged))
        self.assert_rejected("Packaged metadata mismatch", "--artifact", "unused.dmg")


if __name__ == "__main__":
    unittest.main()
