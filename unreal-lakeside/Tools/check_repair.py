"""Check plank repair through real input on the shared capture isolation desktop."""
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "unreal-lakeside"
sys.path.insert(0, str(ROOT / "tools/capture"))
import desktop

listing = subprocess.check_output(["tasklist", "/FI", "IMAGENAME eq UnrealEditor.exe", "/FO", "CSV", "/NH"])
if b'"unrealeditor.exe"' in listing.lower():
    raise SystemExit("UnrealEditor.exe is running; skipping GPU test")
out = Path(tempfile.mkdtemp(prefix="repair-", dir=PROJECT / "Saved"))
cmd = ["D:/ue5.9/UE_5.9/Engine/Binaries/Win64/UnrealEditor.exe",
       str(PROJECT / "LakesideCottageUE.uproject"), "-game", "-windowed",
       "-ResX=1600", "-ResY=900", "-nosplash", "-AgentMode", "-unattended",
       "-ExitTimeout=120", "-NoProgressTimeout=60", f"-UserDir={out}",
       "-LakesideSave=DisplayTrial", "-RepairShot", "-ExecCmds=Lakeside.DisplayQA"]
print(out, flush=True)
with (out / "console.out").open("wb") as stream:
    status = desktop.run(cmd, stream, 150)
assert status == 0, status
saved = out / "Saved"
result = json.loads(next((saved / "Logs").glob("*.result.json")).read_text(encoding="utf-8-sig"))
assert result["reason"] == "ok" and result["log"]["errors"] == 0, {k: result[k] for k in ("reason", "exit_request", "log")}
log = (saved / "Logs/LakesideCottageUE.log").read_text(encoding="utf-8-sig")
assert "slot=DisplayTrial" in log
assert "RepairQA completed input cooldown hold reset reload upgrade" in log
stages = re.findall(r"RepairQA stage=(\d+) hits=([\d.]+) elapsed=([\d.]+)", log)
assert len(stages) == 10, stages
shots = sorted((saved / "Screenshots/WindowsEditor").glob("*.png"))
assert len(shots) == 3, shots
report = {"exit_code": status, "stages": stages, "screenshots": [str(p) for p in shots]}
(out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
print(json.dumps(report, indent=2))
