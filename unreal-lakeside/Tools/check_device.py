"""Check device closure and commission recovery across four isolated GPU processes."""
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
out = Path(tempfile.mkdtemp(prefix="device-", dir=PROJECT / "Saved"))
cmd = ["D:/ue5.9/UE_5.9/Engine/Binaries/Win64/UnrealEditor.exe",
       str(PROJECT / "LakesideCottageUE.uproject"), "-game", "-windowed",
       "-ResX=1600", "-ResY=900", "-nosplash", "-AgentMode", "-unattended",
       "-ExitTimeout=120", "-NoProgressTimeout=60", f"-UserDir={out}",
       "-LakesideSave=DisplayTrial", "-DeviceShot", "-ExecCmds=Lakeside.DisplayQA"]
print(out, flush=True)
reports = []
for phase in range(4):
    with (out / f"console-{phase}.out").open("wb") as stream:
        status = desktop.run(cmd + [f"-DevicePhase={phase}"], stream, 150)
    saved = out / "Saved"
    result = json.loads(next((saved / "Logs").glob("*.result.json")).read_text(encoding="utf-8-sig"))
    log = (saved / "Logs/LakesideCottageUE.log").read_text(encoding="utf-8-sig")
    (out / f"phase-{phase}.log").write_text(log, encoding="utf-8")
    (out / f"phase-{phase}.result.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
    assert status == 0, status
    assert result["reason"] == "ok" and result["log"]["errors"] == 0, (result["reason"], result["log"])
    assert "slot=DisplayTrial" in log
    assert f"DeviceQA completed phase={phase}" in log
    assert f"DeviceQA startup phase={phase} loaded={int(phase > 0)}" in log
    assert ("Arrival intro finished; quiet walk begins" in log) == (phase == 0)
    if phase > 0:
        assert "Arrival ringing started" not in log
    stages = re.findall(r"DeviceQA phase=(\d+) stage=(\d+) state=(\d+) home=(\d+) shed=(\d+) balance=(\d+) hint=(.*)", log)
    assert [int(row[1]) for row in stages] == list(range(12)), stages
    assert all(int(row[0]) == phase for row in stages)
    assert (saved / "SaveGames/DisplayTrial.sav").is_file()
    reports.append({"phase": phase, "exit_code": status, "stages": stages,
                    "save_sha256": hashlib.sha256((saved / "SaveGames/DisplayTrial.sav").read_bytes()).hexdigest()})
    print(f"Phase {phase} passed 12 stages", flush=True)
shots = sorted((saved / "Screenshots/WindowsEditor").glob("*.png"))
assert len(shots) == 7, shots
assert real_save_hashes() == original_saves, "Real save files changed during the isolated run"
report = {"runs": reports, "real_saves_unchanged": True, "screenshots": [str(p) for p in shots]}
(out / "report.json").write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")
print(f"Passed 48 stages across 4 processes, {len(shots)} screenshots; real saves unchanged")
print(out / "report.json")
