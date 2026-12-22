"""Quick UE 5.9 workspace health check for Lakeside Cottage agents."""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
UE_ROOT = Path(r"D:\ue5.9\UE_5.9")
UPROJECT = ROOT / "unreal-lakeside" / "LakesideCottageUE.uproject"
MCP_URL = "http://127.0.0.1:8090/mcp"


def check_vs() -> str:
    vswhere = Path(os.environ.get("ProgramFiles(x86)", r"C:\Program Files (x86)")) / "Microsoft Visual Studio" / "Installer" / "vswhere.exe"
    if not vswhere.exists():
        return "MISSING (vswhere.exe not found)"
    res = subprocess.run(
        [str(vswhere), "-all", "-products", "*", "-property", "installationVersion"],
        capture_output=True, text=True, timeout=10,
    )
    ver = res.stdout.strip().splitlines()
    return f"OK ({', '.join(ver)})" if ver else "MISSING (no VS instance)"


def check_sdk() -> str:
    inc = Path(os.environ.get("ProgramFiles(x86)", r"C:\Program Files (x86)")) / "Windows Kits" / "10" / "Include"
    if not inc.exists():
        return "MISSING"
    vers = sorted(p.name for p in inc.iterdir() if p.is_dir())
    return f"OK ({', '.join(vers)})" if vers else "MISSING"


def check_netfx_sdk() -> str:
    netfx = Path(os.environ.get("ProgramFiles(x86)", r"C:\Program Files (x86)")) / "Windows Kits" / "NETFXSDK"
    if not netfx.exists():
        return "MISSING (install Microsoft.Net.Component.4.8.SDK via VS Installer)"
    vers = sorted(p.name for p in netfx.iterdir() if (p / "Include" / "um").exists())
    return f"OK ({', '.join(vers)})" if vers else "MISSING (Include/um not found)"


def check_mcp() -> str:
    payload = json.dumps({
        "jsonrpc": "2.0",
        "id": 1,
        "method": "initialize",
        "params": {
            "protocolVersion": "2025-03-26",
            "capabilities": {},
            "clientInfo": {"name": "lakeside-check", "version": "1.0"},
        },
    }).encode("utf-8")
    req = urllib.request.Request(
        MCP_URL,
        data=payload,
        headers={"Content-Type": "application/json", "Accept": "application/json, text/event-stream"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=3) as resp:
            data = json.loads(resp.read().decode("utf-8", "replace"))
            info = data.get("result", {}).get("serverInfo", {})
            return f"ONLINE ({info.get('name', 'unreal-mcp')} {info.get('version', '')})"
    except Exception as exc:
        return f"OFFLINE ({exc})"


def check_git() -> str:
    if not shutil.which("git"):
        return "git not found"
    br = subprocess.run(["git", "branch", "--show-current"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    head = subprocess.run(["git", "log", "-1", "--oneline"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    return f"branch={br} head={head}"


def main() -> None:
    checks = [
        ("UE 5.9 Engine", f"OK ({UE_ROOT})" if (UE_ROOT / "Engine/Binaries/Win64/UnrealEditor.exe").exists() else f"MISSING ({UE_ROOT})"),
        ("AgentTools", f"OK ({UE_ROOT / 'Engine/Extras/AgentTools'})" if (UE_ROOT / "Engine/Extras/AgentTools/ue_log_digest.py").exists() else "MISSING"),
        ("Project", f"OK ({UPROJECT})" if UPROJECT.exists() else "MISSING"),
        ("VS BuildTools", check_vs()),
        ("Windows SDK", check_sdk()),
        ("NetFx SDK", check_netfx_sdk()),
        ("MCP :8090", check_mcp()),
        ("Git", check_git()),
    ]
    for label, status in checks:
        print(f"{label:15s}: {status}")


if __name__ == "__main__":
    main()
