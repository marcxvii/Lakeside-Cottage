"""Fast checks for pass/fail semantics. No GPU or player data required."""
from contextlib import redirect_stdout
from io import StringIO
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

import review


class ReviewTests(unittest.TestCase):
    def test_library(self):
        self.assertEqual(len(review.WORLDS), 6)
        for path in review.SUITES["all"]:
            with self.subTest(path=path):
                review.validate(review.read(path))

    def test_bad_names(self):
        for name in ("DUP", "../out", "a/b", "x.png", "", "COM1", None):
            with self.subTest(name=name), self.assertRaises(ValueError):
                review.validate({"shots": [{"name": "dup"}, {"name": name}]})

    def test_bad_values(self):
        for fields in ({"pos": [1, 2]}, {"ground": True}, {"time": 1.2}, {"weather": "typo"},
                       {"hud": "false"}, {"pitch": float("nan")}, {"action": "unknown"}, {"quailty": "low"}):
            with self.subTest(fields=fields), self.assertRaises(ValueError):
                review.validate({"shots": [{"name": "ok", **fields}]})

    def test_warning_filter_keeps_real_errors(self):
        warning = "WARNING: res://addons/cosmo_tree_gen/x invalid UID: x - using text path instead\n  at: X"
        with redirect_stdout(StringIO()) as stream:
            self.assertEqual(review.check_log(warning), 2)
            self.assertNotIn("invalid UID", stream.getvalue())
            self.assertIn("2 (see capture.log)", stream.getvalue())
            review.check_log(warning, True)
            self.assertIn(warning, stream.getvalue())
            for error in ("SCRIPT ERROR: bad", "ERROR: failed", "Shader compilation failed", "   SCRIPT ERROR: bad"):
                with self.assertRaises(ValueError):
                    review.check_log(warning + "\n" + error)

    def test_comparison_rejects_partial_pairs(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            a, b = root/"a", root/"b"
            for folder in (a, b):
                folder.mkdir()
                (folder/"day.png").touch()
            (a/"night.png").touch()
            for left, right in ((a, b), (b, a)):
                with self.assertRaisesRegex(ValueError, "night"):
                    review.compare(left, right, root/"result.png", 240, -1, False)
            review.write(b/"shots.json", [{"name": "day"}, {"name": "night"}])
            with self.assertRaisesRegex(ValueError, "Missing"):
                review.settings(b)

    def test_bad_camera(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            for i in range(2):
                folder = root/str(i)
                folder.mkdir()
                (folder/"day.png").touch()
                review.write(folder/"shots.json", [{"name": "day", "camera": [0, i, 0]}])
            with self.assertRaisesRegex(ValueError, "camera"):
                review.compare(root/"0", root/"1", root/"result.png", 240, -1, False)


if __name__ == "__main__":
    unittest.main()
