"""Prepare the three Fab downloads with Python, then run this file via UE Python.

Input is the signed-in user's local Fab GLB cache. No assets go into Git.
The roller is Paint Roller by dimension Dazzle, CC BY 4.0 (see docs/FAB_TOOLS.md).
"""
import json
import os
import struct
from pathlib import Path

TOOLS = {
    "Hammer": ("4a44667e-574f-4cd9-bd56-d3834eb89733", "claw_hammer_low_poly.glb"),
    "Roller": ("c10588cc-4a23-4994-9eb6-4b9641b63d33", "fbx.glb"),
    "Mop": ("4204bb19-44ef-459b-a3f1-94600773400c", "pair_of_mops.glb"),
}
PROJECT = Path(__file__).resolve().parents[1]


def prepare(name, listing, filename):
    source = Path(os.environ["TEMP"], "FabLibrary", listing, filename)
    data = source.read_bytes()
    assert data[:4] == b"glTF" and data[16:20] == b"JSON"
    end = 20 + struct.unpack_from("<I", data, 12)[0]
    scene = json.loads(data[20:end])
    if name == "Mop":
        # The clean mop's pad and shaft share a pivot. Omit the dirty duplicate.
        assert scene["nodes"][2]["children"] == [3, 5, 7, 9]
        scene["nodes"][2]["children"] = [3, 5]
        scene["meshes"] = scene["meshes"][:2]
        scene["nodes"] = scene["nodes"][:7]
    for mesh in scene["meshes"]:
        for primitive in mesh["primitives"]:
            for uv in ("TEXCOORD_1", "TEXCOORD_2", "TEXCOORD_3"):
                primitive["attributes"].pop(uv, None)
    raw = json.dumps(scene).encode()
    raw += b" " * (-len(raw) % 4)
    size = 20 + len(raw) + len(data) - end
    output = PROJECT / "Saved" / (name + ".glb")
    output.parent.mkdir(exist_ok=True)
    output.write_bytes(data[:8] + struct.pack("<II", size, len(raw)) + b"JSON" + raw + data[end:])


def install(ue, name):
    task = ue.AssetImportTask()
    task.filename = str(PROJECT / "Saved" / (name + ".glb"))
    task.destination_path = "/Game/Fab/LakeTools/" + name
    task.automated = True
    task.save = True
    ue.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
    meshes = [obj for obj in task.get_objects() if isinstance(obj, ue.StaticMesh)]
    assert {m.get_name() for m in meshes} == ({"Object_4", "Object_6"} if name == "Mop" else {name})
    for mesh in meshes:
        assert mesh.get_num_triangles(0) > 0, mesh.get_path_name()
        ue.log(mesh.get_path_name())


if __name__ == "__main__":
    try:
        import unreal
    except ImportError:
        for tool, spec in TOOLS.items():
            prepare(tool, *spec)
    else:
        assert Path(unreal.Paths.convert_relative_path_to_full(unreal.Paths.project_dir())).resolve() == PROJECT
        for tool in TOOLS:
            install(unreal, tool)
