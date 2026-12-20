"""Human launcher for the M2 first-night blind test. Never used by captures."""

from datetime import datetime
import json
from pathlib import Path
import subprocess
import tempfile

import review


def fmt_ms(ms):
    return "未发生" if ms is None else f"{ms / 1000:.3f} 秒"


def main():
    engine = review.executable("godot")
    base = review.HERE / "output" / "trials"
    base.mkdir(parents=True, exist_ok=True)
    folder = Path(
        tempfile.mkdtemp(
            prefix=datetime.now().strftime("%Y%m%d-%H%M%S-") + "m2night-", dir=base
        )
    )
    print("在屋里过一夜，等到清晨再退出并填写反馈。", flush=True)
    cmd = [
        engine,
        "--path",
        str(review.HERE.parents[1] / "godot-lakeside"),
        "--script",
        str(review.HERE / "trial_m2.gd"),
        "--",
        "--manual-night-trial",
        str(folder),
    ]
    with (folder / "game.log").open("xb") as log:
        code = subprocess.call(cmd, stdout=log, stderr=subprocess.STDOUT)
    print("本次试玩记录", folder)
    if code or not (folder / "timing.json").exists():
        raise SystemExit("试玩异常结束，请检查 game.log")
    timing = json.loads((folder / "timing.json").read_text(encoding="utf8"))
    log_text = (folder / "game.log").read_text(encoding="utf8", errors="replace")
    error_lines = sum(1 for line in log_text.splitlines() if "ERROR" in line)
    with (folder / "feedback.txt").open("x", encoding="utf-8-sig") as out:
        if timing.get("morning_ms") is None:
            print("未完夜：中途退出，未等到清晨结算", file=out)
        print("敲门声出现", fmt_ms(timing.get("knock_started_ms")), file=out)
        print(
            "敲门结果",
            timing.get("knock_trigger") or "未结算",
            fmt_ms(timing.get("knock_resolved_ms")),
            file=out,
        )
        print("窗外出现", fmt_ms(timing.get("window_started_ms")), file=out)
        print(
            "窗外结果",
            timing.get("window_trigger") or "未结算",
            fmt_ms(timing.get("window_resolved_ms")),
            file=out,
        )
        print("清晨结算", fmt_ms(timing.get("morning_ms")), file=out)
        for line in timing.get("settlement_lines") or []:
            print("结算原文:", line, file=out)
        print("日志 ERROR 行数", error_lines, file=out)
        for question in [
            "是否给过场外提示，给了什么？",
            "是否察觉敲门声？做了什么？（拉门闩/开门/关灯静立/没理）",
            "是否察觉窗外的人影或玻璃起霜？做了什么？（拉窗帘/手电/偷看/没理）",
            "清晨结算写了昨晚什么？你能复述吗？",
            "在哪里卡住了？",
            "最有感的一下？（玩家原话）",
        ]:
            answer = input(question + " ")
            print(question, answer.strip() or "未记录", file=out, flush=True)
    print("已保存到", folder / "feedback.txt")


if __name__ == "__main__":
    main()
