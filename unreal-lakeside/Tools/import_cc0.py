#!/usr/bin/env python3
"""Import CC0 GLB models + PBR texture sets into the UE project (editor Python).

Run inside the running editor via MCP execute_python:
    exec(open(r"D:/Lakeside-Cottage/unreal-lakeside/Tools/import_cc0.py", encoding="utf-8").read())

Idempotent: replace_existing=True. Each texture set goes to its own folder so
same-named files (albedo.jpg etc.) never collide. Sets `result` = bounds dict.
Texture color space / compression rely on importer defaults (normal maps are
wired as SAMPLERTYPE_NORMAL in materials; verified visually in captures).
Missing source files or empty import results raise instead of passing silently.
"""

import os

import unreal

SRC = "D:/Lakeside-Cottage/unreal-lakeside/Assets/SourceCC0"
MODELS = [
    "mint_lake_house",
    "boulder_rock_1",
    "boulder_rock_2",
    "bush_shrub",
    "fallen_log",
    "moss_rocks",
    "tree_stump",
    "shrub_meadow",
    "dry_branches",
]
TEXTURE_SETS = ["terrain_grass", "wood_planks", "rock", "parquet"]
TEXTURE_FILES = ["albedo.jpg", "nor_gl.jpg", "rough.jpg"]


def imp(fp, dest):
    if not os.path.exists(fp):
        raise FileNotFoundError(
            f"source missing: {fp} (run Tools/fetch_cc0_assets.py first)"
        )
    t = unreal.AssetImportTask()
    t.set_editor_property("filename", fp)
    t.set_editor_property("destination_path", dest)
    t.set_editor_property("automated", True)
    t.set_editor_property("save", True)
    t.set_editor_property("replace_existing", True)
    try:
        t.set_editor_property("factory", None)
    except Exception:
        pass
    unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([t])
    got = [str(p) for p in t.get_editor_property("imported_object_paths")]
    if not got:
        raise RuntimeError(f"import produced no assets for {fp} -> {dest}")
    return got


result = {"models": {}, "textures": {}}
for name in MODELS:
    paths = imp(f"{SRC}/models/{name}.glb", "/Game/CC0Import/models")
    mesh_path = f"/Game/CC0Import/models/{name}/StaticMeshes/{name}.{name}"
    mesh = unreal.load_asset(mesh_path)
    entry = {"mesh": mesh_path if mesh else None, "imported": paths}
    if mesh:
        bb = mesh.get_bounding_box()
        entry["min"] = [round(bb.min.x, 1), round(bb.min.y, 1), round(bb.min.z, 1)]
        entry["max"] = [round(bb.max.x, 1), round(bb.max.y, 1), round(bb.max.z, 1)]
    result["models"][name] = entry
for s in TEXTURE_SETS:
    got = []
    for f in TEXTURE_FILES:
        got += imp(f"{SRC}/textures/{s}/{f}", f"/Game/CC0Import/tex_{s}")
    result["textures"][s] = got
