"""Check heavy item placement through real input on the shared capture isolation desktop."""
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
out = Path(tempfile.mkdtemp(prefix="carry-", dir=PROJECT / "Saved"))
cmd = ["D:/ue5.9/UE_5.9/Engine/Binaries/Win64/UnrealEditor.exe",
       str(PROJECT / "LakesideCottageUE.uproject"), "-game", "-windowed",
       "-ResX=1600", "-ResY=900", "-nosplash", "-AgentMode", "-unattended",
       "-ExitTimeout=120", "-NoProgressTimeout=60", f"-UserDir={out}",
       "-LakesideSave=DisplayTrial", "-CarryShot", "-ExecCmds=Lakeside.DisplayQA"]
print(out, flush=True)
with (out / "console.out").open("wb") as stream:
    status = desktop.run(cmd, stream, 150)
assert status == 0, status
saved = out / "Saved"
result = json.loads(next((saved / "Logs").glob("*.result.json")).read_text(encoding="utf-8-sig"))
assert result["reason"] == "ok" and result["log"]["errors"] == 0, (result["reason"], result["log"])
log = (saved / "Logs/LakesideCottageUE.log").read_text(encoding="utf-8-sig")
assert "slot=DisplayTrial" in log
assert "CarryQA completed pickup blocked drop tool install reset reload bounce slide silent interrupt" in log
assert "CarryQA bounce sampled" in log and "CarryQA slide sampled" in log and "CarryQA landed sampled" in log
assert "CarryQA slide reset sampled" in log and "CarryQA silent interrupt sampled" in log
assert "occupied=1 savelabel=1 stats=1" in log
stages = re.findall(r"CarryQA stage=(\d+) carried=(\d+) installed=(\d+)", log)
assert len(stages) == 22, stages
assert [int(s[0]) for s in stages] == list(range(22)), stages
shots = sorted((saved / "Screenshots/WindowsEditor").glob("*.png"))
assert len(shots) == 8, shots
report = {"exit_code": status, "stages": stages, "screenshots": [str(p) for p in shots]}
(out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
print(json.dumps(report, indent=2))
