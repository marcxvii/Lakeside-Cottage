"""Cross-activity home errands after the real first-order flow, using isolated GPU/input.

By default run check_order_flow.py to produce the seed. --seed may reuse a
validated isolated order-flow directory. Copies only its QA save into a fresh
UserDir, preserving the original evidence and the producer's real save files.
Standing positions are fixtures; pickups, tool switching, bin deposit, install,
phone keys and all six wall strips use the actual input/tool-ray path.
"""
import argparse
import hashlib
import json
from pathlib import Path
import runpy
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "unreal-lakeside"
sys.path.insert(0, str(ROOT / "tools/capture"))
import desktop

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--seed", type=Path)
args = parser.parse_args()
listing = subprocess.check_output(["tasklist", "/FI", "IMAGENAME eq UnrealEditor.exe", "/FO", "CSV", "/NH"])
if b'"unrealeditor.exe"' in listing.lower():
    raise SystemExit("UnrealEditor.exe is running; skipping GPU test")

def hashes():
    return {str(p): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in (PROJECT / "Saved/SaveGames").glob("*") if p.is_file()}

original = hashes()
seed = args.seed
if seed is None:
    seed = runpy.run_path(str(PROJECT / "Tools/check_order_flow.py"))["out"]
seed = seed.resolve()
report = json.loads((seed / "report.json").read_text(encoding="utf-8"))
assert report["balance_after_delivery_and_purchase"] == 1120
assert report["real_saves_unchanged"] and len(report["runs"]) == 2
assert all(r["exit_code"] == 0 and r["result"]["reason"] == "ok" and r["result"]["log"]["errors"] == 0 for r in report["runs"])
save = seed / "Saved/SaveGames/DisplayTrial.sav"
seed_hash = hashlib.sha256(save.read_bytes()).hexdigest()
assert seed_hash == report["runs"][-1]["save_sha256"], "seed changed since validated order flow"
out = Path(tempfile.mkdtemp(prefix="home-flow-", dir=PROJECT / "Saved"))
(out / "Saved/SaveGames").mkdir(parents=True)
shutil.copy2(save, out / "Saved/SaveGames/DisplayTrial.sav")
print(out, flush=True)
base = ["D:/ue5.9/UE_5.9/Engine/Binaries/Win64/UnrealEditor.exe",
        str(PROJECT / "LakesideCottageUE.uproject"), "-game", "-windowed",
        "-ResX=1600", "-ResY=900", "-nosplash", "-AgentMode", "-unattended",
        "-ExitTimeout=240", "-NoProgressTimeout=60", f"-UserDir={out}",
        "-LakesideSave=DisplayTrial", "-HomeFlowShot", "-ExecCmds=Lakeside.DisplayQA"]
runs = []
for phase in (0, 1):
    logs = out / "Saved/Logs"
    for old in logs.glob("*.result.json"):
        old.unlink()
    with (out / f"console-{phase}.out").open("wb") as stream:
        status = desktop.run(base + (["-HomeResume"] if phase else []), stream, 210)
    result_files = list(logs.glob("*.result.json"))
    assert result_files, "missing process result"
    result = json.loads(result_files[0].read_text(encoding="utf-8-sig"))
    log = (logs / "LakesideCottageUE.log").read_text(encoding="utf-8-sig")
    (out / f"phase-{phase}.log").write_text(log, encoding="utf-8")
    (out / f"phase-{phase}.result.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
    assert hashes() == original, "real saves changed"
    assert status == 0 and result["reason"] == "ok" and result["log"]["errors"] == 0, (status, result)
    marker = "HomeFlowQA resume complete" if phase else "HomeFlowQA complete"
    assert marker in log and "HomeFlowQA failed" not in log
    if phase == 0:
        assert all(f"HomeFlowQA stage={i} " in log for i in range(19))
        assert "HomeFlowQA carry tool switch safe drop tool=4 home=10" in log
    shots = sorted(p.name for p in (out / "Saved/Screenshots/WindowsEditor").glob("home_*.png"))
    required = ["home_01.png", "home_06.png", "home_08.png", "home_15.png", "home_17.png"]
    if phase:
        required.append("home_19_restart.png")
    assert all(p in shots for p in required), shots
    runs.append({"phase": phase, "result": result, "exit_code": status, "screenshots": shots})
    print(f"Home phase {phase} passed", flush=True)
assert hashlib.sha256(save.read_bytes()).hexdigest() == seed_hash, "seed was modified"
(out / "report.json").write_text(json.dumps({"seed": str(seed), "seed_sha256": seed_hash,
    "real_saves_unchanged": True, "runs": runs}, ensure_ascii=False, indent=2), encoding="utf-8")
print(out / "report.json")
