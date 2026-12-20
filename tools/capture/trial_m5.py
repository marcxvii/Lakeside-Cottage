"""Human launcher for the M5 30-minute vertical-slice playtest.

Starts a fresh isolated story save in the ruined lakeside cabin and lets
the player run the whole slice blind (renovation -> first night ->
Laogu commission -> shed delivery + Horizon Beacon -> second night).
Never used by automated captures; timing is written to timing.json and
the Go/No-Go melt-down questions are asked on exit.
"""

from datetime import datetime
import json
from pathlib import Path
import subprocess
import tempfile

import review


def fmt_ms(ms):
    return "未发生" if ms is None else f"{ms / 1000:.1f} 秒"


MILESTONES = [
    ("首次亮灯（拉闸）", "first_light_ms"),
    ("木屋通电完成", "powered_ms"),
    ("接老顾委托", "commission_accepted_ms"),
    ("抱起蓄电池", "battery_carried_ms"),
    ("蓄电池装入棚屋", "battery_installed_ms"),
    ("棚屋通电", "shed_powered_ms"),
    ("对岸远景灯亮起", "beacon_lit_ms"),
    ("交房交付", "delivered_ms"),
    ("次日老顾报平安", "laogu_living_ms"),
    ("首次清晨结算", "morning_ms"),
    ("请求切自由沙盒（被拦）", "first_sandbox_request_ms"),
]


def main():
    engine = review.executable("godot")
    base = review.HERE / "output" / "trials"
    base.mkdir(parents=True, exist_ok=True)
    folder = Path(
        tempfile.mkdtemp(
            prefix=datetime.now().strftime("%Y%m%d-%H%M%S-") + "m5slice-", dir=base
        )
    )
    print(
        "从破木屋开始，按右上角任务卡一步步走：翻新通电 → 过夜 → 接单去栈桥 → "
        "交房亮灯 → 第二夜看对岸。约 30 分钟，待到第二天清晨再退出。",
        flush=True,
    )
    cmd = [
        engine,
        "--path",
        str(review.HERE.parents[1] / "godot-lakeside"),
        "--script",
        str(review.HERE / "trial_m5.gd"),
        "--",
        "--manual-slice-trial",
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
        for label, key in MILESTONES:
            print(label, fmt_ms(timing.get(key)), file=out)
        for morning in timing.get("mornings") or []:
            print(
                f"第 {morning.get('night_day')} 夜清晨 {fmt_ms(morning.get('ms'))}",
                file=out,
            )
            for line in morning.get("lines") or []:
                print("  结算原文:", line, file=out)
        for event in timing.get("warnings") or []:
            print(
                "橘子预警",
                event.get("id"),
                event.get("direction"),
                fmt_ms(event.get("ms")),
                file=out,
            )
        for event in timing.get("events_started") or []:
            print("夜晚事件出现", event.get("id"), fmt_ms(event.get("ms")), file=out)
        for event in timing.get("events_resolved") or []:
            print(
                "夜晚事件结果",
                event.get("id"),
                event.get("trigger"),
                fmt_ms(event.get("ms")),
                file=out,
            )
        print("日志 ERROR 行数", error_lines, file=out)
        perf = timing.get("performance") or {}
        if perf:
            print(
                "性能",
                perf.get("quality"),
                perf.get("window_px"),
                f"frames={perf.get('frames')} over_33ms={perf.get('over_33ms')} "
                f"worst_ms={perf.get('worst_ms')} mean_fps={perf.get('mean_fps')}",
                file=out,
            )
        print("---- Go/No-Go 四项熔断反馈 ----", file=out)
        for question in [
            "是否给过场外提示，给了什么？（Go/No-Go 前提：必须无提示）",
            "【熔断1】玩完后是否主动想继续玩下一单？为什么？",
            "【熔断2】你能复述昨晚门外/窗外/屋顶发生了什么、你做了什么吗？",
            "【熔断3】交房瞬间对岸亮灯是否想拍照或感叹？原话是什么？",
            "【熔断4】有没有卡住超过 1 分钟、或觉得廉价/敷衍的地方？",
            "入夜骤静和对讲机/电台音效有没有层次感？最难忘的一下声音？",
            "橘子夜里预警你注意到了吗？第一夜和第二夜分别有什么不同感受？",
            "最有感的一下？（玩家原话）",
        ]:
            answer = input(question + " ")
            print(question, answer.strip() or "未记录", file=out, flush=True)
    print("已保存到", folder / "feedback.txt")


if __name__ == "__main__":
    main()
