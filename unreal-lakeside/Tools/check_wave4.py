"""Check Wave 4 WestStudio commission, west-shore spur trail, overlook and
directed veg through the isolated capture desktop (never the real save).

Two passes on one isolated UserDir: Pass 1 runs -Wave4Shot, Pass 2 reopens
the same UserDir with -Wave4VerifyReload to prove the state survives a
restart. The real save files under Saved/SaveGames are hashed before and
after and must be byte-identical.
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
out = Path(tempfile.mkdtemp(prefix="wave4-", dir=PROJECT / "Saved"))
print(out, flush=True)

base_cmd = [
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
    "-ExecCmds=Lakeside.DisplayQA",
]

runs = []
try:
    for pass_name, flag in (("pass1", "-Wave4Shot"), ("pass2", "-Wave4VerifyReload")):
        logs_dir = out / "Saved/Logs"
        for old in logs_dir.glob("*.result.json"):
            old.unlink()
        cmd = base_cmd + [flag]
        with (out / f"console-{pass_name}.out").open("wb") as stream:
            status = desktop.run(cmd, stream, 300)
        assert status == 0, (pass_name, status)
        saved = out / "Saved"
        result_files = sorted((saved / "Logs").glob("*.result.json"))
        assert result_files, f"result.json missing from {pass_name}"
        result = json.loads(result_files[-1].read_text(encoding="utf-8-sig"))
        assert result["reason"] == "ok" and result["log"]["errors"] == 0, {
            k: result[k] for k in ("reason", "exit_request", "log")
        }
        log_path = saved / "Logs/LakesideCottageUE.log"
        log_text = log_path.read_text(encoding="utf-8-sig")
        assert "slot=DisplayTrial" in log_text, pass_name
        assert "Wave4QA failed" not in log_text, pass_name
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
        assert digest.stdout.strip(), (
            f"ue_log_digest produced no output for {pass_name}"
        )
        print(digest.stdout)
        runs.append(
            {
                "pass": pass_name,
                "exit_code": status,
                "result_reason": result["reason"],
                "log_errors": result["log"]["errors"],
                "log_digest_tail": digest.stdout.strip().splitlines()[-5:],
            }
        )
        print(f"{pass_name} passed", flush=True)
    assert save_hashes() == original_hashes, "real saves changed during Wave 4 check"

    # The QA harness moves its named shots into <UserDir>/Saved/Wave4Shots
    # (MoveWave4Shots); fall back to the raw screenshot folder just in case.
    shots = sorted((out / "Saved/Wave4Shots").glob("*.png"))
    if not shots:
        shots = sorted((out / "Saved/Screenshots/WindowsEditor").glob("*.png"))
    assert shots, "no screenshots in isolated run"
    shots_dir = PROJECT / "Saved" / "Wave4Shots"
    shots_dir.mkdir(parents=True, exist_ok=True)
    copied = []
    for src in shots:
        assert src.stat().st_size > 10000, src
        assert src.read_bytes()[:8] == b"\x89PNG\r\n\x1a\n", src
        dst = shots_dir / src.name
        shutil.copyfile(src, dst)
        copied.append(str(dst))
    report = {
        "exit_code": 0,
        "real_saves_unchanged": True,
        "real_save_hashes": original_hashes,
        "runs": runs,
        "screenshots": copied,
    }
    (shots_dir / "wave4_report.json").write_text(
        json.dumps(report, indent=2), encoding="utf-8"
    )
    print(json.dumps(report, indent=2))
finally:
    shutil.rmtree(out, ignore_errors=True)
    print(
        f"cleaned temp UserDir {out}; screenshots kept in {PROJECT / 'Saved' / 'Wave4Shots'}"
    )
