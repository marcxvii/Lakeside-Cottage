"""Windows UE display regression. Run from the repository root after building the editor target."""
import argparse
import csv
import json
import math
from pathlib import Path
import re
from statistics import mean
import struct
import sys
import tempfile

PROJECT = Path(__file__).resolve().parents[1]
ENGINE = Path("D:/ue5.9/UE_5.9/Engine/Binaries/Win64/UnrealEditor.exe")


def summarize(profile):
    csv.field_size_limit(16 * 1024 * 1024)
    samples, marks = [], {}
    with profile.open(encoding="utf-8-sig", newline="") as src:
        for row in csv.DictReader(src):
            for marker in re.findall(r"Trail(?:Start|\d+)", row.get("EVENTS") or ""):
                marks[marker] = len(samples)
            try:
                frame = float(row["FrameTime"])
            except (TypeError, ValueError):
                continue  # repeated column names and metadata at the end
            if frame > 0:
                samples.append((frame, float(row["GPUMem/LocalUsedMB"] or 0),
                                float(row["GPU/ShadowDepths"] or 0)))
    result = {}
    for label, start, end in (("walk", "Start", "12"), ("forest", "Start", "2"),
                              ("bridge", "2", "3"), ("descent", "3", "7"),
                              ("lodge", "7", "12")):
        section = samples[marks["Trail" + start]:marks["Trail" + end]]
        times, memory, shadows = zip(*section)
        slow = sorted(times, reverse=True)[:math.ceil(len(times) / 100)]
        result[label] = dict(frames=len(times), fps=round(1000 / mean(times), 1),
                             low1=round(1000 / mean(slow), 1), peak_local_mb=round(max(memory)),
                             shadow_ms=round(mean(shadows), 2))
    return result


def verify(saved, case):
    result = json.loads(next((saved / "Logs").glob("*.result.json")).read_text(encoding="utf-8-sig"))
    if result["reason"] != "ok" or result["log"]["errors"]:
        raise RuntimeError((result["reason"], result["log"]["first_errors"]))
    log = (saved / "Logs/LakesideCottageUE.log").read_text(encoding="utf-8-sig")
    if "slot=DisplayTrial" not in log:
        raise RuntimeError("Missing isolated save")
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
    return summarize(next((saved / "Profiling/CSV").glob("*.csv")))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("case", choices=["modes", "900", "1080", "1440", "2160"])
    args = parser.parse_args()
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
           "-ExitAfterCsvProfiling", "-ExecCmds=Lakeside.DisplayQA"]
    if modes:
        cmd.append("-DisplayModes")
    with (out / "console.out").open("wb") as stream:
        status = desktop.run(cmd, stream, 165)
    if status:
        raise SystemExit(status)
    report = json.dumps(verify(out / "Saved", args.case), indent=2)
    (out / "report.json").write_text(report, encoding="utf-8")
    print(report)


if __name__ == "__main__":
    main()
