"""Exercise the first commission end-to-end across two isolated GPU processes.

Phase 0 plays a fresh arrival after dismissing the opening pages: reads the mail
and accepts on the study computer, checks the phone and tracker guidance at home,
walks out of the cottage and along the real lakeshore to the shed, cleans the shed
stain with the mop and repairs the plank with the hammer, hikes back to the study
computer to deliver for base pay, checks the furniture shop, then buys and places
one dining chair inside the home. Only the initial placement at the study desk
(after dismissing the already-tested opening pages) is a fixture; every leg in
between uses real character movement input, collision and tool rays.

Phase 1 launches a fresh process on the same isolated UserDir to verify the saved
commission payout, second-tier tools, lit beacon and purchased furniture persist.
"""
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
out = Path(tempfile.mkdtemp(prefix="order-flow-", dir=PROJECT / "Saved"))
base_cmd = [
    "D:/ue5.9/UE_5.9/Engine/Binaries/Win64/UnrealEditor.exe",
    str(PROJECT / "LakesideCottageUE.uproject"), "-game", "-windowed",
    "-ResX=1600", "-ResY=900", "-nosplash", "-AgentMode", "-unattended",
    "-ExitTimeout=900", "-NoProgressTimeout=60", f"-UserDir={out}",
    "-LakesideSave=DisplayTrial", "-OrderFlowShot", "-ExecCmds=Lakeside.DisplayQA",
]
print(out, flush=True)

expected_phase0_shots = [
    "flow_00_study_ready", "flow_01_mail_accepted", "flow_02_phone_shed_at_home",
    "flow_03_tracker_shed_at_home", "flow_05_lakeshore_walk", "flow_06_shed_arrival_hud",
    "flow_07_phone_shed_at_shed", "flow_08_scrubbing_shed", "flow_09_shed_done_next_action",
    "flow_10_back_at_cottage", "flow_11_mail_ready_deliver", "flow_12_mail_delivered",
    "flow_13_shop_after_delivery", "flow_14_furniture_preview", "flow_15_furniture_placed",
]

runs = []


def run_phase(phase, extra, timeout, done_marker, required_shots):
    logs_dir = out / "Saved" / "Logs"
    for old in logs_dir.glob("*.result.json"):
        old.unlink()
    with (out / f"console-{phase}.out").open("wb") as stream:
        status = desktop.run(base_cmd + [f"-OrderFlowPhase={phase}"] + extra, stream, timeout)
    saved = out / "Saved"
    result_files = list(logs_dir.glob("*.result.json"))
    assert result_files, f"missing result.json for phase {phase}"
    result = json.loads(result_files[0].read_text(encoding="utf-8-sig"))
    log = (saved / "Logs/LakesideCottageUE.log").read_text(encoding="utf-8-sig")
    (out / f"phase-{phase}.log").write_text(log, encoding="utf-8")
    (out / f"phase-{phase}.result.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
    assert real_save_hashes() == original_saves, f"Real save files changed during phase {phase}"
    assert status == 0, (phase, status, result)
    assert result["reason"] == "ok" and result["log"]["errors"] == 0, (result["reason"], result["log"])
    assert "slot=DisplayTrial" in log
    assert done_marker in log, [line for line in log.splitlines() if "OrderFlowQA" in line][-20:]
    assert "OrderFlowQA failed" not in log
    shots = sorted(p.name for p in (saved / "Screenshots/WindowsEditor").glob("*.png"))
    missing = [name + ".png" for name in required_shots if name + ".png" not in shots]
    assert not missing, (missing, shots)
    runs.append({
        "phase": phase,
        "exit_code": status,
        "result": result,
        "save_sha256": hashlib.sha256((saved / "SaveGames/DisplayTrial.sav").read_bytes()).hexdigest(),
        "screenshots": shots,
    })
    print(f"Phase {phase} passed ({len(shots)} total screenshots so far)", flush=True)
    return log, saved


log0, saved0 = run_phase(
    0, [], 780,
    "OrderFlowQA phase0 complete balance=",
    expected_phase0_shots,
)
m = re.search(r"OrderFlowQA phase0 complete balance=(\d+) placedPrice=(\d+) placedId=(\S+) .* walkTotalCm=([\d.]+)", log0)
assert m, "missing phase0 summary line"
balance, placed_price, placed_id, total_walk_cm = int(m.group(1)), int(m.group(2)), m.group(3), float(m.group(4))
assert balance == 1360 - placed_price, (balance, placed_price)
assert total_walk_cm > 10000, total_walk_cm
assert "Arrival intro finished; quiet walk begins" in log0

log1, saved1 = run_phase(
    1, [f"-OrderExpectedBalance={balance}"], 180,
    "OrderFlowQA phase1 complete",
    expected_phase0_shots + ["flow_16_resume_loaded"],
)
assert "OrderFlowQA phase1 resume verified" in log1
assert "Arrival intro finished; quiet walk begins" not in log1
assert "Arrival ringing started" not in log1
assert real_save_hashes() == original_saves, "Real save files changed during the isolated run"

report = {
    "runs": runs,
    "placed_id": placed_id,
    "balance_after_delivery_and_purchase": balance,
    "real_saves_unchanged": True,
}
(out / "report.json").write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")
print(f"Passed end-to-end order flow and cross-process reload: balance={balance} placed={placed_id}")
print(out / "report.json")
