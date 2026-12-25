"""Check back door, light switches and terrace seat through real input on the shared capture isolation desktop."""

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
out = Path(tempfile.mkdtemp(prefix="home-extras-", dir=PROJECT / "Saved"))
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
    "-HomeExtrasShot",
    "-ExecCmds=Lakeside.DisplayQA",
]
print(out, flush=True)
with (out / "console.out").open("wb") as stream:
    status = desktop.run(cmd, stream, 240)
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
assert "HomeExtrasQA completed doorback switches seat" in log, (
    "home extras QA did not complete"
)
stages = re.findall(r"HomeExtrasQA stage=(\d+) ok", log)
assert stages == [str(i) for i in range(12)], stages
fades = {}
for stage_s, factor_s, start_s, mid_s, end_s in re.findall(
    r"HomeExtrasQA lightfade stage=([14]) midFactor=([0-9.]+) startPitch=(-?[0-9.]+) midPitch=(-?[0-9.]+) endPitch=(-?[0-9.]+)",
    log,
):
    fades[int(stage_s)] = (
        float(factor_s),
        float(start_s),
        float(mid_s),
        float(end_s),
    )
assert sorted(fades) == [1, 4], fades
for stage, (factor, start_pitch, mid_pitch, end_pitch) in fades.items():
    assert 0.05 < factor < 0.95, (stage, factor)
    assert abs(start_pitch - end_pitch) >= 20.0, (stage, start_pitch, end_pitch)
    assert (
        min(start_pitch, end_pitch) - 0.01
        <= mid_pitch
        <= max(start_pitch, end_pitch) + 0.01
    ), (
        stage,
        mid_pitch,
        start_pitch,
        end_pitch,
    )
stage2 = re.search(
    r"HomeExtrasQA lightfade stage=2 reverseFactor=([0-9.]+) recoveryFactor=([0-9.]+) startPitch=(-?[0-9.]+) midPitch=(-?[0-9.]+) endPitch=(-?[0-9.]+)",
    log,
)
assert stage2, "stage2 fade evidence missing"
rev_factor, rec_factor, s2_start, s2_mid, s2_end = (float(v) for v in stage2.groups())
assert 0.05 < rev_factor < 0.95 and 0.2 < rev_factor < 0.8, rev_factor
assert 0.05 < rec_factor < 0.95, rec_factor
assert abs(s2_start - s2_end) >= 20.0, (s2_start, s2_end)
assert min(s2_start, s2_end) - 0.01 <= s2_mid <= max(s2_start, s2_end) + 0.01, (
    s2_mid,
    s2_start,
    s2_end,
)
reverse = re.search(
    r"HomeExtrasQA lightreverse stage=2 reverseFactor=([0-9.]+) reversePitch=(-?[0-9.]+) startPitch=(-?[0-9.]+) targetPitch=(-?[0-9.]+)",
    log,
)
assert reverse, "reverse evidence missing"
assert abs(float(reverse.group(1)) - rev_factor) < 0.001, (reverse.group(1), rev_factor)
assert abs(float(reverse.group(3)) - float(reverse.group(4))) >= 20.0, reverse.groups()
assert (
    min(float(reverse.group(3)), float(reverse.group(4))) - 0.01
    <= float(reverse.group(2))
    <= max(float(reverse.group(3)), float(reverse.group(4))) + 0.01
), reverse.groups()
shots = sorted((saved / "Screenshots/WindowsEditor").glob("*.png"))
assert len(shots) == 6, shots
report = {
    "exit_code": status,
    "stages": stages,
    "light_fades": fades,
    "stage2_reverse_factor": rev_factor,
    "stage2_recovery_factor": rec_factor,
    "stage2_start_pitch": s2_start,
    "stage2_mid_pitch": s2_mid,
    "stage2_end_pitch": s2_end,
    "screenshots": [str(p) for p in shots],
}
(out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
print(json.dumps(report, indent=2))
