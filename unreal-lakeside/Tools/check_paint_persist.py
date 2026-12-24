"""Verify wall paint recolor and partial paint persistence across two real processes."""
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
sys.path.insert(0, str(ROOT / "tools/capture"))
import desktop

listing = subprocess.check_output(["tasklist", "/FI", "IMAGENAME eq UnrealEditor.exe", "/FO", "CSV", "/NH"])
if b'"unrealeditor.exe"' in listing.lower():
    raise SystemExit("UnrealEditor.exe is running; skipping GPU test")


def real_hashes():
    return {str(p): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in (PROJECT / "Saved/SaveGames").glob("*") if p.is_file()}


original = real_hashes()
out = Path(tempfile.mkdtemp(prefix="paint-persist-", dir=PROJECT / "Saved"))
archive = PROJECT / "docs/verification/paint_persist"
archive.mkdir(parents=True, exist_ok=True)
for old in archive.glob("paint_*.png"):
    old.unlink()
print(out, flush=True)

base = ["D:/ue5.9/UE_5.9/Engine/Binaries/Win64/UnrealEditor.exe",
        str(PROJECT / "LakesideCottageUE.uproject"), "-game", "-windowed",
        "-ResX=1600", "-ResY=900", "-nosplash", "-AgentMode", "-unattended",
        "-ExitTimeout=300", "-NoProgressTimeout=90", f"-UserDir={out}",
        "-LakesideSave=DisplayTrial", "-PaintPersistQA", "-ExecCmds=Lakeside.DisplayQA"]

runs = []
expected_shots = {
    0: ["paint_00_unpainted.png", "paint_01_partial_blue.png", "paint_02_blue_done.png", "paint_03_recolor_partial.png"],
    1: ["paint_04_reload_restored.png", "paint_05_reload_recolor_done.png"],
}
home_start = None
p0_progress = None

for phase in (0, 1):
    logs = out / "Saved/Logs"
    for old in logs.glob("*.result.json"):
        old.unlink()
    cmd = list(base) + (["-PaintResume", f"-PaintExpectedHome={home_start}"] if phase else [])
    with (out / f"console-{phase}.out").open("wb") as stream:
        status = desktop.run(cmd, stream, 280)
    assert real_hashes() == original, "real save files changed"
    result_files = list(logs.glob("*.result.json"))
    assert result_files, f"missing result json in phase {phase}"
    result = json.loads(result_files[0].read_text(encoding="utf-8-sig"))
    log = (logs / "LakesideCottageUE.log").read_text(encoding="utf-8-sig")
    (out / f"phase-{phase}.log").write_text(log, encoding="utf-8")
    (out / f"phase-{phase}.result.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
    assert status == 0 and result["reason"] == "ok" and result["log"]["errors"] == 0, {
        "phase": phase, "exit_code": status, "reason": result["reason"], "log": result["log"]}

    if phase == 0:
        m = re.search(r"PaintPersistQA home_start=(\d+)", log)
        assert m, "missing home_start log"
        home_start = int(m.group(1))
        assert home_start == 11, f"expected 11 initial home errands, got {home_start}"
        assert "PaintPersistQA complete resume=0" in log
        m = re.search(r"PaintPersistQA recolored progress0=([0-9.]+)", log)
        assert m, "missing recolored progress"
        p0_progress = float(m.group(1))
    else:
        assert "PaintPersistQA complete resume=1" in log
        assert "PaintPersistQA reset persisted cleanly" in log
        assert "PaintPersistQA debounce saved without release" in log
        assert "PaintPersistQA legacy completed label restored sage green" in log
        m = re.search(r"PaintPersistQA restored progress0=([0-9.]+)", log)
        assert m, "missing restored progress"
        assert abs(float(m.group(1)) - p0_progress) <= 0.002, (p0_progress, m.group(1))

    shots_dir = out / "Saved/Screenshots/WindowsEditor"
    for name in expected_shots[phase]:
        src = shots_dir / name
        assert src.is_file() and src.stat().st_size > 10000, f"missing screenshot {name}"
        shutil.copy2(src, archive / name)
    runs.append({"phase": phase, "exit_code": status, "screenshots": expected_shots[phase],
                 "reason": result["reason"]})

report = {"exit_code": 0, "real_saves_unchanged": True, "home_start": home_start,
          "recolored_progress0": p0_progress, "archive": str(archive), "runs": runs}
(out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
print(json.dumps(report, indent=2), flush=True)
