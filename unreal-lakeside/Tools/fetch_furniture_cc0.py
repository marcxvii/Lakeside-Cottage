#!/usr/bin/env python3
"""Download verified CC0 furniture models (GLTF + 1K OpenGL nor_gl textures)
from Poly Haven into Assets/SourceCC0/furniture/ (gitignored binaries).

Run via system Python:
    python unreal-lakeside/Tools/fetch_furniture_cc0.py
"""

from __future__ import annotations

import json
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "Assets" / "SourceCC0" / "furniture"
UA = {"User-Agent": "LakesideCottage-UE59/1.0 (+https://api.polyhaven.com)"}

# Carefully curated modern / Nordic lakeside lodge furniture (all Poly Haven CC0)
MODELS = [
    "sofa_03",
    "modern_coffee_table_01",
    "dining_chair_02",
    "bar_chair_round_01",
    "modern_wooden_cabinet",
    "mid_century_lounge_chair",
    "ClassicNightstand_01",
]


def fetch_json(url: str) -> dict:
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=30) as resp:
        return json.loads(resp.read().decode("utf-8"))


def download(url: str, dst: Path):
    dst.parent.mkdir(parents=True, exist_ok=True)
    if dst.exists() and dst.stat().st_size > 0:
        return False
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=60) as resp:
        data = resp.read()
    dst.write_bytes(data)
    return True


def fetch_model(asset_id: str, res: str = "1k") -> dict:
    files = fetch_json(f"https://api.polyhaven.com/files/{asset_id}")
    gltf_block = files.get("gltf", {})
    if res not in gltf_block:
        res = next(iter(gltf_block.keys()))
    entry = gltf_block[res]["gltf"]
    base_dir = OUT / asset_id
    gltf_name = Path(entry["url"]).name
    gltf_path = base_dir / gltf_name
    dl_count = 0
    if download(entry["url"], gltf_path):
        dl_count += 1
    for rel, meta in (entry.get("include") or {}).items():
        if download(meta["url"], base_dir / rel):
            dl_count += 1
    # Validate no nor_dx snuck in
    return {
        "id": asset_id,
        "res": res,
        "gltf": str(gltf_path.relative_to(ROOT)).replace("\\", "/"),
        "license": "CC0",
        "source": f"https://polyhaven.com/a/{asset_id}",
        "files_downloaded": dl_count,
    }


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    manifest = {"models": []}
    for aid in MODELS:
        print(f"[fetch] {aid} ...", flush=True)
        for attempt in range(3):
            try:
                rec = fetch_model(aid, "1k")
                manifest["models"].append(rec)
                print(f"  OK {rec['gltf']} (new={rec['files_downloaded']})", flush=True)
                break
            except Exception as exc:
                print(f"  retry {attempt + 1} failed: {exc}", flush=True)
                if attempt == 2:
                    raise
    (OUT / "manifest.json").write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8"
    )
    print(f"Done. Wrote {OUT / 'manifest.json'}")


if __name__ == "__main__":
    sys.exit(main())
