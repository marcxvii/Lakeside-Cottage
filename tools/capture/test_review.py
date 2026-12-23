"""Fast checks for pass/fail semantics. No GPU or player data required."""
from contextlib import redirect_stderr, redirect_stdout
from io import StringIO
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
import subprocess
import sys
from tempfile import TemporaryFile

from unittest.mock import patch

import regression
import review
import guard_godot


class ReviewTests(unittest.TestCase):
    def test_regression_scratch_lifetime(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            (root / "project.godot").touch()
            base = root / "Lakeside-Cottage"
            output = root / "logs"
            argv = ["regression.py", "save", "--project", str(root)]

            def simulate(args, folder, scratch):
                (scratch / "trial.json").touch()
                (folder / "save.log").touch()
                if not args.output:
                    raise ValueError("failed case")

            with patch.object(review, "temp_root", return_value=base), \
                    patch.object(regression, "run_cases", side_effect=simulate):
                with patch.object(sys, "argv", argv), redirect_stderr(StringIO()):
                    with self.assertRaisesRegex(ValueError, "failed case"):
                        regression.main()
                retained, = base.iterdir()
                with patch.object(sys, "argv", argv + ["--output", str(output)]):
                    regression.main()
                self.assertEqual(list(base.iterdir()), [retained])
                self.assertTrue((retained / "trial.json").is_file())
                self.assertTrue((output / "save.log").is_file())

    def test_player_text_separators(self):
        from check_copy import violations
        with TemporaryDirectory() as folder:
            path = Path(folder) / "scripts" / "sample.gd"
            path.parent.mkdir()
            for text in ("接单 · 交房", "老顾  ▸  你好", "接单 / 交房", "清理——交房", "进度｜结算", r"\u00b7"):
                path.write_text(f'label.text = "{text}"', encoding="utf8")
                self.assertEqual(len(list(violations(Path(folder)))), 1)
            path.write_text('label.text = "修好桥灯 1/3" # 注释 · 示例', encoding="utf8")
            self.assertFalse(list(violations(Path(folder))))

    def test_launch_guard(self):
        for cmd in ('godot --path godot-lakeside',
                    'godot --headless --quit; "$GODOT" --path godot-lakeside --script test_save.gd',
                    'for i in 1 2 3; do "$GODOT" --script ../tools/capture/test_story.gd; done',
                    '& "C:/Tools/Godot_v4.8-stable_win64_console.exe" --path godot-lakeside',
                    'godot -s tools/capture/capture.gd'):
            self.assertTrue(guard_godot.unsafe(cmd), cmd)
        for cmd in ('godot --path godot-lakeside --headless --quit', 'godot --version',
                    'cat /c/tools/godot.cmd', 'python -B tools/capture/test_review.py',
                    'pwsh -File tools/capture/capture.ps1 -Regression all -Godot C:/tools/godot.exe'):
            self.assertFalse(guard_godot.unsafe(cmd), cmd)

    @unittest.skipUnless(sys.platform == 'win32', 'Windows desktop isolation')
    def test_background_desktop(self):
        import desktop
        probe = """
import ctypes as c
user = c.windll.user32
user.GetThreadDesktop.restype = c.c_void_p
handle = user.GetThreadDesktop(c.windll.kernel32.GetCurrentThreadId())
name = c.create_unicode_buffer(256)
size = c.c_ulong()
assert user.GetUserObjectInformationW(c.c_void_p(handle), 2, name, c.sizeof(name), c.byref(size))
print(name.value)
"""
        with TemporaryFile() as log:
            self.assertEqual(desktop.run([sys.executable, '-c', probe], log, 10), 0)
            log.seek(0)
            self.assertRegex(log.read().strip(), rb'^Lakeside-[0-9a-f]{32}$')
            with self.assertRaises(subprocess.TimeoutExpired):
                desktop.run([sys.executable, '-c', 'import time; time.sleep(5)'], log, 0.1)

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
