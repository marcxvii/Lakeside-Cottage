"""Launch only the non-rendering UE Python commandlet on Windows."""
import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
EXE = Path(r"D:\ue5.9\UE_5.9\Engine\Binaries\Win64\UnrealEditor-Cmd.exe")


def main():
    if os.name != "nt" or not EXE.is_file():
        raise SystemExit("Requires the local Windows UE 5.9 installation")
    tasks = subprocess.check_output(["tasklist.exe", "/FO", "CSV", "/NH"],
                                    creationflags=subprocess.CREATE_NO_WINDOW).lower()
    if b'"unrealeditor.exe"' in tasks or b'"unrealeditor-cmd.exe"' in tasks:
        raise SystemExit("Editor running. Use the current editor's MCP session or wait.")
    folder = Path(tempfile.gettempdir()) / "Lakeside-Cottage"
    folder.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=folder) as tmp:
        log = Path(tmp) / "inspect.log"
        args = [EXE, ROOT / "LakesideCottageUE.uproject", "-run=pythonscript",
                f"-script={ROOT / 'Tools/inspect_scene.py'}", "-unattended", "-nullrhi",
                "-nop4", "-nosplash", "-nosound", "-NoAutoSave", f"-abslog={log}"]
        result = subprocess.run(args, timeout=300, creationflags=subprocess.CREATE_NO_WINDOW,
                                env=dict(os.environ, LAKESIDE_INSPECT_COMMANDLET="1"))
        lines = log.read_text(encoding="utf8", errors="replace").splitlines() if log.exists() else []
        hits = [line.split("LAKESIDE_SNAPSHOT ", 1)[1] for line in lines if "LAKESIDE_SNAPSHOT " in line]
        if result.returncode or len(hits) != 1:
            errors = [line for line in lines if "Error:" in line]
            raise SystemExit("Snapshot failed. " + "\n".join((errors or lines)[-10:]))
        path = Path(hits[0].strip())
        count = len(json.loads(path.read_text(encoding="utf8"))["actors"])
        if count <= 0:
            raise SystemExit("Missing or empty snapshot")
        print("LAKESIDE_SNAPSHOT", path)
        print("Actors:", count)


if __name__ == "__main__":
    main()
