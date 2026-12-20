"""Human launcher for the v3.0 Lakeside Cottage minimal playable loop.

Starts a fresh isolated story save in the lakeside cabin with v3_lifestyle
enabled (night horror & survival timers frozen, cash commission payout,
furniture shop unlocked, Before/After delivery modal, Horizon Beacon).
Never used by automated captures; timing is written to timing.json and
the 7 v3.0 acceptance questions are asked on exit.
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
    ("首次拉闸亮灯", "first_light_ms"),
    ("自家木屋收拾完成", "powered_ms"),
    ("接取老顾委托", "commission_accepted_ms"),
    ("抱起蓄电池", "battery_carried_ms"),
    ("安装蓄电池", "battery_installed_ms"),
    ("棚屋通电亮灯", "shed_powered_ms"),
    ("对岸远景灯亮起", "beacon_lit_ms"),
    ("老顾棚屋交房", "delivered_ms"),
    ("首次买家具装扮自家", "first_home_purchase_ms"),
    ("归家窗前看对岸亮灯", "window_ms"),
]

QUESTIONS = [
    "1. 进入游戏后，是否很快知道自己可以做什么？",
    "2. 清理、擦洗、修补、刷墙和摆放的操作本身是否具有舒适感？",
    "3. 翻新前后的视觉变化与对比面板是否足够明显？",
    "4. 完成老顾委托并拿到报酬时，是否具有真实的成就感？",
    "5. 拿到报酬后，是否愿意主动买家具改善自己的湖畔小屋？",
    "6. 湖畔风景与对岸亮灯是否足以让你主动停下脚步？",
    "7. 完成第一单后，是否真的想再接下一单？",
]


def main():
    engine = review.executable("godot")
    base = review.HERE / "output" / "trials"
    base.mkdir(parents=True, exist_ok=True)
    folder = Path(
        tempfile.mkdtemp(
            prefix=datetime.now().strftime("%Y%m%d-%H%M%S-") + "v3loop-", dir=base
        )
    )
    print(
        "已启动 Lakeside Cottage v3.0 最小可玩闭环试玩（独立存档，不影响主存档）。",
        flush=True,
    )
    print(
        "体验完：收拾自家 -> 接老顾委托 -> 交房收款 -> Tab 买家具装扮自家 -> 窗前看对岸亮灯 后按 Esc 退出。",
        flush=True,
    )
    cmd = [
        engine,
        "--path",
        str(review.HERE.parents[1] / "godot-lakeside"),
        "--script",
        str(review.HERE / "trial_v3.gd"),
        "--",
        "--manual-v3-trial",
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
        print("最终余额", f"¥{timing.get('funds', 0)}", file=out)
        print("自家购置件数", timing.get("home_bought_count", 0), file=out)
        print("日志 ERROR 行数", error_lines, file=out)
        perf = timing.get("performance") or {}
        if perf:
            print(
                f"性能: {perf.get('quality')} {perf.get('window_px')} "
                f"mean={perf.get('mean_fps', 0):.1f} FPS worst={perf.get('worst_ms', 0):.1f} ms",
                file=out,
            )
        print("\n--- 制作人试玩验收 ---", file=out)
        for q in QUESTIONS:
            try:
                ans = input(q + " ")
            except EOFError:
                ans = ""
            print(q, ans, file=out)
    print("反馈已保存至", folder / "feedback.txt")


if __name__ == "__main__":
    main()
