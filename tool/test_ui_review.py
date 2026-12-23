"""Offline gallery tests. Use the real app icon as a PNG fixture in an isolated folder."""

import base64
from contextlib import redirect_stderr, redirect_stdout
import hashlib
from io import StringIO
import json
from pathlib import Path
import re
import tempfile
import unittest
from unittest.mock import patch

import ui_review as review


ICON = (Path(__file__).resolve().parents[1] / "branding/ghareeb.png").read_bytes()


class GalleryTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)

    def invoke(self, *opts):
        with redirect_stderr(StringIO()), redirect_stdout(StringIO()):
            return review.main(["--input", str(self.folder), *opts])

    def test_demo_contract(self):
        self.assertEqual(list(review.SCREENS), [
            "welcome", "quick", "choice", "home", "reading-home", "reading-sheet", "feed-jump", "feed-back", "inline", "inline-compose", "inline-sent", "inline-origin", "inline-older", "unread-preview", "community", "explore", "questions", "finder", "search-author", "reply", "palette", "highlight", "highlight-compose", "highlight-draft", "highlight-sent", "highlight-seen", "author", "author-topic", "thread", "thread-find", "thread-matches", "thread-selected", "thread-next", "thread-resume", "thread-unread", "participants",
            "coffee-lobby", "coffee", "coffee-reply", "coffee-sent",
            "coffee-index", "coffee-index-drafts", "coffee-index-sent", "coffee-switch",
            "scenario", "results",
            "challenge", "invite", "guess", "live", "conversation", "compose", "preview", "activity", "activity-unread", "saved", "collections", "saved-new", "saved-undo", "profile", "my-history", "appreciated", "pair", "field", "cover", "notebook", "journal",
        ])
        self.assertEqual(review.SCREENS["highlight"], "لمحات الأعضاء")
        self.assertEqual(review.SCREENS["thread"], "النقاش والردود")
        self.assertEqual(len(review.SCREENS) * len(review.VIEWS), 268)
        self.assertEqual({k: (v[0], v[1], v[-1]) for k, v in review.VIEWS.items()}, {
            "390-light": (390, 844, 100), "390-dark": (390, 844, 100),
            "320-light": (320, 640, 135), "1280-light": (1280, 900, 100),
        })

    def test_social_captures_in_every_view(self):
        # Use the app's PNG fixture for this filename test, keeping real view IDs.
        views = {k: (1024, 1024, *v[2:]) for k, v in review.VIEWS.items()}
        screens = (
            "highlight", "thread", "coffee-lobby", "coffee", "coffee-reply",
            "coffee-sent", "coffee-index", "coffee-index-drafts", "coffee-index-sent",
            "coffee-switch",
        )
        keys = [f"{s}-{v}" for s in screens for v in views]
        for key in keys:
            (self.folder / f"{key}.png").write_bytes(ICON)
        (self.folder / "highlights-390-light.png").write_bytes(ICON)
        (self.folder / "thread-1280-dark.png").write_bytes(ICON)
        with patch.dict(review.VIEWS, views):
            self.assertEqual(list(review.read_captures(self.folder)), keys)

    @patch.dict(review.VIEWS, {"390-light": (1024, 1024, "fixture", "test", 100)}, clear=True)
    def test_open_at_coffee_lobby(self):
        (self.folder / "coffee-lobby-390-light.png").write_bytes(ICON)
        self.assertEqual(self.invoke("--start", "coffee-lobby"), 0)
        html = (self.folder / review.DEFAULT_FILE).read_text(encoding="utf-8")
        self.assertIn('"start":"coffee-lobby"', html)
        with self.assertRaises(SystemExit):
            self.invoke("--start", "unknown")

    def test_invalid_images(self):
        self.assertTrue(review.valid_capture(ICON, (1024, 1024)))
        self.assertFalse(review.valid_capture(ICON, (390, 844)))
        corrupt = bytearray(ICON)
        corrupt[65] ^= 1
        for bad in (b"", b"<script>", ICON[:28], ICON[:-8], ICON + b"trailing", corrupt):
            with self.subTest(length=len(bad)):
                self.assertFalse(review.valid_capture(bad, (1024, 1024)))

    @patch.dict(review.VIEWS, {"390-dark": (1024, 1024, "fixture", "test", 100)}, clear=True)
    def test_partial_with_only_exact_regular_files(self):
        (self.folder / "results-390-dark.png").write_bytes(ICON)
        (self.folder / "private-390-dark.png").write_bytes(ICON)
        (self.folder / "journal-390-dark.png").symlink_to("private-390-dark.png")
        (self.folder / "saved-390-dark.png").write_bytes(b"</script><script>alert(0)</script>")
        (self.folder / "home-390-dark.png").mkdir()
        self.assertEqual(self.invoke("--require-all"), 1)
        html = (self.folder / review.DEFAULT_FILE).read_text(encoding="utf-8")
        payload = json.loads(re.search(
            r'<script id="data" type="application/json">(.*?)</script>', html
        ).group(1))
        self.assertEqual(list(payload["images"]), ["results-390-dark"])
        self.assertEqual(base64.b64decode(payload["images"]["results-390-dark"]), ICON)
        self.assertNotIn("alert(0)", html)
        self.assertEqual(self.invoke(), 0)
        with patch.dict(review.SCREENS, {"results": "وجهات النظر"}, clear=True):
            output = self.folder / "export" / "review.html"
            self.assertEqual(self.invoke("--require-all", "--output", str(output)), 0)
            self.assertTrue(output.is_file())
        with patch.object(review, "MAX_BYTES", len(ICON) - 1):
            self.assertFalse(review.read_captures(self.folder))

    def test_no_valid_photos_or_unsafe_output(self):
        for opts in ([], ["--output", str(self.folder / "logo.png")]):
            with self.assertRaises(SystemExit) as result:
                self.invoke(*opts)
            self.assertEqual(result.exception.code, 2)
        self.assertFalse((self.folder / review.DEFAULT_FILE).exists())

    def test_standalone_page(self):
        html = review.render({"test": "</script><script>alert(0)</script>"})
        self.assertIn('<html lang="ar" dir="rtl">', html)
        self.assertNotIn("</script><script>", html)
        self.assertNotIn("http", html.lower().replace("http-equiv", ""))
        self.assertIn("connect-src 'none'", html)
        script = re.search(r"<script>(.*?)</script>", html, re.S).group(1)
        digest = base64.b64encode(hashlib.sha256(script.encode()).digest()).decode("ascii")
        self.assertIn(f"script-src 'sha256-{digest}'", html)


if __name__ == "__main__":
    unittest.main()
