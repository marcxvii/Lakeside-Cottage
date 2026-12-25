"""Check the Lakeside OS saves page and multi-slot switching through the
isolated capture desktop (never the real save).

One isolated UserDir run with -SaveSlotQA on the DisplayTrial slot: seed a
known DisplayTrial balance, shoot the saves page, create SlotTestA (whole
level reload into a clean opening), switch back to DisplayTrial (reload
again, seeded values restored), then delete SlotTestA and prove its file is
gone. The real saves under Saved/SaveGames are hashed before and after and
must be byte-identical.
"""

import hashlib
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "unreal-lakeside"
sys.path.insert(0, str(ROOT / "tools/capture"))
import desktop

listing = subprocess.check_output(
    ["tasklist", "/FI", "IMAGENAME eq UnrealEditor.exe", "/FO", "CSV", "/NH"]
)
if b'"unrealeditor.exe"' in listing.lower():
    raise SystemExit("UnrealEditor.exe is running; skipping GPU test")


def save_hashes():
    base = PROJECT / "Saved/SaveGames"
    return {
        str(p): hashlib.sha256(p.read_bytes()).hexdigest()
        for p in sorted(base.glob("*"))
        if p.is_file()
    }


original_hashes = save_hashes()
out = Path(tempfile.mkdtemp(prefix="save-slots-", dir=PROJECT / "Saved"))
print(out, flush=True)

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
    "-ExitTimeout=120",
    "-NoProgressTimeout=60",
    f"-UserDir={out}",
    "-LakesideSave=DisplayTrial",
    "-SaveSlotQA",
    "-ExecCmds=Lakeside.DisplayQA",
]

runs = []
try:
    with (out / "console-save-slots.out").open("wb") as stream:
        status = desktop.run(cmd, stream, 300)
    assert status == 0, ("save-slots", status)
    saved = out / "Saved"
    result_files = sorted((saved / "Logs").glob("*.result.json"))
    assert result_files, "result.json missing from save-slots run"
    result = json.loads(result_files[-1].read_text(encoding="utf-8-sig"))
    assert result["reason"] == "ok" and result["log"]["errors"] == 0, {
        k: result[k] for k in ("reason", "exit_request", "log")
    }
    log_path = saved / "Logs/LakesideCottageUE.log"
    log_text = log_path.read_text(encoding="utf-8-sig")
    assert "slot=DisplayTrial" in log_text, "startup slot missing from log"
    assert "created slot SlotTestA" in log_text, "new slot creation missing from log"
    assert "slot=SlotTestA" in log_text, "reloaded new slot missing from log"
    assert "SaveSlotQA completed" in log_text, "SaveSlotQA did not complete"
    assert "SaveSlotQA failed" not in log_text, "SaveSlotQA failed"
    digest = subprocess.run(
        [
            sys.executable,
            "D:/ue5.9/UE_5.9/Engine/Extras/AgentTools/ue_log_digest.py",
            str(log_path),
        ],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    assert digest.returncode == 0, digest.stderr
    assert digest.stdout.strip(), "ue_log_digest produced no output for save-slots"
    print(digest.stdout)
    runs.append(
        {
            "pass": "save-slots",
            "exit_code": status,
            "result_reason": result["reason"],
            "log_errors": result["log"]["errors"],
            "log_digest_tail": digest.stdout.strip().splitlines()[-5:],
        }
    )
    print("save-slots passed", flush=True)
    assert save_hashes() == original_hashes, "real saves changed during save-slot check"

    # The QA harness moves its named shots into <UserDir>/Saved/SaveSlotShots
    # (MoveSaveSlotShots); fall back to the raw screenshot folder just in case.
    shots = sorted((saved / "SaveSlotShots").glob("*.png"))
    if not shots:
        shots = sorted((saved / "Screenshots/WindowsEditor").glob("ss_*.png"))
    assert shots, "no screenshots in isolated run"
    shots_dir = PROJECT / "Saved" / "SaveSlotShots"
    shots_dir.mkdir(parents=True, exist_ok=True)
    copied = []
    for src in shots:
        assert src.stat().st_size > 10000, src
        assert src.read_bytes()[:8] == b"\x89PNG\r\n\x1a\n", src
        dst = shots_dir / src.name
        shutil.copyfile(src, dst)
        copied.append(str(dst))
    for expected in (
        "ss_01_slots_page.png",
        "ss_02_new_slot.png",
        "ss_03_back_to_trial.png",
    ):
        assert (shots_dir / expected).is_file(), f"missing screenshot {expected}"
    report = {
        "exit_code": 0,
        "real_saves_unchanged": True,
        "real_save_hashes": original_hashes,
        "runs": runs,
        "screenshots": copied,
    }
    (shots_dir / "save_slots_report.json").write_text(
        json.dumps(report, indent=2), encoding="utf-8"
    )
    print(json.dumps(report, indent=2))
finally:
    shutil.rmtree(out, ignore_errors=True)
    print(
        f"cleaned temp UserDir {out}; screenshots kept in {PROJECT / 'Saved' / 'SaveSlotShots'}"
    )
