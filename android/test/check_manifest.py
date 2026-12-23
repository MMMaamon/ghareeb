"""Check Android launcher identity and privileges without the Android SDK."""

from pathlib import Path
import unittest
from xml.etree import ElementTree

ANDROID = "{http://schemas.android.com/apk/res/android}"
APP = Path(__file__).resolve().parents[1] / "app"
PACKAGE = "app.ghareeb.community"


class CommunityManifestTest(unittest.TestCase):
    def test_launcher(self):
        manifest = ElementTree.parse(APP / "src/main/AndroidManifest.xml")
        app = manifest.find("application")
        self.assertEqual(app.get(ANDROID + "label"), "غريب")
        self.assertEqual(app.get(ANDROID + "allowBackup"), "false")
        self.assertEqual(app.get(ANDROID + "usesCleartextTraffic"), "false")
        self.assertIsNone(app.find("provider"))
        self.assertEqual(
            [action.get(ANDROID + "name") for action in app.findall(".//action")],
            ["android.intent.action.MAIN"],
        )
        self.assertEqual(app.find("activity").get(ANDROID + "name"), ".MainActivity")
        gradle = (APP / "build.gradle.kts").read_text()
        self.assertIn(f'applicationId = "{PACKAGE}"', gradle)
        self.assertIn(f'namespace = "{PACKAGE}"', gradle)
        code = APP / "src/main/kotlin" / PACKAGE.replace(".", "/") / "MainActivity.kt"
        self.assertIn(f"package {PACKAGE}", code.read_text())

    def test_direct_permissions(self):
        for path in (APP / "src").glob("*/AndroidManifest.xml"):
            with self.subTest(path=path):
                permissions = ElementTree.parse(path).findall("uses-permission")
                self.assertEqual(
                    {p.get(ANDROID + "name") for p in permissions},
                    {"android.permission.INTERNET"},
                )


if __name__ == "__main__":
    unittest.main()
