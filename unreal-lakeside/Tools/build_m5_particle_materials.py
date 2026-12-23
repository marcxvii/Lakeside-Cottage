"""Build soft Gaussian particle textures and M5 particle materials.

Runs inside UE 5.9 (via `python Tools/mcp_py.py Tools/build_m5_particle_materials.py`):
  - Generates 128x128 RGBA Gaussian alpha PNGs into Assets/SourceCC0/soft_textures/
  - Imports them as /Game/Materials/M5/T_M5_SoftPuff and T_M5_SoftGlow
  - Rebuilds /Game/Materials/M_M5_PuffSoft (translucent) and M_M5_GlowAdd (additive)
    using TextureSample alpha * PerInstanceCustomData(0) for opacity and
    Tint vector parameter * PerInstanceCustomData(1) for emissive color.
  - Sets used_with_instanced_static_meshes=True so ISM never falls back to default checkerboard.
"""
from pathlib import Path
import math
import struct
import zlib

import unreal


def write_soft_png(path: Path, exponent_or_sigma: float, lobe_variation: bool):
    """Pure-Python PNG writer (no numpy/PIL needed inside UE's embedded Python)."""
    n = 128
    cx = cy = (n - 1) / 2.0
    rows = []
    for y in range(n):
        row = bytearray([0])  # filter type 0
        dy = (y - cy) / (n / 2.0)
        for x in range(n):
            dx = (x - cx) / (n / 2.0)
            r2 = dx * dx + dy * dy
            if lobe_variation:
                ang = math.atan2(dy, dx)
                lobe = 1.0 + 0.12 * math.sin(ang * 3.0) + 0.08 * math.cos(ang * 5.0)
                r_eff = math.sqrt(r2) / lobe
                alpha = max(0.0, 1.0 - r_eff) ** exponent_or_sigma
            else:
                alpha = math.exp(-r2 * exponent_or_sigma)
            a = int(max(0.0, min(1.0, alpha)) * 255)
            row.extend((255, 255, 255, a))
        rows.append(bytes(row))
    raw = b"".join(rows)

    def chunk(tag, data):
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    ihdr = struct.pack(">IIBBBBB", n, n, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(png)


SRC = Path(unreal.Paths.convert_relative_path_to_full(unreal.Paths.project_dir())) / "Assets" / "SourceCC0" / "soft_textures"
write_soft_png(SRC / "T_M5_SoftPuff.png", 2.2, True)
write_soft_png(SRC / "T_M5_SoftGlow.png", 6.0, False)

DEST_TEX = "/Game/Materials/M5"
DEST_MAT = "/Game/Materials"
tools = unreal.AssetToolsHelpers.get_asset_tools()
mel = unreal.MaterialEditingLibrary

for name in ("T_M5_SoftPuff", "T_M5_SoftGlow"):
    t = unreal.AssetImportTask()
    t.filename = str(SRC / f"{name}.png")
    t.destination_path = DEST_TEX
    t.destination_name = name
    t.replace_existing = True
    t.automated = True
    t.save = True
    tools.import_asset_tasks([t])

puff_tex = unreal.load_asset(f"{DEST_TEX}/T_M5_SoftPuff.T_M5_SoftPuff")
glow_tex = unreal.load_asset(f"{DEST_TEX}/T_M5_SoftGlow.T_M5_SoftGlow")
assert puff_tex and glow_tex, "Soft particle textures failed to import"


def make_mat(name, tex, additive):
    mp = f"{DEST_MAT}/{name}"
    mat = unreal.load_asset(f"{mp}.{name}")
    if mat is None:
        mat = tools.create_asset(name, DEST_MAT, unreal.Material, unreal.MaterialFactoryNew())
    mat.set_editor_property("blend_mode", unreal.BlendMode.BLEND_ADDITIVE if additive else unreal.BlendMode.BLEND_TRANSLUCENT)
    mat.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_UNLIT)
    mat.set_editor_property("two_sided", True)
    mat.set_editor_property("used_with_instanced_static_meshes", True)
    mat.set_editor_property("used_with_mesh_particles", True)
    mel.delete_all_material_expressions(mat)

    tc = mel.create_material_expression(mat, unreal.MaterialExpressionTextureCoordinate, -900, 0)
    ts = mel.create_material_expression(mat, unreal.MaterialExpressionTextureSample, -680, 0)
    ts.set_editor_property("texture", tex)
    mel.connect_material_expressions(tc, "", ts, "UVs")

    cd_op = mel.create_material_expression(mat, unreal.MaterialExpressionPerInstanceCustomData, -680, 260)
    cd_op.set_editor_property("data_index", 0)
    cd_op.set_editor_property("const_default_value", 0.5)

    op_mul = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -360, 160)
    mel.connect_material_expressions(ts, "A", op_mul, "A")
    mel.connect_material_expressions(cd_op, "", op_mul, "B")

    tint = mel.create_material_expression(mat, unreal.MaterialExpressionVectorParameter, -680, -260)
    tint.set_editor_property("parameter_name", "Tint")
    tint.set_editor_property("default_value", unreal.LinearColor(1.0, 1.0, 1.0, 1.0))

    cd_glow = mel.create_material_expression(mat, unreal.MaterialExpressionPerInstanceCustomData, -680, -440)
    cd_glow.set_editor_property("data_index", 1)
    cd_glow.set_editor_property("const_default_value", 1.0)

    col_mul = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -360, -280)
    mel.connect_material_expressions(tint, "", col_mul, "A")
    mel.connect_material_expressions(cd_glow, "", col_mul, "B")

    mel.connect_material_property(op_mul, "", unreal.MaterialProperty.MP_OPACITY)
    mel.connect_material_property(col_mul, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)
    mel.recompile_material(mat)
    unreal.EditorAssetLibrary.save_loaded_asset(mat, False)
    return mat.get_path_name()


_last_result = [make_mat("M_M5_PuffSoft", puff_tex, False), make_mat("M_M5_GlowAdd", glow_tex, True)]
str({"materials": _last_result, "tex_dir": str(SRC)})
