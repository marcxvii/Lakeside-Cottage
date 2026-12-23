"""Run inside UE Editor via Tools/mcp_py.py: import CC0 WAVs + create soft particle materials."""
import json
from pathlib import Path
import unreal

ROOT = Path("D:/Lakeside-Cottage/unreal-lakeside")
AUDIO_DIR = ROOT / "Assets" / "SourceCC0" / "audio"
DEST_AUDIO = "/Game/Audio"
DEST_MAT = "/Game/Materials"

manifest = json.loads((ROOT / "Assets" / "SourceCC0" / "audio_manifest.json").read_text(encoding="utf-8"))
loop_assets = {a["asset"] for a in manifest["assets"] if a["loop"]}

tools = unreal.AssetToolsHelpers.get_asset_tools()
tasks = []
for a in manifest["assets"]:
    t = unreal.AssetImportTask()
    t.filename = str(AUDIO_DIR / a["file"])
    t.destination_path = DEST_AUDIO
    t.destination_name = a["asset"]
    t.replace_existing = True
    t.automated = True
    t.save = False
    tasks.append(t)

tools.import_asset_tasks(tasks)

# Configure loop flag on imported SoundWaves
loop_ok = []
missing = []
for a in manifest["assets"]:
    name = a["asset"]
    obj_path = f"{DEST_AUDIO}/{name}.{name}"
    sw = unreal.load_asset(obj_path)
    if sw is None:
        missing.append(name)
        continue
    sw.set_editor_property("looping", name in loop_assets)
    loop_ok.append(name)

# Build soft particle materials from Gaussian alpha textures (shared builder script)
import runpy
runpy.run_path(str(Path(__file__).resolve().parent / "build_m5_particle_materials.py"))

# Save all imported sound waves
for name in loop_ok:
    unreal.EditorAssetLibrary.save_loaded_asset(unreal.load_asset(f"{DEST_AUDIO}/{name}.{name}"), False)

str({"imported": len(loop_ok), "missing": missing, "loop_count": len(loop_assets), "mats_built": True})
