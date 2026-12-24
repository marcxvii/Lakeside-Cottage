"""Verify real Slate wheel, scrollbar drag and close recovery in device content."""
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "unreal-lakeside"
DEST = PROJECT / "docs/verification/device_scroll"
sys.path.insert(0, str(ROOT / "tools/capture"))
import desktop

listing = subprocess.check_output(["tasklist", "/FI", "IMAGENAME eq UnrealEditor.exe", "/FO", "CSV", "/NH"])
if b'"unrealeditor.exe"' in listing.lower():
    raise SystemExit("UnrealEditor.exe is running; skipping GPU test")


def real_save_hashes():
    return {str(p): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in (PROJECT / "Saved/SaveGames").glob("*") if p.is_file()}


original_saves = real_save_hashes()
out = Path(tempfile.mkdtemp(prefix="device-scroll-", dir=PROJECT / "Saved"))
cmd = ["D:/ue5.9/UE_5.9/Engine/Binaries/Win64/UnrealEditor.exe",
       str(PROJECT / "LakesideCottageUE.uproject"), "-game", "-windowed",
       "-ResX=1600", "-ResY=900", "-nosplash", "-AgentMode", "-unattended",
       "-ExitTimeout=120", "-NoProgressTimeout=60", f"-UserDir={out}",
       "-LakesideSave=DisplayTrial", "-DeviceScrollShot", "-ExecCmds=Lakeside.DisplayQA"]
print(out, flush=True)
with (out / "console.out").open("wb") as stream:
    status = desktop.run(cmd, stream, 180)
saved = out / "Saved"
result = json.loads(next((saved / "Logs").glob("*.result.json")).read_text(encoding="utf-8-sig"))
log_path = saved / "Logs/LakesideCottageUE.log"
log = log_path.read_text(encoding="utf-8-sig")
(out / "run.log").write_text(log, encoding="utf-8")
assert status == 0, status
assert result["reason"] == "ok" and result["log"]["errors"] == 0, (result["reason"], result["log"])
assert "slot=DisplayTrial" in log
assert "DeviceScrollQA completed" in log
stages = re.findall(r"DeviceScrollQA stage=(\d+) end=([\d.]+) wheel=([\d.]+) drag=([\d.]+)", log)
assert [int(r[0]) for r in stages] == list(range(8)), stages
assert len(re.findall(r"DeviceScrollQA stage=\d+ closed ok", log)) == 8
assert float(stages[0][1]) > 1 and float(stages[7][1]) > 1, stages
shots = sorted((saved / "Screenshots/WindowsEditor").glob("*.png"))
assert len(shots) == 6, shots
assert real_save_hashes() == original_saves, "Real save files changed during the isolated run"

digest = subprocess.run(
    [sys.executable, "D:/ue5.9/UE_5.9/Engine/Extras/AgentTools/ue_log_digest.py", str(log_path)],
    capture_output=True, text=True, encoding="utf-8", errors="replace")

DEST.mkdir(parents=True, exist_ok=True)
for old in DEST.glob("*.png"):
    old.unlink()
copied = []
for p in shots:
    target = DEST / p.name
    shutil.copy2(p, target)
    copied.append(str(target.relative_to(PROJECT)).replace("\\", "/"))
report = {
    "exit_code": status,
    "reason": result["reason"],
    "log_errors": result["log"]["errors"],
    "stages": stages,
    "overflow_stages": [int(r[0]) for r in stages if float(r[1]) > 1],
    "fitting_stages": [int(r[0]) for r in stages if float(r[1]) <= 1],
    "real_saves_unchanged": True,
    "screenshots": copied,
    "log_digest": digest.stdout[-3000:],
}
(DEST / "result.json").write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")
print(f"Passed 8 device content and close scenarios, {len(shots)} screenshots; real saves unchanged")
print(DEST / "result.json")
