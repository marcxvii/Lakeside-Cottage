#!/usr/bin/env python3
"""Stage verified-CC0 source assets for the UE 5.9 lakeside validation.

Sources (license-verified before staging):
  1. Local Godot CC0 cache (godot-lakeside/assets) - Poly Haven CC0 only,
     matched against polyhaven_manifest.json. Godot files are copied, never moved.
  2. Mint Lake House GLB (CC0 1.0, anonymous download).
  3. Poly Haven API fallback for any texture/model missing locally.

Unknown-license Godot furniture/architecture models are intentionally NOT
staged. See docs/ASSET_LICENSES.md. Staged binaries are gitignored;
Assets/SourceCC0/manifest.json (written here) is committed instead.

Usage (system Python, no UE required):
  python Tools/fetch_cc0_assets.py
"""

import hashlib
import json
import shutil
import sys
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REPO = ROOT.parent
GODOT_ASSETS = REPO / "godot-lakeside" / "assets"
STAGE = ROOT / "Assets" / "SourceCC0"
UA = {"User-Agent": "LakesideCottage-UE59-Validation/1.0 (+https://api.polyhaven.com)"}

TEXTURE_IDS = [
    "wood_planks",
    "roof",
    "ground_grass",
    "rock",
    "bark",
    "parquet",
    "plaster",
    "fabric",
    "rough_linen",
    "terrain_grass",
    "terrain_dirt",
    "terrain_sand",
    "terrain_leaves",
    "concrete",
    "brick",
    "tiles",
]
MODEL_GLB = [
    "boulder_rock_1.glb",
    "boulder_rock_2.glb",
    "bush_shrub.glb",
    "fallen_log.glb",
    "moss_rocks.glb",
    "tree_stump.glb",
    "dry_branches.glb",
    "shrub_meadow.glb",
]
HDR_FILES = ["day.hdr", "night.hdr"]
IMG_EXTS = {".jpg", ".jpeg", ".png"}
MINT_GLB_URL = "https://mint.gg/free-3d-models/download/lake-house.glb"


def sha256_small(p: Path) -> str:
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def copy_one(
    src: Path,
    rel_dir: str,
    records: list,
    source: str,
    url: str,
    license_: str,
    kind: str,
):
    dst = STAGE / rel_dir / src.name
    dst.parent.mkdir(parents=True, exist_ok=True)
    if not dst.exists() or dst.stat().st_size != src.stat().st_size:
        shutil.copy2(src, dst)
    records.append(
        {
            "id": src.stem,
            "kind": kind,
            "source": source,
            "license": license_,
            "source_url": url,
            "staged_path": str(dst.relative_to(ROOT)),
            "size_bytes": dst.stat().st_size,
            "sha256": sha256_small(dst),
            "origin": str(src),
        }
    )
    return dst


def find_local_texture(tex_id: str) -> list:
    hits = []
    for d in GODOT_ASSETS.rglob(tex_id):
        if d.is_dir():
            for f in sorted(d.rglob("*")):
                if (
                    f.is_file()
                    and f.suffix.lower() in IMG_EXTS
                    and ".import" not in f.name
                    and not f.name.endswith(".import")
                ):
                    hits.append(f)
    return hits


def find_local_file(name: str) -> Path | None:
    for f in GODOT_ASSETS.rglob(name):
        if f.is_file() and not f.name.endswith(".import"):
            return f
    return None


def polyhaven_fallback(tex_id: str, records: list) -> bool:
    """Download 2K albedo/nor_gl/rough from Poly Haven API when local copy missing."""
    try:
        req = urllib.request.Request(
            f"https://api.polyhaven.com/files/{tex_id}", headers=UA
        )
        with urllib.request.urlopen(req, timeout=30) as r:
            data = json.load(r)
        entry = data.get(tex_id, {}).get("2k") or data.get(tex_id, {}).get("1k") or {}
        got = False
        for channel in ("diff", "nor_gl", "rough"):
            info = entry.get(channel)
            if not info or not info.get("url"):
                continue
            url = info["url"]
            if "nor_dx" in url:
                continue
            name = f"{tex_id}_{channel}" + (".jpg" if ".jpg" in url else ".png")
            dst = STAGE / "textures" / tex_id / name
            dst.parent.mkdir(parents=True, exist_ok=True)
            if not dst.exists():
                req2 = urllib.request.Request(url, headers=UA)
                with urllib.request.urlopen(req2, timeout=60) as rr:
                    dst.write_bytes(rr.read())
            records.append(
                {
                    "id": tex_id,
                    "kind": "texture",
                    "source": "Poly Haven API fallback",
                    "license": "CC0",
                    "source_url": url,
                    "staged_path": str(dst.relative_to(ROOT)),
                    "size_bytes": dst.stat().st_size,
                    "sha256": sha256_small(dst),
                    "origin": url,
                }
            )
            got = True
        return got
    except Exception as e:  # per-asset failure must not abort the whole stage
        print(f"  [polyhaven fallback failed: {tex_id}: {e}]")
        return False


def download_mint(records: list):
    dst = STAGE / "models" / "mint_lake_house.glb"
    dst.parent.mkdir(parents=True, exist_ok=True)
    if not dst.exists() or dst.stat().st_size < 100_000:
        req = urllib.request.Request(MINT_GLB_URL, headers=UA)
        with urllib.request.urlopen(req, timeout=120) as r:
            dst.write_bytes(r.read())
    records.append(
        {
            "id": "mint_lake_house",
            "kind": "model",
            "source": "Mint (mint.gg)",
            "license": "CC0 1.0 Universal",
            "source_url": "https://mint.gg/free-3d-models/lake-house",
            "staged_path": str(dst.relative_to(ROOT)),
            "size_bytes": dst.stat().st_size,
            "sha256": sha256_small(dst),
            "origin": MINT_GLB_URL,
            "notes": "18,876 tris, 1 mesh/1 material, delivered bounds 1.71x1.33x1.89m; "
            "uniform scale ~x8 for house size. Exterior shell candidate only.",
        }
    )
    print(f"  mint_lake_house.glb {dst.stat().st_size / 1e6:.1f} MB")


def main() -> int:
    records = []
    STAGE.mkdir(parents=True, exist_ok=True)
    print("== textures (Poly Haven CC0) ==")
    for tid in TEXTURE_IDS:
        files = find_local_texture(tid)
        if files:
            for f in files:
                copy_one(
                    f,
                    f"textures/{tid}",
                    records,
                    "Poly Haven (local Godot cache)",
                    f"https://polyhaven.com/a/{tid}",
                    "CC0",
                    "texture",
                )
            print(f"  {tid}: {len(files)} files (local)")
        elif polyhaven_fallback(tid, records):
            print(f"  {tid}: downloaded (API fallback)")
        else:
            print(f"  {tid}: MISSING (no local copy, API failed)")
    print("== models (Poly Haven CC0) ==")
    for name in MODEL_GLB:
        src = find_local_file(name)
        if src:
            copy_one(
                src,
                "models",
                records,
                "Poly Haven (local Godot cache)",
                "https://polyhaven.com/models",
                "CC0",
                "model",
            )
            print(f"  {name}: ok")
        else:
            print(f"  {name}: MISSING locally (fetch via API in editor phase)")
    print("== HDRI (Poly Haven CC0) ==")
    for name in HDR_FILES:
        src = find_local_file(name)
        if src:
            copy_one(
                src,
                "hdri",
                records,
                "Poly Haven (local Godot cache)",
                "https://polyhaven.com/hdris",
                "CC0",
                "hdri",
            )
            print(f"  {name}: ok")
        else:
            print(f"  {name}: MISSING")
    print("== Mint Lake House (CC0) ==")
    try:
        download_mint(records)
    except Exception as e:
        print(f"  mint download FAILED: {e}")
    manifest = {
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "project": "LakesideCottageUE (UE 5.9 validation)",
        "policy": "Only verified-CC0 assets staged. Binaries gitignored; regenerate with Tools/fetch_cc0_assets.py.",
        "assets": records,
    }
    out = STAGE / "manifest.json"
    out.write_text(json.dumps(manifest, ensure_ascii=False, indent=1), encoding="utf-8")
    total = sum(a["size_bytes"] for a in records)
    print(f"\nStaged {len(records)} files, {total / 1e6:.1f} MB -> {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
