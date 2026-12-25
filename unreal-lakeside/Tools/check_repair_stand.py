"""Check hammering the broken plank while standing on it, on the isolated GPU desktop."""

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

listing = subprocess.check_output(
    ["tasklist", "/FI", "IMAGENAME eq UnrealEditor.exe", "/FO", "CSV", "/NH"]
)
if b'"unrealeditor.exe"' in listing.lower():
    raise SystemExit("UnrealEditor.exe is running; skipping GPU test")
out = Path(tempfile.mkdtemp(prefix="repair-stand-", dir=PROJECT / "Saved"))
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
    "-RepairStandShot",
    "-ExecCmds=Lakeside.DisplayQA",
]
print(out, flush=True)
with (out / "console.out").open("wb") as stream:
    status = desktop.run(cmd, stream, 150)
assert status == 0, status
saved = out / "Saved"
result = json.loads(
    next((saved / "Logs").glob("*.result.json")).read_text(encoding="utf-8-sig")
)
assert result["reason"] == "ok" and result["log"]["errors"] == 0, {
    k: result[k] for k in ("reason", "exit_request", "log")
}
log = (saved / "Logs/LakesideCottageUE.log").read_text(encoding="utf-8-sig")
assert "slot=DisplayTrial" in log
assert "RepairStandQA completed standing plank strikes" in log
hits = re.findall(
    r"RepairStandQA hit=(\d+) clicks=(\d+) elapsed=([\d.]+) z=([\d.]+)", log
)
assert len(hits) == 3 and [int(h[0]) for h in hits] == [1, 2, 3], hits
assert [int(h[1]) for h in hits] == [1, 2, 3], hits
complete = re.search(
    r"RepairStandQA complete initialZ=([\d.]+) minZ=([\d.]+) maxZ=([\d.]+) maxStep=([\d.]+) zBeforeLand=([\d.]+) zAfterLand=([\d.]+) hits=(\d+) clicks=(\d+) support=(\S+) repaired=(\d+) notified=(\d+)",
    log,
)
assert complete, "missing RepairStandQA complete line"
fields = (
    "initialZ",
    "minZ",
    "maxZ",
    "maxStep",
    "zBeforeLand",
    "zAfterLand",
    "hits",
    "clicks",
    "support",
    "repaired",
    "notified",
)
metrics = dict(zip(fields, complete.groups()))
assert metrics["repaired"] == "1" and metrics["notified"] == "1"
assert float(metrics["maxStep"]) < 6.0, metrics
total_drop = float(metrics["initialZ"]) - float(metrics["zAfterLand"])
land_drop = float(metrics["zBeforeLand"]) - float(metrics["zAfterLand"])
assert 0.5 < total_drop < 10.0, metrics
assert land_drop > 0.5, metrics
shots = sorted((saved / "Screenshots/WindowsEditor").glob("*.png"))
assert len(shots) == 4, shots
report = {
    "exit_code": status,
    "hits": hits,
    "complete": metrics,
    "screenshots": [str(p) for p in shots],
}
(out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
print(json.dumps(report, indent=2))
