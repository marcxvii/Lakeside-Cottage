"""Check Wave 2 house, shed rear window, east ridge vegetation and north
trail through the isolated capture desktop (never the real save)."""

import json
import shutil
from pathlib import Path
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "unreal-lakeside"
sys.path.insert(0, str(ROOT / "tools/capture"))
import desktop

listing = subprocess.check_output(
    ["tasklist", "/FI", "IMAGENAME eq UnrealEditor.exe", "/FO", "CSV", "/NH"]
)
if b'"unrealeditor.exe"' in listing.lower():
    raise SystemExit("UnrealEditor.exe is running; skipping GPU test")
out = Path(tempfile.mkdtemp(prefix="wave2-", dir=PROJECT / "Saved"))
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
    "-Wave2Shot",
    "-ExecCmds=Lakeside.DisplayQA",
]
print(out, flush=True)
with (out / "console.out").open("wb") as stream:
    status = desktop.run(cmd, stream, 300)
assert status == 0, status
saved = out / "Saved"
result_files = sorted((saved / "Logs").glob("*.result.json"))
assert result_files, "result.json missing from isolated run"
result = json.loads(result_files[-1].read_text(encoding="utf-8-sig"))
assert result["reason"] == "ok" and result["log"]["errors"] == 0, {
    k: result[k] for k in ("reason", "exit_request", "log")
}
log_path = saved / "Logs/LakesideCottageUE.log"
log = log_path.read_text(encoding="utf-8-sig")
assert "slot=DisplayTrial" in log
assert "Wave2QA completed house shedrear veg north" in log, "wave2 QA did not complete"
stages = re.findall(r"Wave2QA stage=(\d+) ok", log)
assert stages == [str(i) for i in range(6)], stages
counts = re.search(
    r"Wave2QA counts house=(\d+) mint=(\d+) northStones=(\d+) veg=(\d+)", log
)
assert counts, "wave2 counts line missing"
house_n, mint_n, stones_n, veg_n = (int(v) for v in counts.groups())
assert mint_n == 0 and house_n >= 50 and stones_n >= 40 and veg_n >= 400, (
    counts.groups()
)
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
print(digest.stdout)
assert digest.stdout.strip(), "ue_log_digest produced no output"
shots = sorted((saved / "Screenshots/WindowsEditor").glob("*.png"))
assert len(shots) == 5, shots
shots_dir = PROJECT / "Saved" / "Wave2Shots"
shots_dir.mkdir(parents=True, exist_ok=True)
copied = []
for src in shots:
    dst = shots_dir / src.name
    shutil.copyfile(src, dst)
    copied.append(str(dst))
report = {
    "exit_code": status,
    "stages": stages,
    "house_actors": house_n,
    "mint_left": mint_n,
    "north_stones": stones_n,
    "veg_instances": veg_n,
    "log_digest": (digest.stdout.strip().splitlines() or ["<empty digest>"])[-5:],
    "screenshots": copied,
}
(shots_dir / "wave2_report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
print(json.dumps(report, indent=2))
shutil.rmtree(out, ignore_errors=True)
print(f"cleaned temp UserDir {out}; screenshots kept in {shots_dir}")
