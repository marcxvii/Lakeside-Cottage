"""Windows UE display regression. Run from the repository root after building the editor target."""
import argparse
import csv
import json
import math
from pathlib import Path
import re
from statistics import mean
import struct
import subprocess
import sys
import tempfile

PROJECT = Path(__file__).resolve().parents[1]
ENGINE = Path("D:/ue5.9/UE_5.9/Engine/Binaries/Win64/UnrealEditor.exe")
COUNTERS = {
    "gpu_ms": "GPUTime",
    "shadow_ms": "GPU/ShadowDepths",
    "lighting_ms": "GPU/RenderDeferredLighting",
    "tsr_ms": "GPU/TemporalSuperResolution",
    "prepass_ms": "GPU/Prepass",
    "basepass_ms": "GPU/Basepass",
    "nanite_visibility_ms": "GPU/NaniteVisBuffer",
    "nanite_basepass_ms": "GPU/NaniteBasePass",
    "draw_calls": "RHI/DrawCalls",
    "primitives": "RHI/PrimitivesDrawn",
}


def editor_running():
    listing = subprocess.check_output(
        ["tasklist", "/FI", "IMAGENAME eq UnrealEditor.exe", "/FO", "CSV", "/NH"])
    return b'"unrealeditor.exe"' in listing.lower()


def summarize(profile):
    csv.field_size_limit(16 * 1024 * 1024)
    samples, marks = [], {}
    with profile.open(encoding="utf-8-sig", newline="") as src:
        for row in csv.DictReader(src):
            for marker in re.findall(r"Trail(?:Start|\d+)", row.get("EVENTS") or ""):
                if marker in marks:
                    raise ValueError(f"Repeated marker {marker}")
                marks[marker] = len(samples)
            try:
                frame = float(row["FrameTime"])
            except (TypeError, ValueError):
                continue  # repeated column names and metadata at the end
            if "TrailStart" in marks and "Trail12" not in marks and frame > 0:
                samples.append((frame, float(row["GPUMem/LocalUsedMB"]), float(row["PhysicalUsedMB"]),
                                *(float(row.get(key) or 0.0) for key in COUNTERS.values())))
    if list(marks) != ["TrailStart", *(f"Trail{i}" for i in range(13))]:
        raise ValueError(f"Incomplete or out-of-order trail markers: {list(marks)}")
    result = {}
    for label, start, end in (("walk", "Start", "12"), ("forest", "Start", "2"),
                              ("bridge", "2", "3"), ("descent", "3", "7"),
                              ("lodge", "7", "12")):
        section = samples[marks["Trail" + start]:marks["Trail" + end]]
        times, memory, physical, *counters = zip(*section)
        slow = sorted(times, reverse=True)[:math.ceil(len(times) / 100)]
        result[label] = dict(frames=len(times), fps=round(1000 / mean(times), 1),
                             low1=round(1000 / mean(slow), 1), peak_local_mb=round(max(memory)),
                             peak_physical_mb=round(max(physical)),
                             **{key: round(mean(values), 2) for key, values in zip(COUNTERS, counters)})
    return result


def verify(saved, case, expected_bias=None):
    result = json.loads(next((saved / "Logs").glob("*.result.json")).read_text(encoding="utf-8-sig"))
    if result["reason"] != "ok" or result["log"]["errors"]:
        raise RuntimeError((result["reason"], result["log"]["first_errors"]))
    log = (saved / "Logs/LakesideCottageUE.log").read_text(encoding="utf-8-sig")
    if "slot=DisplayTrial" not in log:
        raise RuntimeError("Missing isolated save")
    requested = re.search(r"r\.Shadow\.NaniteLODBias ([\d.]+),", result["command_line"])
    if expected_bias and (not requested or requested[1] != expected_bias):
        raise RuntimeError("Missing Nanite shadow LOD override")
    if requested:
        applied = re.findall(r'r\.Shadow\.NaniteLODBias\s*=\s*"([\d.]+)"', log)
        if not applied or float(applied[-1]) != float(requested[1]):
            raise RuntimeError("Unconfirmed Nanite shadow LOD override")
    if case == "modes":
        states = re.findall(r"DisplayStep (\d+) size=X=(\d+) Y=(\d+) mode=(\d+)", log)
        if states != [("0", "1600", "900", "2"), ("1", "2560", "1440", "2"),
                      ("2", "3840", "2160", "1"), ("3", "1600", "900", "2")]:
            raise RuntimeError(f"Unexpected window modes {states}")
        shots = sorted((saved / "Screenshots/WindowsEditor").glob("*.png"))
        sizes = []
        for shot in shots:
            with shot.open("rb") as f:
                sizes.append(struct.unpack(">II", f.read(24)[16:24]))
        if sizes != [(1600, 900), (2560, 1440), (3840, 2160), (1600, 900)]:
            raise RuntimeError(f"Unexpected screenshot sizes {sizes}")
        if requested:
            return {"sizes": sizes, "shadow_bias_override": float(requested[1])}
        return sizes
    if re.findall(r"Trail reached (\d+) at", log) != list(map(str, range(13))):
        raise RuntimeError("Incomplete walk")
    if "Door Door_Front -> Open" not in log:
        raise RuntimeError("Missing front door interaction")
    ini = (saved / "Config/WindowsEditor/GameUserSettings.ini").read_text(encoding="utf-8-sig")
    height = int(case)
    if not all(f"ResolutionSize{axis}={size}" in ini.splitlines()
               for axis, size in (("X", height * 16 // 9), ("Y", height))):
        raise RuntimeError("Unexpected walk resolution")
    report = summarize(next((saved / "Profiling/CSV").glob("*.csv")))
    if requested:
        report["shadow_bias_override"] = float(requested[1])
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("case", choices=["modes", "900", "1080", "1440", "2160"])
    action = parser.add_mutually_exclusive_group()
    action.add_argument("--read", type=Path, help="Recheck a previous run directory without launching UE")
    action.add_argument("--shadow-bias", choices=["1", "1.5", "2"],
                        help="Override Nanite shadow LOD only in the isolated test process")
    args = parser.parse_args()
    if args.read:
        print(json.dumps(verify(args.read / "Saved", args.case), indent=2))
        return
    if editor_running():
        parser.error("UnrealEditor.exe is running. Skipping GPU test to avoid contention.")
    modes = args.case == "modes"
    height = 900 if modes else int(args.case)
    sys.path.insert(0, str(PROJECT.parent / "tools/capture"))
    import desktop
    root = PROJECT / "Saved/DisplayQA"
    root.mkdir(parents=True, exist_ok=True)
    out = Path(tempfile.mkdtemp(prefix=args.case + "-", dir=root))
    print(out, flush=True)
    cmd = [str(ENGINE), str(PROJECT / "LakesideCottageUE.uproject"), "-game", "-windowed",
           f"-ResX={height * 16 // 9}", f"-ResY={height}", "-nosplash", "-AgentMode",
           "-ExitTimeout=120", "-NoProgressTimeout=60", "-unattended", f"-UserDir={out}",
           "-LakesideSave=DisplayTrial", "-csvGpuStats", "-csvCaptureFrames=12000",
           "-ExitAfterCsvProfiling"]
    override = f"r.Shadow.NaniteLODBias {args.shadow_bias}," if args.shadow_bias else ""
    cmd.append(f"-ExecCmds={override}Lakeside.DisplayQA")
    if modes:
        cmd.append("-DisplayModes")
    with (out / "console.out").open("wb") as stream:
        status = desktop.run(cmd, stream, 165)
    if status:
        raise SystemExit(status)
    report = json.dumps(verify(out / "Saved", args.case, args.shadow_bias), indent=2)
    (out / "report.json").write_text(report, encoding="utf-8")
    print(report)


if __name__ == "__main__":
    main()
