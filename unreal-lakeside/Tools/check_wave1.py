"""Check Wave 1 pier commission, expanded catalog, overlook and mint house
through real input on an isolated capture desktop (never the real save)."""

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
out = Path(tempfile.mkdtemp(prefix="wave1-", dir=PROJECT / "Saved"))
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
    "-Wave1Shot",
    "-ExecCmds=Lakeside.DisplayQA",
]
print(out, flush=True)
with (out / "console.out").open("wb") as stream:
    status = desktop.run(cmd, stream, 300)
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
assert "Wave1QA completed pier650 catalog10 overlook pavilion" in log, (
    "wave1 QA did not complete"
)
stages = re.findall(r"Wave1QA stage=(\d+) ok", log)
assert stages == [str(i) for i in range(13)], stages
catalog = re.search(r"Wave1QA catalog count=(\d+) sofaPrice=(\d+)", log)
assert catalog and catalog.groups() == ("10", "1380"), (
    catalog.groups() if catalog else None
)
shots = sorted((saved / "Screenshots/WindowsEditor").glob("*.png"))
assert len(shots) == 9, shots
report = {
    "exit_code": status,
    "stages": stages,
    "catalog_count": int(catalog.group(1)),
    "sofa_price": int(catalog.group(2)),
    "screenshots": [str(p) for p in shots],
}
(out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
print(json.dumps(report, indent=2))
