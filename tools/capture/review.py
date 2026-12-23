"""Lakeside visual regression runner. Python 3.10+, standard library only."""

import argparse
import html
import json
import math
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import uuid
from urllib.parse import quote

HERE = Path(__file__).resolve().parent
LIB = HERE / "scenarios"
QUALITIES = ["low", "balanced", "high"]
WORLDS = sorted((LIB / "biomes").glob("*.json"))
SUITES = {
    "quick": [LIB / "biomes/lakeside.json", LIB / "motion.json"],
    "world": WORLDS,
    "all": WORLDS + sorted(LIB.glob("*.json")),
}
NAME = re.compile(r"[A-Za-z0-9_-]{1,80}")
ENUMS = {
    "quality": QUALITIES,
    "graphicsQuality": QUALITIES,
    "biome": [p.stem for p in WORLDS],
    "weather": "clear rain heavy_rain snow mist".split(),
    "houseStyle": "classic_log nordic_glass wabi_tea modern_villa nyc_penthouse sky_loft sky_attic european_manor".split(),
    "gameMode": ["story", "free_build", "decorate"],
    "action": "winter_room furnish furnish_v033 hearth_sit hearth_leave play settings inventory help catalog catalog_lighting v3_intro_prologue v3_play phone call_dialog computer computer_commissions breaker_missing breaker_power breaker_photo repair_ready repair_step repair_done paint_ready paint_step paint_done mop_equip mop_scrub_demo mop_last_five mop_clean_demo trash_grab_demo trash_aim_out trash_miss trash_throw_demo trash_pick_throw open close place preview_valid preview_invalid_wall preview_invalid_overlap gather up down surface_apply surface_tab dye_place plant_box water_box flower_wish flower_find flower_pick flower_box flower_note flower_vase flower_evening flower_mail flower_art mywishes firstday_collapse firstday_expand tutorial_pick_wish tutorial_pick tutorial_complete comfort_reduced settings_reduced comfort_reset onboarding onboarding_weather onboarding_start starter_ready starter_hint_line starter_pick starter_place starter_skip house_gate cabin_frame cabin_shell cabin_glazed cabin_extensions door_open door_close swing_demo tool_axe tool_pickaxe tool_crowbar tool_flashlight tool_none tool_arc tool_hide tool_restore cat_pet m2_room_furnish m2_manual_furnish m2_lamp_off m2_lamp_on m2_curtains_closed m2_bolt_door m2_night_furnish m2_night_knock m2_night_knock_bolt m2_night_window m2_night_window_curtain m2_night_morning m3_order m3_walk m3_carry m3_mount m3_shed_trash m3_shed_clean m3_shed_repair_paint m3_power_missing m3_power_install m3_home_beacon m3_deliver_incomplete m3_deliver_furnished m3_deliver_done pier_offer pier_accept pier_finish m4_laogu_inhabited m4_home_beacon_buff m4_morning_radio m4_cat_sniff_shed m4_cat_find_radio m4_cat_warn_door m4_cat_warn_window m4_night_scratch_roof m4_night_radio_static m4_night_radio_off m4_night_morning".split(),
}


def temp_root():
    return Path(tempfile.gettempdir()) / "Lakeside-Cottage"


def require(ok, message):
    if not ok:
        raise ValueError(message)


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def write(path, value):
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2), encoding="utf8")


def validate(data):
    def number(v):
        return type(v) in (int, float) and math.isfinite(v)

    def fields(obj, allowed):
        require(isinstance(obj, dict), "Expected JSON object")
        require(
            not set(obj).difference(allowed.split()),
            f"Unknown fields: {set(obj).difference(allowed.split())}",
        )
        for key, value in obj.items():
            if key in ENUMS:
                require(value in ENUMS[key], f"Invalid {key}: {value}")
            elif key in ("rainIntensity", "timeOfDay", "time"):
                require(number(value) and 0 <= value <= 1, f"Invalid {key}")
            elif key in ("yaw", "pitch"):
                require(number(value), f"Invalid {key}")
            elif key in (
                "ground",
                "hud",
                "tutorial",
                "starterActive",
                "invertY",
                "renovating",
                "m5Slice",
            ):
                require(type(value) is bool, f"Invalid {key}")
            elif key == "tutorialStep":
                require(
                    type(value) is int and value in range(5), "Invalid tutorialStep"
                )
            elif key == "motion":
                require(value in ("full", "reduced"), f"Invalid motion: {value}")
            elif key == "sensitivity":
                require(number(value) and 0.4 <= value <= 2.5, "Invalid sensitivity")
            elif key == "comfort":
                require(
                    isinstance(value, dict)
                    and not set(value).difference({"motion", "sensitivity", "invertY"}),
                    "Invalid comfort",
                )
                fields(value, "motion sensitivity invertY")
            elif key == "cabinStage":
                require(type(value) is int and value in range(3), "Invalid cabinStage")
            elif key == "pos":
                require(
                    isinstance(value, list)
                    and len(value) == 3
                    and all(map(number, value)),
                    "Invalid pos",
                )

    fields(
        data,
        "shots biome houseStyle cabinStage weather timeOfDay gameMode graphicsQuality hud tutorial tutorialStep starterActive comfort renovating m5Slice showcase",
    )
    shots = data.get("shots")
    require(isinstance(shots, list) and shots, "Expected nonempty shots array")
    names = []
    for shot in shots:
        fields(
            shot,
            "name pos ground yaw pitch time weather rainIntensity hud quality biome houseStyle action",
        )
        name = shot.get("name")
        require(
            isinstance(name, str)
            and NAME.fullmatch(name)
            and not re.fullmatch(r"(?i)con|prn|aux|nul|com\d|lpt\d", name),
            f"Unsafe shot name: {name}",
        )
        require(not shot.get("ground") or "pos" in shot, "ground requires pos")
        names.append(name)
    require(len({n.lower() for n in names}) == len(names), "Duplicate shot names")
    return names


def git(project, *args):
    return subprocess.check_output(
        ["git", "-C", str(project), *args], encoding="utf8"
    ).strip()


def check_log(text, verbose=False):
    errors = []
    skipped = 0
    block = False
    for line in text.splitlines():
        if line and not line[0].isspace():
            block = bool(
                re.match(
                    r"^WARNING: res://addons/cosmo_tree_gen/.*invalid UID.*using text path instead",
                    line,
                )
            )
        known = block or bool(
            re.match(
                r"^(WARNING: \d+ ObjectDB instances were leaked|ERROR: \d+ resources still in use at exit)",
                line,
            )
        )
        if re.search(
            r"SCRIPT ERROR|Parse Error|Shader compilation failed|ERROR:", line
        ) and not re.match(r"^ERROR: \d+ resources still in use at exit", line):
            errors.append(line)
        if known:
            skipped += 1
        if verbose or (
            not known
            and line.startswith(("WARNING:", "CHECK ", "Godot Engine", "Vulkan"))
        ):
            print(line)
    if skipped and not verbose:
        print(f"Known warnings / context lines: {skipped} (see capture.log)")
    require(not errors, "\n".join(errors[:5]))
    return skipped


def executable(name):
    found = shutil.which(name)
    require(found, f"Godot not found: {name}")
    path = Path(found).resolve()
    if path.suffix.lower() in (".cmd", ".bat"):
        # Resolve a simple Windows launcher without evaluating its contents in cmd.
        text = path.read_text(encoding="utf-8-sig")
        match = re.search(r'(?im)^\s*"%~dp0([^"]+\.exe)"\s+%\*', text)
        require(match, "Use -Godot with the full path to Godot console.exe")
        path = path.parent / match[1]
    require(path.is_file(), f"Missing executable: {path}")
    return str(path)


def run_case(args, project, directory, data, quality, revision):
    names = validate(data)
    require(not directory.exists(), f"Already exists: {directory}")
    # Godot creates the output directory. Keep its startup files separate from
    # user logs such as '<output>.log', even when two Agents run in parallel.
    prefix = directory.name + "-" + uuid.uuid4().hex
    config = directory.with_name(prefix + ".scenario.json")
    log = directory.with_name(prefix + ".log")
    with config.open("x", encoding="utf8") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
    hold = args.video * 30
    frames = args.frames or 120 + (20 + args.samples + hold) * len(names)
    if not args.frames and any(
        shot.get("action") in ("hearth_sit", "m3_walk") for shot in data["shots"]
    ):
        # Timed walks to the stove or across the pier can span many frames at native FPS.
        frames += 1200
    if not args.frames and any(
        shot.get("action")
        in ("m3_shed_trash", "m3_shed_clean", "m3_shed_repair_paint", "pier_finish")
        for shot in data["shots"]
    ):
        # Real-input shed renovation (scrubbing, hammering and rolling every strip) spans many frames.
        frames += 4000
    cmd = [
        executable(args.godot),
        "--path",
        str(project),
        "--resolution",
        args.resolution,
        "--audio-driver",
        "Dummy",
        "--rendering-method",
        "forward_plus",
        "--script",
        str(HERE / "capture.gd"),
        "--quit-after",
        str(frames),
    ]
    if args.fixed or args.video:
        cmd += ["--fixed-fps", "30"]
    movie = directory.with_name(prefix + ".avi")
    if args.video:
        cmd += ["--write-movie", str(movie)]
    if args.samples:
        cmd += ["--disable-vsync"]
    cmd += [
        "--",
        str(directory),
        "--scenario",
        str(config),
        "--samples",
        str(args.samples),
        "--hold",
        str(hold),
    ]
    if args.fixed:
        cmd.append("--fixed")
    if args.hud:
        cmd.append("--hud")
    if quality:
        cmd += ["--quality", quality]
    print("Running", directory, flush=True)
    with log.open("xb") as stream:
        timeout = max(180, frames * 0.5)
        if sys.platform == "win32":
            import desktop

            returncode = desktop.run(cmd, stream, timeout)
        else:
            returncode = subprocess.run(
                cmd, stdout=stream, stderr=subprocess.STDOUT, timeout=timeout
            ).returncode
    if (
        directory.is_dir()
        and config.is_file()
        and not (directory / "scenario.json").exists()
        and not (directory / "capture.log").exists()
    ):
        config = config.rename(directory / "scenario.json")
        log = log.rename(directory / "capture.log")
    text = log.read_text(encoding="utf8", errors="replace")
    warnings = check_log(text, args.verbose)
    require(returncode == 0, f"Godot failed: {log}")
    require(
        "Godot Engine v4.8" in text and "Forward+" in text,
        "Expected Godot 4.8 Forward+",
    )
    records = read(directory / "shots.json")
    require(
        [r["name"] for r in records] == names
        and len(re.findall("^CAPTURE ", text, re.M)) == len(names),
        "Incomplete capture log",
    )
    require(
        set(names) == {p.stem for p in directory.glob("*.png")}, "Unexpected PNG set"
    )
    expected = {
        "biome": data.get("biome", "rainy_rooftop"),
        "house": data.get("houseStyle", "nyc_penthouse"),
        "quality": quality or data.get("graphicsQuality", "balanced"),
        "hud": args.hud or data.get("hud", False),
        "weather": data.get("weather", "clear"),
    }
    for r, shot in zip(records, data["shots"]):
        for field in expected:
            if (field == "quality" and quality) or (field == "hud" and args.hud):
                continue
            expected[field] = shot.get(
                "houseStyle" if field == "house" else field, expected[field]
            )
        for field, value in expected.items():
            require(
                r[field] == value,
                f"{r['name']} expected {field}={value}, observed {r[field]}",
            )
        path = directory / (r["name"] + ".png")
        with path.open("rb") as stream:
            header = stream.read(24)
            stream.seek(-12, 2)
            end = stream.read()
        require(
            header.startswith(b"\x89PNG\r\n\x1a\n")
            and end[4:8] == b"IEND"
            and list(struct.unpack(">II", header[16:24]))
            == r["size"]
            == list(map(int, args.resolution.split("x"))),
            f"Invalid PNG or unexpected resolution: {path}",
        )
        require(r["action"] == shot.get("action", ""), "Missing action result")
        if args.fixed:
            require(abs(r["time"] - r["target_time"]) < 0.00001, "Clock drifted")
        if args.samples:
            require(
                r["performance"]["frames"] == args.samples,
                "Missing performance samples",
            )
        print(r["name"], r["biome"], r["quality"], r["camera"], r["performance"])
    if args.video:
        with movie.open("rb") as stream:
            header = stream.read(12)
        require(
            header[:4] == b"RIFF"
            and header[8:] == b"AVI "
            and movie.stat().st_size > 1024,
            "Invalid movie",
        )
        movie.rename(directory / "motion.avi")
    write(
        directory / "run.json",
        {
            **revision,
            "fixed": args.fixed,
            "samples": args.samples,
            "known_log_lines": warnings,
            "exit_warnings": [
                line
                for line in text.splitlines()
                if re.match(r"^(WARNING|ERROR): .*at exit", line)
            ],
            "engine": next(l for l in text.splitlines() if "Godot Engine v" in l),
            "renderer": next(l for l in text.splitlines() if "Forward+" in l),
        },
    )
    return records


def cases(args):
    require(not (args.suite and args.scenario), "Use -Scenario or -Suite")
    require(not (args.matrix and args.quality), "Use -AllQualities or -Quality")
    require(
        not (args.samples and (args.fixed or args.video)),
        "Sample without fixed FPS or movie recording",
    )
    require(not args.min_fps or args.samples, "-MinFps requires -Samples")
    require(args.max_rmse < 0 or args.before, "-MaxRmse requires -Before")
    require(
        re.fullmatch(r"[1-9]\d{1,4}x[1-9]\d{1,4}", args.resolution),
        "Expected WIDTHxHEIGHT",
    )
    require(
        math.isfinite(args.max_rmse)
        and math.isfinite(args.min_fps)
        and args.min_fps >= 0,
        "Invalid threshold",
    )
    if args.suite:
        files = SUITES[args.suite]
    else:
        path = Path(args.scenario) if args.scenario else LIB / "default.json"
        files = [path if path.is_file() else HERE / path]
    for path in files:
        data = read(path)
        validate(data)
        for quality in QUALITIES if args.matrix else [args.quality]:
            yield path.stem + ("-" + quality if args.matrix else ""), data, quality


def run(args):
    project = Path(args.project).resolve()
    require((project / "project.godot").is_file(), "Missing project.godot")
    plan = list(cases(args))
    if args.before:
        baseline = manifest(Path(args.before).resolve())
        batch_keys = (
            {key for key, _, _ in plan} if args.suite or args.matrix else {"captures"}
        )
        require(set(baseline) == batch_keys, "Baseline suite does not match this run")
        for key, data, _ in plan:
            folder = baseline[key if args.suite or args.matrix else "captures"]
            require(
                set(settings(folder)[0]) == set(validate(data)),
                f"Baseline shots differ: {folder}",
            )
    require(
        plan and len({k for k, _, _ in plan}) == len(plan), "Empty or overlapping cases"
    )
    out = (
        Path(args.output).resolve()
        if args.output
        else temp_root() / ("Lakeside-" + uuid.uuid4().hex)
    )
    require(not out.exists(), f"Output already exists: {out}")
    try:
        revision = {
            "git": git(project, "rev-parse", "HEAD"),
            "dirty": bool(git(project, "status", "--porcelain")),
        }
    except (OSError, subprocess.CalledProcessError):
        revision = {"git": "unknown", "dirty": None}
    batch = bool(args.suite or args.matrix)
    out.parent.mkdir(parents=True, exist_ok=True)
    if batch:
        out.mkdir()
    results = {}
    failures = []
    for name, data, quality in plan:
        directory = out / name if batch else out
        try:
            rows = run_case(args, project, directory, data, quality, revision)
            results[name] = directory
            for row in rows:
                if args.min_fps and row["performance"]["fps"] < args.min_fps:
                    failures.append(f"{name}/{row['name']} below {args.min_fps} FPS")
        except (OSError, ValueError, subprocess.SubprocessError) as error:
            failures.append(f"{name}: {error}")
            print(failures[-1], file=sys.stderr)
    if batch:
        write(out / "suite.json", {"cases": list(results), "failures": failures})
    if results:
        report(out / "index.html", results, failures)
    require(not failures, "\n".join(failures))
    print("Screenshots saved to", out)
    if args.before:
        compare(
            Path(args.before).resolve(),
            out,
            out.with_name(out.name + "-comparison.png"),
            480,
            args.max_rmse,
            False,
        )


def report(path, results, failures, baseline=None, scores=None, sheets=None):
    def href(file):
        try:
            return quote(Path(os.path.relpath(file, path.parent)).as_posix())
        except ValueError:
            return file.as_uri()

    esc = html.escape
    page = [
        """<!doctype html><html lang="zh"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>湖畔小屋 · 画面检查</title>
<style>
body{background:#111a21;color:#e4edf2;max-width:1160px;margin:auto;padding:24px;font:16px/1.55 system-ui}
a{color:#99d9cc;margin-right:12px}h1,h2{color:#ffc980}h2{border-top:1px solid #47606c;padding-top:14px}
section{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(460px,100%),1fr));gap:18px}
article{background:#1b2933;padding:14px;border-radius:10px;min-width:0}
p{color:#b6c8d3;overflow-wrap:anywhere}figure{margin:0;position:relative}
img{width:100%;display:block}figure img+img{position:absolute;inset:0;clip-path:inset(0 0 0 50%)}
input{width:100%;accent-color:#ffc980}strong{color:#ffa698}article:fullscreen{overflow:auto}
</style><h1>湖畔小屋 · 画面检查</h1>"""
    ]
    page.append(
        f"<p>{len(results)} 组 · 自动检查{'未通过' if failures else '通过'} · 画面仍需目视确认</p>"
    )
    page.extend(f"<strong>{esc(str(error))}</strong><br>" for error in failures)
    if baseline:
        page.append(
            "<p>左侧为基线，右侧为本次画面。拖动滑块对比，点击图片放大。动态物体会影响差异值。</p>"
        )
    for key in results:
        page.append(f'<a href="#{quote(key)}">{esc(key)}</a>')
    for key, folder in results.items():
        page.append(f'<h2 id="{esc(key)}">{esc(key)}</h2>')
        if sheets:
            page.append(f'<a href="{href(sheets[key])}">三列拼图</a>')
        if (folder / "run.json").is_file():
            meta = read(folder / "run.json")
            page.append(
                "<p>"
                + esc(
                    f"{meta['git'][:10]} {'有未提交改动' if meta['dirty'] else ''} · "
                    f"{meta['engine']} · {meta['renderer']} · "
                    f"折叠日志 {meta['known_log_lines']} 行"
                )
                + "</p>"
            )
            page.extend(f"<p>{esc(line)}</p>" for line in meta.get("exit_warnings", []))
        for file in ("capture.log", "shots.json", "scenario.json", "motion.avi"):
            if (folder / file).is_file():
                page.append(f'<a href="{href(folder / file)}">{file}</a>')
        page.append("<section>")
        rows = (
            read(folder / "shots.json")
            if (folder / "shots.json").exists()
            else [{"name": p.stem} for p in sorted(folder.glob("*.png"))]
        )
        for row in rows:
            name = row["name"]
            current = href(folder / (name + ".png"))
            page.append(f"<article><b>{esc(name)}</b> ")
            if scores:
                page.append(f" · RMSE {scores[key][name]:.3f} ")
            page.append(f'<a href="{current}">原图</a>')
            if baseline:
                old = href(baseline[key] / (name + ".png"))
                page.append(f'<a href="{old}">基线</a>')
            page.append(
                '<figure onclick="document.fullscreenElement?document.exitFullscreen():this.parentNode.requestFullscreen()">'
            )
            if baseline:
                page.append(f'<img loading="lazy" src="{old}" alt="基线">')
            page.append(f'<img loading="lazy" src="{current}" alt="本次"></figure>')
            if baseline:
                page.append(
                    """<input type="range" aria-label="前后对比" oninput="this.previousElementSibling.lastChild.style.clipPath='inset(0 0 0 '+this.value+'%)'">"""
                )
            if "camera" in row:
                info = f"{row['biome']} · {row['house']} · {row['weather']} · {row['quality']} · {row['size']} · FOV {row['fov']} · {row['action']}"
                page.append(
                    "<p>"
                    + esc(info)
                    + "<br>"
                    + esc(str([round(v, 3) for v in row["camera"]]))
                    + "</p>"
                )
                p = row["performance"]
                if p:
                    page.append(
                        f"{p['fps']:.1f} FPS · 平均 {p['mean_ms']:.2f} ms · P95 {p['p95_ms']:.2f} ms · "
                        f"{p['draw_calls']:.0f} draw calls · {p['video_mib']:.1f} MiB"
                    )
            page.append("</article>")
        page.append("</section>")
    path.write_text("\n".join(page) + "</html>", encoding="utf8")
    print("Report:", path)


def manifest(folder):
    """Only compare complete sets. Never pair an accidental intersection."""
    require(folder.is_dir(), f"Missing directory: {folder}")
    if (folder / "suite.json").exists():
        data = read(folder / "suite.json")
        require(data["cases"] and not data["failures"], f"Incomplete suite: {folder}")
        require(all(NAME.fullmatch(n) for n in data["cases"]), "Invalid suite case")
        return {key: folder / key for key in data["cases"]}
    return {"captures": folder}


def settings(folder):
    paths = sorted(folder.glob("*.png"), key=lambda p: p.name.upper())
    require(
        paths and all(NAME.fullmatch(p.stem) for p in paths),
        f"Invalid PNG names or empty folder: {folder}",
    )
    names = [p.stem for p in paths]
    rows = {}
    if (folder / "shots.json").exists():
        records = read(folder / "shots.json")
        rows = {r["name"]: r for r in records}
        require(
            len(records) == len(names) and set(names) == set(rows),
            f"Missing or extra PNG in {folder}",
        )
    return names, rows


def compare(before, after, output, width, limit, allow):
    left, right = manifest(before), manifest(after)
    require(math.isfinite(limit), "Invalid RMSE threshold")
    require(left.keys() == right.keys(), "Suite cases differ")
    require(output.suffix.lower() == ".png", "Expected .png output")
    output.parent.mkdir(parents=True, exist_ok=True)
    sheets, scores, failures = {}, {}, []
    page = output.with_suffix(".html")
    require(not page.exists(), f"Report exists: {page}")
    for key in right:
        names, a = settings(left[key])
        other, b = settings(right[key])
        require(
            names == other, f"{key} missing or extra shots: {set(names) ^ set(other)}"
        )
        if not allow:
            require(bool(a) == bool(b), "Missing shot metadata on one side")
            if a:
                for name in names:
                    for field in (
                        "camera",
                        "rotation_rad",
                        "fov",
                        "quality",
                        "scale",
                        "biome",
                        "house",
                        "stage",
                        "hud",
                        "action",
                        "weather",
                        "target_time",
                    ):
                        require(
                            a[name][field] == b[name][field],
                            f"{key}/{name} changed {field}",
                        )
                if all((f / "run.json").is_file() for f in (left[key], right[key])):
                    require(
                        read(left[key] / "run.json")["fixed"]
                        == read(right[key] / "run.json")["fixed"],
                        "Mixed fixed and live captures",
                    )
        sheet = (
            output
            if len(right) == 1
            else output.with_name(output.stem + "-" + key + ".png")
        )
        for suffix in (".png", ".txt", ".tsv"):
            require(
                not sheet.with_suffix(suffix).exists(),
                f"Report already exists: {sheet}",
            )
        require(
            sheet.parent not in (left[key], right[key]),
            "Keep comparison files outside screenshot folders",
        )
        # Windows PowerShell runs the .NET Framework drawing code in a fresh process,
        # independent of the caller (PowerShell 7 or 5.1).
        shell = (
            Path(os.environ["SystemRoot"])
            / "System32/WindowsPowerShell/v1.0/powershell.exe"
        )
        subprocess.run(
            [
                str(shell),
                "-NoProfile",
                "-NonInteractive",
                "-File",
                str(HERE / "sheet.ps1"),
                "-Before",
                str(left[key]),
                "-After",
                str(right[key]),
                "-Output",
                str(sheet),
                "-CellWidth",
                str(width),
            ],
            check=True,
        )
        values = sheet.with_suffix(".tsv").read_text(encoding="utf-8-sig").splitlines()
        scores[key] = dict(zip(names, map(float, values), strict=True))
        sheets[key] = sheet
        for name, score in scores[key].items():
            if limit >= 0 and score > limit:
                failures.append(f"{key}/{name}: RMSE {score:.3f} > {limit}")
    report(page, right, failures, left, scores, sheets)
    require(not failures, "\n".join(failures))


def main():
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="mode", required=True)
    capture = sub.add_parser("run")
    diff = sub.add_parser("compare")
    for p in (capture, diff):
        p.add_argument("--before", required=p is diff)
        p.add_argument("--output")
        p.add_argument("--max-rmse", type=float, default=-1)
    diff.add_argument("--after", required=True)
    diff.add_argument("--width", type=int, default=512)
    diff.add_argument("--allow-settings-change", action="store_true")
    capture.add_argument(
        "--project", default=str(HERE.parent.parent / "godot-lakeside")
    )
    capture.add_argument("--resolution", default="1280x720")
    capture.add_argument("--godot", default="godot")
    capture.add_argument("--scenario")
    capture.add_argument("--suite", choices=SUITES)
    capture.add_argument("--quality", choices=QUALITIES)
    capture.add_argument("--min-fps", type=float, default=0)
    for key in ("fixed", "hud", "matrix", "verbose"):
        capture.add_argument("--" + key, action="store_true")
    for key in ("frames", "samples", "video"):
        capture.add_argument("--" + key, type=int, default=0)
    args = parser.parse_args()
    if args.mode == "run":
        from check_copy import violations

        errors = list(violations(Path(args.project)))
        if errors:
            raise ValueError("\n".join(errors))
        run(args)
    else:
        output = (
            Path(args.output).resolve()
            if args.output
            else temp_root() / ("Lakeside-" + uuid.uuid4().hex + ".png")
        )
        compare(
            Path(args.before).resolve(),
            Path(args.after).resolve(),
            output,
            args.width,
            args.max_rmse,
            args.allow_settings_change,
        )


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.SubprocessError) as exc:
        sys.exit(str(exc))
