"""一键打包独立试玩包到 D:/Lakeside-Playtest。

用法：
    python unreal-lakeside/Tools/build_playtest_pack.py
    python unreal-lakeside/Tools/build_playtest_pack.py --dry-run
    python unreal-lakeside/Tools/build_playtest_pack.py --out D:/Lakeside-Playtest --clientconfig Shipping
    python unreal-lakeside/Tools/build_playtest_pack.py --skip-build --skip-cook

正式打包前会检查编辑器占用、目标盘剩余空间和 CC0Import 目录。
打包成功后会在目标目录生成 Play-Lakeside-Standalone.cmd。
试玩存档固定写入目标目录下的 UserData，不碰开发工程的 Saved/SaveGames。
本机试玩包固定加 -skipiostore 走遗留 Pak，不读 ZenServer oplog。
注意 Saved/Cooked 若是旧 Zen cook 产物，直接 --skip-cook 会被 Staging 的
zenfs.manifest 检查拦下，必须先按无 Zen 方式完整重 Cook 一次。
"""

from __future__ import annotations

import argparse
import shutil
import subprocess
import sys
from pathlib import Path

RUNUAT_BAT = Path(r"D:\ue5.9\UE_5.9\Engine\Build\BatchFiles\RunUAT.bat")
DEFAULT_OUT = Path(r"D:\Lakeside-Playtest")
MIN_FREE_GB = 15
PROJECT_DIR = Path(__file__).resolve().parent.parent


def find_uproject(project_dir: Path) -> Path:
    preferred = project_dir / "LakesideCottageUE.uproject"
    if preferred.exists():
        return preferred
    candidates = sorted(project_dir.glob("*.uproject"))
    return candidates[0] if candidates else preferred


def editor_processes() -> list[str]:
    """返回正在运行的 UnrealEditor 进程名列表。查不到时返回空列表并注明。"""
    if sys.platform != "win32":
        return []
    try:
        result = subprocess.run(
            ["tasklist", "/FO", "CSV", "/NH"],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=15,
            check=False,
        )
    except (OSError, subprocess.TimeoutExpired):
        return []
    found: list[str] = []
    for line in result.stdout.splitlines():
        name = line.split(",", 1)[0].strip().strip('"').lower()
        if name.startswith("unrealeditor"):
            found.append(name)
    return found


def disk_anchor(path: Path) -> Path:
    anchor = path.resolve() if path.is_absolute() else (Path.cwd() / path).resolve()
    while not anchor.exists() and anchor.parent != anchor:
        anchor = anchor.parent
    return anchor


def run_checks(
    uproject: Path, out_dir: Path, min_free_gb: int
) -> list[tuple[str, bool, str]]:
    checks: list[tuple[str, bool, str]] = []

    checks.append(
        (
            "工程文件",
            uproject.exists(),
            str(uproject) if uproject.exists() else f"找不到 {uproject}",
        )
    )
    checks.append(
        (
            "RunUAT 脚本",
            RUNUAT_BAT.exists(),
            str(RUNUAT_BAT) if RUNUAT_BAT.exists() else f"找不到 {RUNUAT_BAT}",
        )
    )

    cc0_dir = PROJECT_DIR / "Content" / "CC0Import"
    checks.append(
        (
            "CC0Import 目录",
            cc0_dir.is_dir(),
            str(cc0_dir)
            if cc0_dir.is_dir()
            else f"缺少 {cc0_dir}，此目录不进 Git，打包前本地必须存在",
        )
    )

    main_map = PROJECT_DIR / "Content" / "Maps" / "Lakeside_Main.umap"
    checks.append(
        (
            "主地图",
            main_map.exists(),
            str(main_map) if main_map.exists() else f"找不到 {main_map}",
        )
    )

    running = editor_processes()
    checks.append(
        (
            "编辑器占用",
            not running,
            "没有运行中的 UnrealEditor"
            if not running
            else f"发现 {', '.join(sorted(set(running)))}，正式打包前请先关闭编辑器，避免 .umap 和 DLL 被锁",
        )
    )

    anchor = disk_anchor(out_dir)
    try:
        free_gb = shutil.disk_usage(anchor).free / (1024**3)
        checks.append(
            (
                "目标盘剩余空间",
                free_gb >= min_free_gb,
                f"{anchor} 剩余 {free_gb:.1f} GB，需要至少 {min_free_gb} GB",
            )
        )
    except OSError as exc:
        checks.append(("目标盘剩余空间", False, f"无法读取 {anchor} 的空间：{exc}"))

    return checks


def launcher_cmd_text() -> str:
    lines = [
        "@echo off",
        "setlocal",
        "chcp 65001 >nul",
        'cd /d "%~dp0"',
        'set "BASE=%~dp0"',
        'set "USERDIR=%~dp0UserData"',
        'if not exist "%USERDIR%" mkdir "%USERDIR%"',
        'set "EXE="',
        'if exist "%BASE%Windows\\LakesideCottageUE.exe" set "EXE=%BASE%Windows\\LakesideCottageUE.exe"',
        'if not defined EXE if exist "%BASE%WindowsNoEditor\\LakesideCottageUE.exe" set "EXE=%BASE%WindowsNoEditor\\LakesideCottageUE.exe"',
        'if not defined EXE if exist "%BASE%Windows\\LakesideCottageUE-Win64-Shipping.exe" set "EXE=%BASE%Windows\\LakesideCottageUE-Win64-Shipping.exe"',
        'if not defined EXE if exist "%BASE%WindowsNoEditor\\LakesideCottageUE-Win64-Shipping.exe" set "EXE=%BASE%WindowsNoEditor\\LakesideCottageUE-Win64-Shipping.exe"',
        "if not defined EXE goto missing",
        'start "" "%EXE%" -UserDir="%USERDIR%" -windowed -ResX=1920 -ResY=1080',
        "exit /b 0",
        ":missing",
        "echo 还没有找到打包好的试玩程序。",
        "echo 请先完成打包以后再双击这个文件。",
        "pause",
        "exit /b 1",
    ]
    return "\r\n".join(lines) + "\r\n"


def build_command(
    uproject: Path,
    out_dir: Path,
    clientconfig: str,
    skip_build: bool = False,
    skip_cook: bool = False,
) -> list[str]:
    # UAT 参数语义见 ProjectParams.cs：-skipbuild 置 Build=false，
    # -skipcook 置 SkipCook=true 且 Cook=true；-skipiostore 让 Staging
    # 不创建 IoStore 容器并跳过 Zen oplog 读取。不要传 -zenstore。
    command = [
        str(RUNUAT_BAT),
        "BuildCookRun",
        f"-project={uproject}",
        "-noP4",
        "-platform=Win64",
        f"-clientconfig={clientconfig}",
        "-skipbuild" if skip_build else "-build",
        "-skipcook" if skip_cook else "-cook",
        "-stage",
        "-pak",
        "-skipiostore",
        "-archive",
        f"-archivedirectory={out_dir}",
        "-unattended",
        "-utf8output",
    ]
    return command


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="打包独立试玩包到 Lakeside-Playtest")
    parser.add_argument(
        "--out",
        type=Path,
        default=DEFAULT_OUT,
        help="打包输出目录，默认 D:\\Lakeside-Playtest",
    )
    parser.add_argument(
        "--clientconfig",
        choices=["Development", "Shipping"],
        default="Development",
        help="打包配置，默认 Development",
    )
    parser.add_argument(
        "--dry-run", action="store_true", help="只打印检查结果和完整命令，不启动 RunUAT"
    )
    parser.add_argument(
        "--min-free-gb", type=int, default=MIN_FREE_GB, help="目标盘最少剩余空间 GB"
    )
    parser.add_argument(
        "--skip-build",
        action="store_true",
        help="跳过重新编译游戏二进制，即 RunUAT 的 -skipbuild",
    )
    parser.add_argument(
        "--skip-cook",
        action="store_true",
        help="跳过 Cook，即 RunUAT 的 -skipcook。仅 Saved/Cooked 已是无 Zen 遗留 Cook 时可用",
    )
    args = parser.parse_args(argv)

    uproject = find_uproject(PROJECT_DIR)
    command = build_command(
        uproject, args.out, args.clientconfig, args.skip_build, args.skip_cook
    )

    print("前置检查：")
    checks = run_checks(uproject, args.out, args.min_free_gb)
    hard_failed = False
    for name, ok, detail in checks:
        if ok:
            print(f"  [通过] {name}：{detail}")
        elif name == "编辑器占用" and args.dry_run:
            # dry-run 只提醒。正式打包会拦截，因为编辑器会锁住 .umap 和 DLL。
            print(f"  [提醒] {name}：{detail}")
        else:
            hard_failed = True
            print(f"  [失败] {name}：{detail}")

    print("")
    print("打包命令：")
    print("  " + subprocess.list2cmdline(command))

    if args.dry_run:
        print("")
        print("这是 dry-run，不会启动 RunUAT，也不会写启动脚本。")
        return 2 if hard_failed else 0

    if hard_failed:
        print("")
        print("前置检查没有通过，已停止打包。")
        return 2

    args.out.mkdir(parents=True, exist_ok=True)
    print("")
    print("开始打包，请等命令跑完。")
    result = subprocess.run(command, cwd=str(PROJECT_DIR))
    if result.returncode != 0:
        print(f"打包失败，RunUAT 退出码 {result.returncode}。")
        return result.returncode

    launcher = args.out / "Play-Lakeside-Standalone.cmd"
    launcher.write_bytes(launcher_cmd_text().encode("utf-8"))
    print("")
    print(f"打包完成。启动脚本：{launcher}")
    print(f"试玩存档目录：{args.out / 'UserData'}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
