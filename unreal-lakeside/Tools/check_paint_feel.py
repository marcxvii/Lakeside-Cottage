"""Verify roller sleeve tint, point-origin spread, wet sheen decay and shots in isolated desktop GPU."""
import hashlib
import json
from pathlib import Path
import shutil
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "unreal-lakeside"
sys.path.insert(0, str(ROOT / "tools/capture"))
import desktop

import subprocess
listing = subprocess.check_output(["tasklist", "/FI", "IMAGENAME eq UnrealEditor.exe", "/FO", "CSV", "/NH"])
if b'"unrealeditor.exe"' in listing.lower():
    raise SystemExit("UnrealEditor.exe is running; skipping GPU test")


def real_hashes():
    return {str(p): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in (PROJECT / "Saved/SaveGames").glob("*") if p.is_file()}


original = real_hashes()
out = Path(tempfile.mkdtemp(prefix="paint-feel-", dir=PROJECT / "Saved"))
archive = PROJECT / "docs/verification/paint_feel"
archive.mkdir(parents=True, exist_ok=True)
for old in archive.glob("paint_feel_*.png"):
    old.unlink()

shots = [
    "paint_feel_0_before.png",
    "paint_feel_1_spread_partial.png",
    "paint_feel_2_blue_done.png",
    "paint_feel_3_brown_sleeve.png",
]
cmd = [
    "D:/ue5.9/UE_5.9/Engine/Binaries/Win64/UnrealEditor.exe",
    str(PROJECT / "LakesideCottageUE.uproject"), "-game", "-windowed",
    "-ResX=1600", "-ResY=900", "-nosplash", "-AgentMode", "-unattended",
    "-ExitTimeout=300", "-NoProgressTimeout=90", f"-UserDir={out}",
    "-LakesideSave=DisplayTrial", "-PaintFeelQA", "-ExecCmds=Lakeside.DisplayQA",
]
with (out / "console.out").open("wb") as stream:
    status = desktop.run(cmd, stream, 240)

assert real_hashes() == original, "real save files changed"
result_files = list((out / "Saved/Logs").glob("*.result.json"))
assert result_files, "missing result json"
result = json.loads(result_files[0].read_text(encoding="utf-8-sig"))
log = (out / "Saved/Logs/LakesideCottageUE.log").read_text(encoding="utf-8-sig")
(out / "run.log").write_text(log, encoding="utf-8")
assert status == 0 and result["reason"] == "ok" and result["log"]["errors"] == 0, {
    "exit_code": status, "reason": result["reason"], "log": result["log"]}
assert "PaintFeelQA complete" in log, "did not reach completion log"

shots_dir = out / "Saved/Screenshots/WindowsEditor"
for name in shots:
    src = shots_dir / name
    assert src.is_file() and src.stat().st_size > 10000, f"missing {name}"
    shutil.copy2(src, archive / name)

report = {"exit_code": status, "reason": result["reason"], "log_summary": result["log"],
          "real_saves_unchanged": True, "screenshots": shots, "run_dir": str(out), "archive": str(archive)}
(out / "report.json").write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")
print(json.dumps(report, indent=2, ensure_ascii=False))
