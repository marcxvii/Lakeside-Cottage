"""Verify bottom tool pill dedup and cleared-target convergence on the isolated GPU desktop."""

import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "unreal-lakeside"
sys.path.insert(0, str(ROOT / "tools/capture"))
import desktop

listing = subprocess.check_output(
    ["tasklist", "/FI", "IMAGENAME eq UnrealEditor.exe", "/FO", "CSV", "/NH"]
)
if b'"unrealeditor.exe"' in listing.lower():
    raise SystemExit("UnrealEditor.exe is running; skipping GPU test")


def real_hashes():
    return {
        str(p): hashlib.sha256(p.read_bytes()).hexdigest()
        for p in (PROJECT / "Saved/SaveGames").glob("*")
        if p.is_file()
    }


original = real_hashes()
out = Path(tempfile.mkdtemp(prefix="tool-pill-", dir=PROJECT / "Saved"))
archive = PROJECT / "docs/verification/tool_pill"
archive.mkdir(parents=True, exist_ok=True)
for old in archive.glob("tool_pill_*.png"):
    old.unlink()

shots = [
    "tool_pill_0_hammer_unfocused.png",
    "tool_pill_1_hammer_aim.png",
    "tool_pill_2_hammer_all_done.png",
    "tool_pill_3_mop_unfocused.png",
    "tool_pill_4_mop_aim.png",
    "tool_pill_5_mop_all_done.png",
    "tool_pill_6_roller_unfocused.png",
    "tool_pill_7_roller_aim.png",
    "tool_pill_8_hammer_complete_now.png",
    "tool_pill_9_hammer_after_load.png",
]
cmd = [
    "D:/ue5.9/UE_5.9/Engine/Binaries/Win64/UnrealEditor.exe",
    str(PROJECT / "LakesideCottageUE.uproject"),
    "-game",
    "-windowed",
    "-ResX=1600",
    "-ResY=900",
    "-nosplash",
    "-AgentMode",
    "-unattended",
    "-ExitTimeout=300",
    "-NoProgressTimeout=90",
    f"-UserDir={out}",
    "-LakesideSave=DisplayTrial",
    "-ToolPillShot",
    "-ExecCmds=Lakeside.DisplayQA",
]
with (out / "console.out").open("wb") as stream:
    status = desktop.run(cmd, stream, 300)

assert real_hashes() == original, "real save files changed"
result_files = list((out / "Saved/Logs").glob("*.result.json"))
assert result_files, "missing result json"
result = json.loads(result_files[0].read_text(encoding="utf-8-sig"))
log = (out / "Saved/Logs/LakesideCottageUE.log").read_text(encoding="utf-8-sig")
(out / "run.log").write_text(log, encoding="utf-8")
assert status == 0 and result["reason"] == "ok" and result["log"]["errors"] == 0, {
    "exit_code": status,
    "reason": result["reason"],
    "log": result["log"],
}
assert "ToolPillQA completed focus clear reset reload" in log, (
    "did not reach completion log"
)

stages = [line for line in log.splitlines() if "ToolPillQA stage=" in line]
assert len(stages) == 10, stages

shots_dir = out / "Saved/Screenshots/WindowsEditor"
for name in shots:
    src = shots_dir / name
    assert src.is_file() and src.stat().st_size > 10000, f"missing {name}"
    shutil.copy2(src, archive / name)

report = {
    "exit_code": status,
    "reason": result["reason"],
    "log_summary": result["log"],
    "stages": stages,
    "real_saves_unchanged": True,
    "screenshots": [str(archive / name) for name in shots],
    "run_dir": str(out),
}
(out / "report.json").write_text(
    json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8"
)
print(json.dumps(report, indent=2, ensure_ascii=False))
