"""Interactive launcher for a human tester. Never used by automated captures."""
from datetime import datetime
import json
from pathlib import Path
import subprocess
import tempfile

import review


def main():
    engine = review.executable("godot")
    base = review.HERE / "output" / "trials"
    base.mkdir(parents=True, exist_ok=True)
    folder = Path(tempfile.mkdtemp(prefix=datetime.now().strftime("%Y%m%d-%H%M%S-"), dir=base))
    print("让这间屋亮起来", flush=True)
    cmd = [engine, "--path", str(review.HERE.parents[1] / "godot-lakeside"),
           "--script", str(review.HERE / "trial.gd"), "--", "--manual-trial", str(folder)]
    with (folder / "game.log").open("xb") as log:
        code = subprocess.call(cmd, stdout=log, stderr=subprocess.STDOUT)
    print("本次试玩记录", folder)
    if code or not (folder / "timing.json").exists():
        raise SystemExit("试玩异常结束，请检查 game.log")
    timing = json.loads((folder / "timing.json").read_text(encoding="utf8"))
    with (folder / "feedback.txt").open("x", encoding="utf-8-sig") as out:
        for label, key in [("首次亮灯", "first_light_ms"), ("完整通电", "powered_ms")]:
            ms = timing[key]
            value = "未达成" if ms is None else f"{ms / 1000:.3f} 秒"
            print(label, value, file=out)
        for question in ["是否给过场外提示，给了什么？", "在哪里卡住了？", "哪一下最爽？（玩家原话）"]:
            answer = input(question + " ")
            print(question, answer.strip() or "未记录", file=out, flush=True)
    print("已保存到", folder / "feedback.txt")


if __name__ == "__main__":
    main()
