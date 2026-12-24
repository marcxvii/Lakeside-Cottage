"""Check furniture placement through real input on the shared capture isolation desktop."""
import hashlib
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
def real_save_hashes():
    return {str(p): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in (PROJECT / "Saved/SaveGames").glob("*") if p.is_file()}

original_saves = real_save_hashes()
out = Path(tempfile.mkdtemp(prefix="furniture-", dir=PROJECT / "Saved"))
cmd = ["D:/ue5.9/UE_5.9/Engine/Binaries/Win64/UnrealEditor.exe",
       str(PROJECT / "LakesideCottageUE.uproject"), "-game", "-windowed",
       "-ResX=1600", "-ResY=900", "-nosplash", "-AgentMode", "-unattended",
       "-ExitTimeout=120", "-NoProgressTimeout=60", f"-UserDir={out}",
       "-LakesideSave=DisplayTrial", "-FurnitureShot", "-ExecCmds=Lakeside.DisplayQA"]
print(out, flush=True)
reports = []
for reload in (False, True):
    args = cmd + (["-FurnitureReload"] if reload else [])
    with (out / ("reload-console.out" if reload else "console.out")).open("wb") as stream:
        status = desktop.run(args, stream, 150)
    assert status == 0, status
    saved = out / "Saved"
    result = json.loads(next((saved / "Logs").glob("*.result.json")).read_text(encoding="utf-8-sig"))
    assert result["reason"] == "ok" and result["log"]["errors"] == 0, (result["reason"], result["log"])
    log = (saved / "Logs/LakesideCottageUE.log").read_text(encoding="utf-8-sig")
    (out / ("reload.log" if reload else "placement.log")).write_text(log, encoding="utf-8")
    assert "slot=DisplayTrial" in log
    assert f"FurnitureQA completed stage={33 if reload else 24}" in log
    stages = re.findall(r"FurnitureQA stage=(\d+) count=(\d+) balance=(\d+) records=(\d+)", log)
    assert [int(stage[0]) for stage in stages] == list(range(30, 33) if reload else range(24)), stages
    reports.append({"reload": reload, "exit_code": status, "stages": stages})
shots = sorted((saved / "Screenshots/WindowsEditor").glob("*.png"))
assert len(shots) == 8, shots
assert real_save_hashes() == original_saves, "Real save files changed during the isolated run"
report = {"runs": reports, "real_saves_unchanged": True, "screenshots": [str(p) for p in shots]}
(out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
print(f"Passed 24 placement stages and 3 restart stages, {len(shots)} screenshots; real saves unchanged")
print(out / "report.json")
