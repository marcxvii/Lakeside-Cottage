#!/usr/bin/env python3
"""
Lakeside Cottage — Poly Haven CC0 Realistic PBR / HDRI / GLB Asset Fetcher
Uses Poly Haven's public unauthenticated API (https://api.polyhaven.com) to fetch:
  1. 1K/2K PBR textures (Diffuse + OpenGL Normal nor_gl + Roughness)
  2. 1K/2K HDRI panoramas (day + starry night)
  3. Realistic nature 3D models converted/packaged as self-contained .glb files

All downloaded assets are CC0 (Public Domain) from Poly Haven.
"""

import json
import os
import struct
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

API_BASE = "https://api.polyhaven.com"
USER_AGENT = "LakesideCottageAssetFetcher/1.0 (+https://polyhaven.com)"
ROOT_DIR = Path(__file__).resolve().parent.parent
ASSETS_DIR = ROOT_DIR / "godot-lakeside" / "assets"

# Desired PBR texture categories -> (target_subdir, search_keywords, exclude_keywords)
TEXTURE_SPECS = [
    (
        "wood_planks",
        ["wood_planks", "plank", "weathered_planks", "old_wood", "rough_wood"],
        ["parquet", "herringbone", "painted", "floor_tiles"],
    ),
    (
        "roof",
        ["roof_slates", "wood_shingles", "roof_tiles", "shingles", "slate_roof"],
        ["terracotta", "clay_roof_tiles_02"],
    ),
    (
        "ground_grass",
        ["forest_ground", "mossy_ground", "forest_floor", "brown_mud_leaves", "grass_path", "dirt_grass"],
        ["dry_crack", "sand", "snow"],
    ),
    (
        "rock",
        ["rock_wall", "rough_rock", "weathered_rock", "rock_face", "mossy_rock", "cliff"],
        ["brick", "pavement", "cobble"],
    ),
    (
        "bark",
        ["bark_brown", "pine_bark", "tree_bark", "bark_willow", "bark"],
        ["wood_plank"],
    ),
    (
        "asphalt",
        ["asphalt_02", "asphalt_04", "asphalt_pit", "wet_asphalt", "asphalt", "cobblestone_pavement"],
        ["roof", "shingle", "sand"],
    ),
    (
        "concrete",
        ["concrete_wall_008", "concrete_wall_007", "weathered_concrete", "concrete_wall", "rough_plaster_brick", "concrete"],
        ["floor_tiles", "parquet", "cobble"],
    ),
    (
        "brick",
        ["red_brick_03", "brick_wall_001", "old_brick", "red_brick", "brick_wall", "weathered_brick"],
        ["plaster_brick", "floor", "cobble"],
    ),
    (
        "snow",
        ["snow_02", "snow_03", "snow_01", "snow_field", "snow"],
        ["rock", "mud", "asphalt", "roof"],
    ),
    (
        "marble",
        ["marble_01", "white_marble", "marble_tiles", "marble", "travertine"],
        ["broken", "moss", "dirty", "cobble"],
    ),
    (
        "parquet",
        ["herringbone_parquet", "wood_parquet", "laminate_floor", "parquet", "wood_floor"],
        ["rough", "damaged", "rotten", "bark"],
    ),
    (
        "plaster",
        ["painted_plaster_wall", "plaster_grey", "beige_wall", "white_plaster", "plaster"],
        ["damaged", "peeling", "brick", "broken", "dirty"],
    ),
    (
        "tiles",
        ["bathroom_tile", "ceramic_tile", "mosaic_tile", "floor_tiles_06", "subway_tile", "tiles"],
        ["roof", "broken", "damaged", "moss", "cobble"],
    ),
    (
        "fabric",
        ["fabric_pattern", "grey_fabric", "linen_fabric", "denim_fabric", "wool", "fabric"],
        ["leather", "carpet_dirty", "metal", "wood"],
    ),
    # v0.26 quality push: building shells, wet ground & organic surfaces
    (
        "wood_shingles",
        ["wood_shingles", "shingles", "cedar_shingles", "weathered_shingles"],
        ["roof_tiles", "terracotta", "plastic", "metal"],
    ),
    (
        "roof_tiles",
        ["roof_tiles_03", "roof_tiles_04", "roof_tiles_05", "clay_roof", "roof_slates_04"],
        ["metal", "plastic", "interior"],
    ),
    (
        "moss",
        ["moss_ground", "mossy_rock", "forest_floor", "moss_01", "moss"],
        ["wall", "brick", "asphalt"],
    ),
    (
        "mud",
        ["mud_ground", "dirt_ground", "brown_mud", "ground_mud", "wet_mud", "mud"],
        ["grass", "asphalt", "snow", "concrete"],
    ),
    (
        "sand",
        ["sand_01", "sand_02", "sand_03", "beach_sand", "coast_sand_01", "sand"],
        ["asphalt", "concrete", "tiles"],
    ),
    (
        "stone_wall",
        ["stone_wall_04", "stone_wall_05", "dry_stone", "cobblestone_wall", "medieval_wall"],
        ["brick", "plaster", "floor"],
    ),
    (
        "bark_birch",
        ["bark_birch", "birch_bark", "bark_willow", "pine_bark", "tree_bark"],
        ["wood_plank", "floor"],
    ),
    (
        "window_glass_dirt",
        ["dirty_window", "smudged_glass", "plastic_window", "window_frame"],
        ["building", "facade"],
    ),
    # v0.28 terrain splat layers: lush grass / packed earth / beach sand / leaf litter
    (
        "terrain_grass",
        ["grass_ground", "leafy_grass", "mossy_ground", "forest_floor"],
        ["snow", "asphalt", "tile", "cobble", "path", "wall"],
    ),
    (
        "terrain_dirt",
        ["brown_mud", "mud_forest", "forest_ground", "dirt_floor"],
        ["crack", "snow", "asphalt", "tile", "cobble", "gravel_road"],
    ),
    (
        "terrain_sand",
        ["coast_sand_01", "damp_beach_sand", "beach_sand", "park_sand"],
        ["snow", "asphalt", "tile", "cobble", "underwater", "aerial"],
    ),
    (
        "terrain_leaves",
        ["forest_leaves_04", "brown_mud_leaves_01", "leaves_forest_ground", "dry_decay_leaves"],
        ["snow", "asphalt", "tile", "cobble", "wall"],
    ),
]

# Exact Poly Haven IDs that must not be left to keyword scoring (avoids drift on re-fetch).
PINNED_TEXTURE_IDS = {
    "terrain_grass": "grass_ground",
    "terrain_dirt": "brown_mud",
    "terrain_sand": "coast_sand_01",
    "terrain_leaves": "forest_leaves_04",
}

HDRI_SPECS = [
    (
        "day.hdr",
        ["kloofendal", "meadow", "sunflowers", "golden_bay", "syferfontein", "clear_sky", "sunset", "evening_road"],
        ["night", "studio", "indoor", "warehouse", "interior", "moon"],
    ),
    (
        "night.hdr",
        ["dikhololo_night", "kloppenheim_02_puresky", "moonless_golf", "rogland_clear_night", "satara_night", "night", "star"],
        ["studio", "indoor", "street", "city", "neon", "car", "interior"],
    ),
]

MODEL_SPECS = [
    (
        "boulder_rock_1.glb",
        ["boulder", "rock_moss", "moss_rock", "stone_rock", "rock_0"],
        ["wall", "arch", "cliff_wall"],
    ),
    (
        "boulder_rock_2.glb",
        ["rock_04", "rock_05", "rock_06", "rock_07", "rock_08", "rock_boulder", "namaqualand_boulder"],
        ["wall", "arch"],
    ),
    (
        "bush_shrub.glb",
        ["fern", "shrub", "bush", "moss_log"],
        ["pot", "vase", "indoor", "planter"],
    ),
    (
        "fallen_log.glb",
        ["dead_tree_trunk", "fallen_log", "tree_stump"],
        ["pot", "vase", "indoor", "planter"],
    ),
    # v0.26 quality push: trees, rocks & props for the nature overhaul
    (
        "tree_oak.glb",
        ["oak", "oak_tree", "old_tree", "tree_oak", "big_tree"],
        ["low_poly", "cartoon", "stylized", "indoor", "potted"],
    ),
    (
        "tree_pine.glb",
        ["pine", "pine_tree", "fir", "spruce", "conifer", "scots_pine"],
        ["low_poly", "cartoon", "stylized", "indoor", "potted", "bush"],
    ),
    (
        "tree_birch.glb",
        ["birch", "birch_tree", "willow", "willow_tree"],
        ["low_poly", "cartoon", "stylized", "indoor", "potted"],
    ),
    (
        "rock_cliff.glb",
        ["cliff", "rock_face", "stone_rock", "boulder_03", "rock_09"],
        ["low_poly", "cartoon", "stylized", "indoor"],
    ),
    (
        "rock_pebble.glb",
        ["pebble", "small_rock", "gravel", "stone_pebble", "rock_10"],
        ["low_poly", "cartoon", "stylized", "indoor"],
    ),
    (
        "grass_clump.glb",
        ["grass", "wild_grass", "grass_plant", "meadow_grass"],
        ["low_poly", "cartoon", "stylized", "indoor", "potted"],
    ),
    # v0.28 nature ground dressing: mossy rock set, stump, twigs, shells, low shrubs
    (
        "moss_rocks.glb",
        ["rock_moss_set_01", "rock_moss_set_02", "mossy_rock"],
        ["low_poly", "cartoon", "stylized", "indoor", "cliff", "wall"],
    ),
    (
        "tree_stump.glb",
        ["tree_stump_01", "tree_stump_02", "tree_stump"],
        ["low_poly", "cartoon", "stylized", "indoor", "potted"],
    ),
    (
        "dry_branches.glb",
        ["dry_branches_medium_01", "dry_branches", "dead_branch"],
        ["low_poly", "cartoon", "stylized", "indoor", "potted"],
    ),
    (
        "seashell.glb",
        ["lambis_shell", "seashell", "shell"],
        ["low_poly", "cartoon", "stylized", "indoor", "food"],
    ),
    (
        "shrub_meadow.glb",
        ["shrub_03", "shrub_02", "shrub_04", "shrub"],
        ["low_poly", "cartoon", "stylized", "indoor", "potted", "flower"],
    ),
]

PINNED_MODEL_IDS = {
    "moss_rocks.glb": "rock_moss_set_01",
    "tree_stump.glb": "tree_stump_01",
    "dry_branches.glb": "dry_branches_medium_01",
    "seashell.glb": "lambis_shell",
    "shrub_meadow.glb": "shrub_03",
}


def http_get_json(url: str, retries: int = 3) -> dict:
    last_err = None
    for attempt in range(1, retries + 1):
        req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
        try:
            with urllib.request.urlopen(req, timeout=25) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except Exception as exc:
            last_err = exc
            print(f"  [retry {attempt}/{retries}] JSON fetch failed for {url}: {exc}")
            time.sleep(1.2 * attempt)
    raise RuntimeError(f"Failed to fetch JSON {url}: {last_err}")


def http_download(url: str, dest: Path, retries: int = 3) -> bool:
    dest.parent.mkdir(parents=True, exist_ok=True)
    for attempt in range(1, retries + 1):
        req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
        try:
            with urllib.request.urlopen(req, timeout=45) as resp:
                data = resp.read()
            if len(data) < 64:
                raise ValueError("Downloaded file too small")
            dest.write_bytes(data)
            return True
        except Exception as exc:
            print(f"  [retry {attempt}/{retries}] Download failed for {url}: {exc}")
            time.sleep(1.5 * attempt)
    return False


def pick_best_asset(catalog: dict, keywords: list[str], excludes: list[str], used_ids: set[str]) -> str | None:
    scored: list[tuple[int, str]] = []
    for asset_id, meta in catalog.items():
        if asset_id in used_ids:
            continue
        aid_low = asset_id.lower()
        name_low = str(meta.get("name", "")).lower()
        tags = [str(t).lower() for t in meta.get("tags", [])]
        cats = [str(c).lower() for c in meta.get("categories", [])]
        haystack = " ".join([aid_low, name_low] + tags + cats)

        if any(ex in haystack for ex in excludes):
            continue

        score = 0
        for idx, kw in enumerate(keywords):
            weight = len(keywords) - idx + 2
            if kw == aid_low or aid_low.startswith(kw):
                score += weight * 12
            elif kw in aid_low:
                score += weight * 6
            elif kw in name_low:
                score += weight * 4
            elif any(kw in t for t in tags + cats):
                score += weight * 2

        if score > 0:
            # Prefer moderately popular/well-tested assets
            dl = int(meta.get("download_count", 0))
            score += min(dl // 20000, 5)
            scored.append((score, asset_id))

    if not scored:
        return None
    scored.sort(key=lambda item: item[0], reverse=True)
    return scored[0][1]


def find_map_url(files_json: dict, map_candidates: list[str], res_order=("1k", "2k"), fmt_order=("jpg", "png")) -> tuple[str | None, str | None]:
    # Exact-name match first, then prefix match (e.g. Poly Haven's col_01 / col_02 variants).
    for map_key in map_candidates:
        if map_key not in files_json:
            continue
        node = files_json[map_key]
        if not isinstance(node, dict):
            continue
        for res in res_order:
            if res not in node or not isinstance(node[res], dict):
                continue
            for fmt in fmt_order:
                if fmt in node[res] and isinstance(node[res][fmt], dict) and "url" in node[res][fmt]:
                    return node[res][fmt]["url"], fmt
    for candidate in map_candidates:
        if len(candidate) < 3:
            continue
        for map_key in sorted(files_json.keys()):
            if not map_key.lower().startswith(candidate.lower()):
                continue
            node = files_json[map_key]
            if not isinstance(node, dict):
                continue
            for res in res_order:
                if res not in node or not isinstance(node[res], dict):
                    continue
                for fmt in fmt_order:
                    if fmt in node[res] and isinstance(node[res][fmt], dict) and "url" in node[res][fmt]:
                        return node[res][fmt]["url"], fmt
    return None, None


def fetch_textures(manifest: dict, only_missing: bool = False) -> None:
    print("\n=== [1/3] Fetching Poly Haven CC0 PBR Textures (Diffuse + nor_gl + Rough) ===")
    catalog = http_get_json(f"{API_BASE}/assets?t=textures")
    used: set[str] = set()
    existing_textures = manifest.get("textures", {}) if only_missing else {}
    manifest["textures"] = dict(existing_textures)
    for meta in existing_textures.values():
        if isinstance(meta, dict) and meta.get("id"):
            used.add(str(meta["id"]))

    for subdir, keywords, excludes in TEXTURE_SPECS:
        out_dir = ASSETS_DIR / "textures" / subdir
        if only_missing and (out_dir / "albedo.jpg").exists() and (out_dir / "nor_gl.jpg").exists():
            print(f"  -> {subdir}: already present, skipping")
            continue
        out_dir.mkdir(parents=True, exist_ok=True)
        asset_id = PINNED_TEXTURE_IDS.get(subdir) or pick_best_asset(catalog, keywords, excludes, used)
        if not asset_id:
            print(f"  [WARN] No matching texture found for {subdir}")
            continue
        used.add(asset_id)
        print(f"  -> {subdir}: selected '{asset_id}' ({catalog[asset_id].get('name', asset_id)})")
        files_json = http_get_json(f"{API_BASE}/files/{asset_id}")

        # Strict OpenGL normal map (nor_gl ONLY, never nor_dx)
        diff_url, diff_ext = find_map_url(files_json, ["Diffuse", "diff", "col"])
        nor_url, nor_ext = find_map_url(files_json, ["nor_gl"])
        rough_url, rough_ext = find_map_url(files_json, ["Rough", "rough"])

        entry = {"id": asset_id, "name": catalog[asset_id].get("name", asset_id), "files": {}}
        if diff_url:
            dest = out_dir / f"albedo.{diff_ext}"
            if http_download(diff_url, dest):
                entry["files"]["albedo"] = f"res://assets/textures/{subdir}/{dest.name}"
                print(f"     OK albedo -> {dest.name} ({dest.stat().st_size // 1024} KB)")
        if nor_url:
            dest = out_dir / f"nor_gl.{nor_ext}"
            if http_download(nor_url, dest):
                entry["files"]["nor_gl"] = f"res://assets/textures/{subdir}/{dest.name}"
                print(f"     OK nor_gl -> {dest.name} ({dest.stat().st_size // 1024} KB)")
        if rough_url:
            dest = out_dir / f"rough.{rough_ext}"
            if http_download(rough_url, dest):
                entry["files"]["rough"] = f"res://assets/textures/{subdir}/{dest.name}"
                print(f"     OK rough  -> {dest.name} ({dest.stat().st_size // 1024} KB)")
        height_url, height_ext = find_map_url(files_json, ["Displacement", "disp", "height"])
        if height_url:
            dest = out_dir / f"height.{height_ext}"
            if http_download(height_url, dest):
                entry["files"]["height"] = f"res://assets/textures/{subdir}/{dest.name}"
                print(f"     OK height -> {dest.name} ({dest.stat().st_size // 1024} KB)")

        manifest["textures"][subdir] = entry


def fetch_hdris(manifest: dict) -> None:
    print("\n=== [2/3] Fetching Poly Haven CC0 HDRI Skies (1K/2K .hdr) ===")
    catalog = http_get_json(f"{API_BASE}/assets?t=hdris")
    used: set[str] = set()
    manifest["hdri"] = {}
    out_dir = ASSETS_DIR / "hdri"
    out_dir.mkdir(parents=True, exist_ok=True)

    for filename, keywords, excludes in HDRI_SPECS:
        asset_id = pick_best_asset(catalog, keywords, excludes, used)
        if not asset_id:
            print(f"  [WARN] No matching HDRI found for {filename}")
            continue
        used.add(asset_id)
        print(f"  -> {filename}: selected '{asset_id}' ({catalog[asset_id].get('name', asset_id)})")
        files_json = http_get_json(f"{API_BASE}/files/{asset_id}")
        hdri_node = files_json.get("hdri", {})
        hdr_url = None
        picked_res = None
        for res in ("1k", "2k"):
            if res in hdri_node and "hdr" in hdri_node[res]:
                hdr_url = hdri_node[res]["hdr"]["url"]
                picked_res = res
                break
        if hdr_url:
            dest = out_dir / filename
            if http_download(hdr_url, dest):
                manifest["hdri"][filename] = {
                    "id": asset_id,
                    "name": catalog[asset_id].get("name", asset_id),
                    "res": picked_res,
                    "path": f"res://assets/hdri/{filename}",
                }
                print(f"     OK {filename} ({picked_res}, {dest.stat().st_size // 1024} KB)")


def pack_gltf_to_glb(gltf_path: Path, glb_path: Path) -> bool:
    """Packs a Poly Haven .gltf + external .bin + image textures into a self-contained .glb."""
    gltf = json.loads(gltf_path.read_text(encoding="utf-8"))
    base_dir = gltf_path.parent

    bin_chunks = bytearray()

    def append_aligned(raw: bytes) -> tuple[int, int]:
        while len(bin_chunks) % 4 != 0:
            bin_chunks.append(0)
        offset = len(bin_chunks)
        bin_chunks.extend(raw)
        return offset, len(raw)

    # 1. Embed buffers (typically 1 .bin file)
    buffers = gltf.get("buffers", [])
    if len(buffers) > 1:
        return False
    if buffers:
        buf_uri = buffers[0].get("uri")
        if buf_uri:
            buf_file = base_dir / buf_uri
            if not buf_file.exists():
                return False
            append_aligned(buf_file.read_bytes())
            del buffers[0]["uri"]

    buffer_views = gltf.setdefault("bufferViews", [])

    # 2. Embed external images into BIN buffer and point image -> bufferView
    for img in gltf.get("images", []):
        uri = img.get("uri")
        if not uri or uri.startswith("data:"):
            continue
        img_file = base_dir / uri
        if not img_file.exists():
            continue
        raw_img = img_file.read_bytes()
        offset, length = append_aligned(raw_img)
        bv_idx = len(buffer_views)
        buffer_views.append({
            "buffer": 0,
            "byteOffset": offset,
            "byteLength": length,
        })
        ext = img_file.suffix.lower()
        mime = "image/png" if ext == ".png" else ("image/webp" if ext == ".webp" else "image/jpeg")
        img["bufferView"] = bv_idx
        img["mimeType"] = mime
        del img["uri"]

    while len(bin_chunks) % 4 != 0:
        bin_chunks.append(0)
    if buffers:
        buffers[0]["byteLength"] = len(bin_chunks)

    json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    while len(json_bytes) % 4 != 0:
        json_bytes += b" "

    total_length = 12 + 8 + len(json_bytes) + 8 + len(bin_chunks)
    header = struct.pack("<III", 0x46546C67, 2, total_length)
    json_chunk = struct.pack("<II", len(json_bytes), 0x4E4F534A) + json_bytes
    bin_chunk = struct.pack("<II", len(bin_chunks), 0x004E4942) + bytes(bin_chunks)

    glb_path.parent.mkdir(parents=True, exist_ok=True)
    glb_path.write_bytes(header + json_chunk + bin_chunk)
    return True


def fetch_models(manifest: dict, only_missing: bool = False) -> None:
    print("\n=== [3/3] Fetching Poly Haven CC0 Nature 3D Models (.glb) ===")
    catalog = http_get_json(f"{API_BASE}/assets?t=models")
    used: set[str] = set()
    existing_models = manifest.get("models", {}) if only_missing else {}
    manifest["models"] = dict(existing_models)
    out_dir = ASSETS_DIR / "models" / "nature"
    out_dir.mkdir(parents=True, exist_ok=True)
    tmp_root = out_dir / "_tmp_gltf"

    for glb_name, keywords, excludes in MODEL_SPECS:
        if only_missing and (out_dir / glb_name).exists():
            print(f"  -> {glb_name}: already present, skipping")
            continue
        asset_id = PINNED_MODEL_IDS.get(glb_name) or pick_best_asset(catalog, keywords, excludes, used)
        if not asset_id:
            print(f"  [WARN] No matching model found for {glb_name}")
            continue
        used.add(asset_id)
        print(f"  -> {glb_name}: selected '{asset_id}' ({catalog[asset_id].get('name', asset_id)})")
        files_json = http_get_json(f"{API_BASE}/files/{asset_id}")
        gltf_node = files_json.get("gltf", {})
        picked = None
        picked_res = None
        for res in ("1k", "2k"):
            if res in gltf_node and "gltf" in gltf_node[res]:
                picked = gltf_node[res]["gltf"]
                picked_res = res
                break
        if not picked or "url" not in picked:
            print(f"  [WARN] No glTF package available for {asset_id}")
            continue

        work_dir = tmp_root / asset_id
        work_dir.mkdir(parents=True, exist_ok=True)
        gltf_file = work_dir / f"{asset_id}.gltf"
        if not http_download(picked["url"], gltf_file):
            continue

        include_map = picked.get("include", {})
        ok_all = True
        for rel_path, info in include_map.items():
            sub_url = info.get("url")
            if not sub_url:
                continue
            target = work_dir / rel_path
            if not http_download(sub_url, target):
                ok_all = False
                break

        if not ok_all:
            print(f"  [WARN] Incomplete glTF includes for {asset_id}")
            continue

        glb_dest = out_dir / glb_name
        if pack_gltf_to_glb(gltf_file, glb_dest):
            manifest["models"][glb_name] = {
                "id": asset_id,
                "name": catalog[asset_id].get("name", asset_id),
                "res": picked_res,
                "path": f"res://assets/models/nature/{glb_name}",
                "size_kb": glb_dest.stat().st_size // 1024,
            }
            print(f"     OK packed -> {glb_name} ({picked_res}, {glb_dest.stat().st_size // 1024} KB)")

    # Clean up temporary unpacked glTF files
    if tmp_root.exists():
        import shutil
        shutil.rmtree(tmp_root, ignore_errors=True)


def main() -> int:
    only_missing = "--only-missing" in sys.argv
    only_kind = ""
    for arg in sys.argv[1:]:
        if arg.startswith("--only="):
            only_kind = arg.split("=", 1)[1]
    manifest_path = ASSETS_DIR / "polyhaven_manifest.json"
    if (only_missing or only_kind) and manifest_path.exists():
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    else:
        manifest = {"source": "Poly Haven (CC0)", "textures": {}, "hdri": {}, "models": {}}
    if only_kind in ("", "textures"):
        try:
            fetch_textures(manifest, only_missing=only_missing)
        except Exception as exc:
            print(f"[ERROR] Textures fetch failed: {exc}")
    if only_kind in ("", "models"):
        try:
            fetch_models(manifest, only_missing=only_missing)
        except Exception as exc:
            print(f"[ERROR] Models fetch failed: {exc}")
    if not only_missing and not only_kind:
        try:
            fetch_hdris(manifest)
        except Exception as exc:
            print(f"[ERROR] HDRI fetch failed: {exc}")

    manifest_path.parent.mkdir(parents=True, exist_ok=True)
    manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"\nSaved manifest to {manifest_path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
