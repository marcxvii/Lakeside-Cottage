"""Run the save/story SceneTrees with the same desktop isolation as screenshots."""

import argparse
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

import review


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("case", choices=("save", "story", "all"))
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    review.require((args.project / "project.godot").is_file(), "Missing project.godot")
    if args.output:
        args.output.mkdir(parents=True)
    base = review.temp_root()
    base.mkdir(parents=True, exist_ok=True)
    scratch = Path(tempfile.mkdtemp(prefix="regression-", dir=base)).resolve()
    folder = args.output or scratch
    try:
        run_cases(args, folder, scratch)
    except BaseException:
        print("Retained regression data:", scratch, file=sys.stderr)
        raise
    shutil.rmtree(scratch)


def run_cases(args, folder, scratch):
    print("Logs:", folder.resolve(), flush=True)
    for name, expected in [("save", 22), ("story", 2)]:
        if args.case not in (name, "all"):
            continue
        cmd = [
            review.executable(args.godot),
            "--path",
            str(args.project),
            "--audio-driver",
            "Dummy",
            "--script",
            str(review.HERE / f"test_{name}.gd"),
            "--",
            "--isolated-regression",
            scratch.as_posix(),
        ]
        log = folder / f"{name}.log"
        with log.open("xb") as stream:
            if sys.platform == "win32":
                import desktop

                code = desktop.run(cmd, stream, 240)
            else:
                code = subprocess.run(
                    cmd, stdout=stream, stderr=subprocess.STDOUT, timeout=240
                ).returncode
        text = log.read_text(encoding="utf8", errors="replace")
        review.check_log(text)
        passed = re.findall(r"^PASS .*", text, re.M)
        print(*passed, sep="\n")
        review.require(
            code == 0 and len(passed) == expected,
            f"Incomplete {name} regression: {log}",
        )


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.SubprocessError) as exc:
        sys.exit(str(exc))
