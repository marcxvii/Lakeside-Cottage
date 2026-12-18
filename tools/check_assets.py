#!/usr/bin/env python3
"""Validate Lakeside Cottage asset manifest and on-disk PBR channels.

Usage: python tools/check_assets.py
Exits non-zero if any referenced file is missing or a normal map is not OpenGL.
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "godot-lakeside" / "assets"
MANIFEST = ASSETS / "polyhaven_manifest.json"


def res_to_path(res_path: str) -> Path:
    if res_path.startswith("res://"):
        return ROOT / "godot-lakeside" / res_path[len("res://"):]
    return Path(res_path)


def main() -> int:
    if not MANIFEST.exists():
        print(f"[ERROR] manifest missing: {MANIFEST}")
        return 1
    data = json.loads(MANIFEST.read_text(encoding="utf-8"))
    errors = []

    for section, entries in data.items():
        if not isinstance(entries, dict):
            continue
        for key, meta in entries.items():
            if not isinstance(meta, dict):
                continue
            if "files" in meta:
                files = meta["files"]
                for channel in ("albedo", "nor_gl", "rough"):
                    if channel not in files:
                        errors.append(f"[{section}/{key}] missing channel: {channel}")
                for channel, res_path in files.items():
                    if "nor_dx" in channel.lower() or "nor_dx" in str(res_path).lower():
                        errors.append(f"[{section}/{key}] DirectX normal map forbidden: {res_path}")
                    path = res_to_path(str(res_path))
                    if not path.is_file():
                        errors.append(f"[{section}/{key}] file missing: {res_path}")
            else:
                res_path = meta.get("path", "")
                if res_path:
                    path = res_to_path(str(res_path))
                    if not path.is_file():
                        errors.append(f"[{section}/{key}] file missing: {res_path}")

    if errors:
        for err in errors:
            print(err)
        print(f"\n{len(errors)} asset problem(s) found.")
        return 1
    print("All manifest assets validated.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
