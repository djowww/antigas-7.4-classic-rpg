import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class ItemEditorTests(unittest.TestCase):
    @unittest.skipUnless(shutil.which("node"), "Node.js is not installed")
    def test_item_editor_library(self):
        result = subprocess.run(["node", str(ROOT / "tests/js/item-editor-tests.js")],
                                capture_output=True, text=True, cwd=ROOT)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_editor_page_loads_only_local_scripts(self):
        page = (ROOT / "tools/editors/item-editor/index.html").read_text(encoding="utf-8")
        self.assertIn('<script src="lib.js"></script>', page)
        self.assertIn('<script src="app.js"></script>', page)
        self.assertNotIn("http://", page)
        self.assertNotIn("https://", page)


if __name__ == "__main__":
    unittest.main()
