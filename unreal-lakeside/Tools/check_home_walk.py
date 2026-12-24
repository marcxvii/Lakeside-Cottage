"""Continuous on-foot home errands after the real first-order flow.

By default run check_order_flow.py to produce the seed. --seed may reuse a
validated isolated order-flow directory. Copies only its QA save into a fresh
UserDir, preserving the original evidence and the producer's real save files.

Phase 0 walks every leg between stations with the collision A* walker (no
teleports after load) and finishes all eleven home errands through the actual
input/tool-ray path, then opens the study door, checks the settlement mail on
the computer and walks again after closing it. Phase 1 restarts the process,
verifies the restored progress and walks again.
"""

import argparse
import hashlib
import json
import re
import runpy
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "unreal-lakeside"
sys.path.insert(0, str(ROOT / "tools/capture"))
import desktop

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--seed", type=Path)
args = parser.parse_args()
listing = subprocess.check_output(
    ["tasklist", "/FI", "IMAGENAME eq UnrealEditor.exe", "/FO", "CSV", "/NH"]
)
if b'"unrealeditor.exe"' in listing.lower():
    raise SystemExit("UnrealEditor.exe is running; skipping GPU test")


def hashes():
    return {
        str(p): hashlib.sha256(p.read_bytes()).hexdigest()
        for p in (PROJECT / "Saved/SaveGames").glob("*")
        if p.is_file()
    }


original = hashes()
seed = args.seed
if seed is None:
    seed = runpy.run_path(str(PROJECT / "Tools/check_order_flow.py"))["out"]
seed = seed.resolve()
report = json.loads((seed / "report.json").read_text(encoding="utf-8"))
assert report["balance_after_delivery_and_purchase"] == 1120
assert report["real_saves_unchanged"] and len(report["runs"]) == 2
assert all(
    r["exit_code"] == 0
    and r["result"]["reason"] == "ok"
    and r["result"]["log"]["errors"] == 0
    for r in report["runs"]
)
save = seed / "Saved/SaveGames/DisplayTrial.sav"
seed_hash = hashlib.sha256(save.read_bytes()).hexdigest()
assert seed_hash == report["runs"][-1]["save_sha256"], "seed changed since order flow"
out = Path(tempfile.mkdtemp(prefix="home-walk-", dir=PROJECT / "Saved"))
(out / "Saved/SaveGames").mkdir(parents=True)
shutil.copy2(save, out / "Saved/SaveGames/DisplayTrial.sav")
print(out, flush=True)
base = [
    "D:/ue5.9/UE_5.9/Engine/Binaries/Win64/UnrealEditor.exe",
    str(PROJECT / "LakesideCottageUE.uproject"),
    "-game",
    "-windowed",
    "-ResX=1600",
    "-ResY=900",
    "-nosplash",
    "-AgentMode",
    "-unattended",
    "-ExitTimeout=540",
    "-NoProgressTimeout=120",
    f"-UserDir={out}",
    "-LakesideSave=DisplayTrial",
    "-HomeFlowShot",
    "-HomeWalkShot",
    "-ExecCmds=Lakeside.DisplayQA",
]
runs = []
travel_cm = None
for phase in (0, 1):
    logs = out / "Saved/Logs"
    for old in logs.glob("*.result.json"):
        old.unlink()
    with (out / f"console-{phase}.out").open("wb") as stream:
        status = desktop.run(
            base + (["-HomeResume"] if phase else []),
            stream,
            600 if phase == 0 else 300,
        )
    result_files = list(logs.glob("*.result.json"))
    assert result_files, "missing process result"
    result = json.loads(result_files[0].read_text(encoding="utf-8-sig"))
    log = (logs / "LakesideCottageUE.log").read_text(encoding="utf-8-sig")
    (out / f"phase-{phase}.log").write_text(log, encoding="utf-8")
    (out / f"phase-{phase}.result.json").write_text(
        json.dumps(result, indent=2), encoding="utf-8"
    )
    assert hashes() == original, "real saves changed"
    assert status == 0 and result["reason"] == "ok" and result["log"]["errors"] == 0, (
        status,
        result,
    )
    assert "HomeWalkQA failed" not in log
    if phase == 0:
        marker = (
            r"HomeWalkQA complete resume=0 home=0 balance=1120 bonus=0 travel=([\d.]+)"
        )
        match = re.search(marker, log)
        assert match, "missing phase-0 complete marker"
        travel_cm = float(match.group(1))
        # The kitchen north leg (stage 7 detour to the back door and back)
        # adds ~1300 cm over the pre-leg route (5606); 6200 separates them.
        assert travel_cm > 6200, travel_cm
        stages = [int(v) for v in re.findall(r"HomeWalkQA stage=(\d+) ", log)]
        assert stages == list(range(16)), stages
        waypoints = [
            int(v) for v in re.findall(r"HomeWalkQA dining waypoint (\d+) at", log)
        ]
        assert waypoints == list(range(25)), waypoints
        assert "HomeWalkQA firewood picked up" in log
        required = [
            "homewalk_00_start.png",
            "homewalk_01_scrubbing.png",
            "homewalk_03_box1_held.png",
            "homewalk_06_paint_mid.png",
            "homewalk_07_scrubbing.png",
            "homewalk_07_backdoor.png",
            "homewalk_09_carrying.png",
            "homewalk_09_installed.png",
            "homewalk_11_porch_scrubbing.png",
            "homewalk_14_desk.png",
            "homewalk_15_mail.png",
        ]
    else:
        assert "HomeWalkQA resume complete home=0 balance=1120 bonus=0" in log
        required = ["homewalk_16_resume.png"]
    shots = sorted(
        p.name for p in (out / "Saved/Screenshots/WindowsEditor").glob("homewalk_*.png")
    )
    assert all(p in shots for p in required), (required, shots)
    shots_dir = out / "Saved/Screenshots/WindowsEditor"
    for name in required:
        shot_path = shots_dir / name
        assert shot_path.stat().st_size > 10000, name
        assert shot_path.read_bytes()[:8] == b"\x89PNG\r\n\x1a\n", name
    runs.append(
        {
            "phase": phase,
            "result": result,
            "exit_code": status,
            "screenshots": shots,
            "save_sha256": hashlib.sha256(
                (out / "Saved/SaveGames/DisplayTrial.sav").read_bytes()
            ).hexdigest(),
        }
    )
    print(f"Home walk phase {phase} passed", flush=True)
assert runs[0]["save_sha256"] == runs[1]["save_sha256"], (
    "resume process changed the save"
)
assert hashlib.sha256(save.read_bytes()).hexdigest() == seed_hash, "seed was modified"
(out / "report.json").write_text(
    json.dumps(
        {
            "seed": str(seed),
            "seed_sha256": seed_hash,
            "real_saves_unchanged": True,
            "travel_cm": travel_cm,
            "runs": runs,
        },
        ensure_ascii=False,
        indent=2,
    ),
    encoding="utf-8",
)
print(out / "report.json")
