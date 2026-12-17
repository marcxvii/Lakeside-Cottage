#!/usr/bin/env python3
"""
Lakeside Cottage v0.10.0 — CC0 / Public Domain Asset Fetcher
Fetches:
  1. Real Public Domain high-definition rain recordings (.ogg / .mp3) from Wikimedia Commons
  2. Poly Haven CC0 luxury & modern apartment furniture 3D models (.glb, 1K embedded)
  3. Additional Poly Haven CC0 PBR textures (brushed_metal, woven_rug)
"""

import json
import shutil
import sys
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fetch_assets as base

ROOT_DIR = Path(__file__).resolve().parent.parent
ASSETS_DIR = ROOT_DIR / "godot-lakeside" / "assets"

RAIN_AUDIO_SPECS = [
    (
        "rain_drizzle.mp3",
        "https://upload.wikimedia.org/wikipedia/commons/e/ed/Listening_to_Raindrops_%281035382_-_drizzle_loop%29.mp3",
        "Public domain - Listening to Raindrops (drizzle loop)",
    ),
    (
        "rain_heavy.mp3",
        "https://upload.wikimedia.org/wikipedia/commons/5/56/Listening_to_Raindrops_%281035382_-_heavy_loop%29.mp3",
        "Public domain - Listening to Raindrops (heavy loop)",
    ),
    (
        "rain_drops.mp3",
        "https://upload.wikimedia.org/wikipedia/commons/d/d0/Listening_to_Raindrops_%281035382_-_large_loop%29.mp3",
        "Public domain - Listening to Raindrops (large raindrops loop)",
    ),
    (
        "rain_window.ogg",
        "https://upload.wikimedia.org/wikipedia/commons/4/41/Rain_against_the_window.ogg",
        "Public domain - Rain against the window",
    ),
]

FURNITURE_MODELS = [
    ("sofa_modern.glb", "Sofa_01"),
    ("lounge_chair.glb", "mid_century_lounge_chair"),
    ("modern_armchair.glb", "modern_arm_chair_01"),
    ("coffee_table_round.glb", "coffee_table_round_01"),
    ("coffee_table_modern.glb", "modern_coffee_table_01"),
    ("desk_lamp_arm.glb", "desk_lamp_arm_01"),
    ("ceiling_lamp_modern.glb", "modern_ceiling_lamp_01"),
    ("potted_plant_tall.glb", "potted_plant_01"),
    ("potted_plant_monstera.glb", "potted_plant_02"),
    ("modern_cabinet.glb", "modern_wooden_cabinet"),
    ("ottoman_cozy.glb", "Ottoman_01"),
]

EXTRA_TEXTURES = [
    ("brushed_metal", ["metal_plate", "brushed_metal", "corrugated_iron", "steel_plate", "metal"], ["rust", "dirty", "damaged"]),
    ("woven_rug", ["woven_carpet", "carpet", "rug", "knitted", "wool_fabric", "fabric_pattern_07"], ["leather", "metal", "wood"]),
]


def fetch_rain_audio(manifest: dict) -> None:
    print("\n=== [1/3] Fetching Public Domain HD Rain Audio ===")
    out_dir = ASSETS_DIR / "audio"
    out_dir.mkdir(parents=True, exist_ok=True)
    manifest["audio"] = {}
    for fname, url, desc in RAIN_AUDIO_SPECS:
        dest = out_dir / fname
        if dest.exists() and dest.stat().st_size > 10000:
            print(f"  -> {fname}: already exists ({dest.stat().st_size // 1024} KB), skipping")
            manifest["audio"][fname] = {"path": f"res://assets/audio/{fname}", "license": "Public domain", "desc": desc}
            continue
        print(f"  -> Downloading {fname}...")
        if base.http_download(url, dest):
            print(f"     OK {fname} ({dest.stat().st_size // 1024} KB)")
            manifest["audio"][fname] = {"path": f"res://assets/audio/{fname}", "license": "Public domain", "desc": desc}
        else:
            print(f"  [WARN] Failed to download {fname}")


def fetch_furniture_models(manifest: dict) -> None:
    print("\n=== [2/3] Fetching Poly Haven CC0 Luxury Furniture Models (.glb) ===")
    out_dir = ASSETS_DIR / "models" / "furniture"
    out_dir.mkdir(parents=True, exist_ok=True)
    tmp_root = out_dir / "_tmp_gltf"
    manifest["furniture_models"] = {}

    for glb_name, asset_id in FURNITURE_MODELS:
        glb_dest = out_dir / glb_name
        if glb_dest.exists() and glb_dest.stat().st_size > 10000:
            print(f"  -> {glb_name} ({asset_id}): already exists ({glb_dest.stat().st_size // 1024} KB), skipping")
            manifest["furniture_models"][glb_name] = {"id": asset_id, "path": f"res://assets/models/furniture/{glb_name}"}
            continue
        print(f"  -> Fetching {asset_id} -> {glb_name}...")
        try:
            files_json = base.http_get_json(f"{base.API_BASE}/files/{asset_id}")
        except Exception as exc:
            print(f"  [WARN] Could not fetch files json for {asset_id}: {exc}")
            continue
        gltf_node = files_json.get("gltf", {})
        picked = None
        picked_res = None
        for res in ("1k", "2k"):
            if res in gltf_node and "gltf" in gltf_node[res]:
                picked = gltf_node[res]["gltf"]
                picked_res = res
                break
        if not picked or "url" not in picked:
            print(f"  [WARN] No glTF for {asset_id}")
            continue
        work_dir = tmp_root / asset_id
        work_dir.mkdir(parents=True, exist_ok=True)
        gltf_file = work_dir / f"{asset_id}.gltf"
        if not base.http_download(picked["url"], gltf_file):
            continue
        include_map = picked.get("include", {})
        ok_all = True
        for rel_path, info in include_map.items():
            sub_url = info.get("url")
            if not sub_url:
                continue
            if not base.http_download(sub_url, work_dir / rel_path):
                ok_all = False
                break
        if not ok_all:
            print(f"  [WARN] Incomplete includes for {asset_id}")
            continue
        if base.pack_gltf_to_glb(gltf_file, glb_dest):
            size_kb = glb_dest.stat().st_size // 1024
            print(f"     OK packed -> {glb_name} ({picked_res}, {size_kb} KB)")
            manifest["furniture_models"][glb_name] = {
                "id": asset_id,
                "res": picked_res,
                "path": f"res://assets/models/furniture/{glb_name}",
                "size_kb": size_kb,
            }
    if tmp_root.exists():
        shutil.rmtree(tmp_root, ignore_errors=True)


def fetch_extra_textures(manifest: dict) -> None:
    print("\n=== [3/3] Fetching Extra Poly Haven CC0 PBR Textures ===")
    catalog = base.http_get_json(f"{base.API_BASE}/assets?t=textures")
    used = set()
    manifest["extra_textures"] = {}
    for subdir, keywords, excludes in EXTRA_TEXTURES:
        out_dir = ASSETS_DIR / "textures" / subdir
        if (out_dir / "albedo.jpg").exists() and (out_dir / "nor_gl.jpg").exists():
            print(f"  -> {subdir}: already present, skipping")
            continue
        out_dir.mkdir(parents=True, exist_ok=True)
        asset_id = base.pick_best_asset(catalog, keywords, excludes, used)
        if not asset_id:
            print(f"  [WARN] No texture found for {subdir}")
            continue
        used.add(asset_id)
        print(f"  -> {subdir}: selected '{asset_id}'")
        files_json = base.http_get_json(f"{base.API_BASE}/files/{asset_id}")
        diff_url, diff_ext = base.find_map_url(files_json, ["Diffuse", "diff", "col"])
        nor_url, nor_ext = base.find_map_url(files_json, ["nor_gl"])
        rough_url, rough_ext = base.find_map_url(files_json, ["Rough", "rough"])
        entry = {"id": asset_id, "files": {}}
        if diff_url and base.http_download(diff_url, out_dir / f"albedo.{diff_ext}"):
            entry["files"]["albedo"] = f"res://assets/textures/{subdir}/albedo.{diff_ext}"
        if nor_url and base.http_download(nor_url, out_dir / f"nor_gl.{nor_ext}"):
            entry["files"]["nor_gl"] = f"res://assets/textures/{subdir}/nor_gl.{nor_ext}"
        if rough_url and base.http_download(rough_url, out_dir / f"rough.{rough_ext}"):
            entry["files"]["rough"] = f"res://assets/textures/{subdir}/rough.{rough_ext}"
        manifest["extra_textures"][subdir] = entry
        print(f"     OK {subdir}: {list(entry['files'].keys())}")


def main() -> int:
    manifest = {"version": "0.10.0"}
    fetch_rain_audio(manifest)
    fetch_furniture_models(manifest)
    fetch_extra_textures(manifest)
    out = ASSETS_DIR / "v10_assets_manifest.json"
    out.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"\nDone! Manifest written to {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
