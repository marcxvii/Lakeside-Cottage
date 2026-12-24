"""Walk the full new-journey arrival route in one isolated GPU process.

Fresh DisplayTrial save: four real mouse clicks dismiss the opening pages, the
player turns back at the spawn, walks the painted coastal trail with real
character movement (answering the arrival call with M while moving), opens the
front and study doors with E, reaches the study desk on foot, opens the Lakeside
OS computer with F and accepts the first commission with Enter, then closes the
computer and walks again. No teleports: outdoor steering follows the Trail
waypoints, indoor legs reuse the collision A* walker from the order-flow test.
"""

import hashlib
import json
import re
import shutil
import subprocess
import sys
import tempfile
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "unreal-lakeside"
sys.path.insert(0, str(ROOT / "tools/capture"))
import desktop

listing = subprocess.check_output(
    ["tasklist", "/FI", "IMAGENAME eq UnrealEditor.exe", "/FO", "CSV", "/NH"]
)
if b'"unrealeditor.exe"' in listing.lower():
    raise SystemExit(
        "UnrealEditor.exe is running; close the test/editor before starting another GPU run"
    )


def real_save_hashes():
    return {
        str(p): hashlib.sha256(p.read_bytes()).hexdigest()
        for p in (PROJECT / "Saved/SaveGames").rglob("*")
        if p.is_file()
    }


original_saves = real_save_hashes()
out = Path(tempfile.mkdtemp(prefix="arrival-walk-", dir=PROJECT / "Saved"))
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
    "-ExitTimeout=720",
    "-NoProgressTimeout=120",
    f"-UserDir={out}",
    "-LakesideSave=DisplayTrial",
    "-ArrivalWalkQA",
    "-ExecCmds=Lakeside.DisplayQA",
]
print(out, flush=True)
with (out / "console.out").open("wb") as stream:
    status = desktop.run(cmd, stream, 780)

saved = out / "Saved"
result_files = list((saved / "Logs").glob("*.result.json"))
assert len(result_files) == 1, [str(p) for p in result_files]
assert (saved / "SaveGames/DisplayTrial.sav").is_file(), (
    "isolated test save was not written"
)
result = json.loads(result_files[0].read_text(encoding="utf-8-sig"))
log = (saved / "Logs/LakesideCottageUE.log").read_text(encoding="utf-8-sig")
(out / "arrival-walk.log").write_text(log, encoding="utf-8")
assert real_save_hashes() == original_saves, "Real save files changed during the run"
assert status == 0, (status, result)
assert result["reason"] == "ok" and result["log"]["errors"] == 0, (
    result["reason"],
    result["log"],
)
assert "slot=DisplayTrial" in log
assert "ArrivalWalkQA failed" not in log
assert not re.search(r"LogLakeside: Error:", log)
assert "ArrivalWalkQA four left clicks unlocked walking" in log
assert "ArrivalWalkQA front door open" in log
assert "ArrivalWalkQA study door open" in log
assert "Arrival answered; ringtone stopped" in log
assert "Arrival missed call converted" not in log

summary = re.search(
    r"ArrivalWalkQA complete walkSeconds=([\d.]+) outdoorCm=([\d.]+) outdoorMinZ=(-?[\d.]+) "
    r"ringAfterSeconds=(-?[\d.]+) answerMoveCm=([\d.]+) balance=(\d+) state=(\d+)",
    log,
)
assert summary, "missing ArrivalWalkQA complete summary"
walk_seconds, outdoor_cm, outdoor_min_z, ring_after, answer_move_cm = (
    float(v) for v in summary.groups()[:5]
)
balance, state = int(summary.group(6)), int(summary.group(7))
assert re.findall(r"ArrivalWalkQA reached trail (\d+)", log) == list(
    map(str, range(10))
), "trail waypoints incomplete"
assert walk_seconds > 45, walk_seconds
assert outdoor_cm > 15000, outdoor_cm
# Capsule centre Z; feet stay above the -180 cm water surface (centre > -92).
assert outdoor_min_z > -92, outdoor_min_z
assert 24.5 <= ring_after <= 40, ring_after
assert answer_move_cm > 400, answer_move_cm
assert balance == 160 and state == 1, (balance, state)  # Accepted, no payout yet

expected_shots = [
    "arrivalwalk_00_page1",
    "arrivalwalk_01_spawn_sea",
    "arrivalwalk_02_quiet_walk",
    "arrivalwalk_03_ringing",
    "arrivalwalk_04_call_walk",
    "arrivalwalk_05_bridge_approach",
    "arrivalwalk_06_reveal",
    "arrivalwalk_07_front_door",
    "arrivalwalk_08_at_desk",
    "arrivalwalk_09_mail_open",
    "arrivalwalk_10_mail_accepted",
]
shots_dir = saved / "Screenshots/WindowsEditor"
shots = sorted(p.name for p in shots_dir.glob("*.png"))
for name in expected_shots:
    shot_path = shots_dir / (name + ".png")
    assert shot_path.is_file(), (name, shots)
    assert shot_path.stat().st_size > 10000, name
    assert shot_path.read_bytes()[:8] == b"\x89PNG\r\n\x1a\n", name

archive = PROJECT / "docs/verification" / f"arrival_walk_{date.today():%Y%m%d}"
report = {
    "exit_code": status,
    "walk_seconds": walk_seconds,
    "outdoor_cm": outdoor_cm,
    "outdoor_min_z": outdoor_min_z,
    "ring_after_seconds": ring_after,
    "answer_move_cm": answer_move_cm,
    "balance": balance,
    "commission_state": state,
    "real_saves_unchanged": True,
    "screenshots": shots,
    "archived_to": str(archive.relative_to(ROOT)),
}
archive.mkdir(parents=True, exist_ok=True)
for name in expected_shots:
    shutil.copy2(shots_dir / (name + ".png"), archive / (name + ".png"))
# Written last: its presence marks a complete archive set.
(archive / "report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
(out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
print(json.dumps(report, indent=2, ensure_ascii=False))
