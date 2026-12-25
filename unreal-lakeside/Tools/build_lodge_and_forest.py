#!/usr/bin/env python3
"""Rebuild Lakeside_Main with:
1. Spacious 100.8 m² (12.0m x 8.4m) Modern Nordic Timber & Stone Lakeside Lodge
   (Living Room w/ stone fireplace + panoramic lake glass, Dining Room, Kitchen w/ island,
    Bedroom suite w/ slatted headboard & forest corner window, Study / PC Room w/ dual monitors)
2. Grounded wrap-around timber deck at Z=36cm with TWO wide 18cm-rise step flights
   (effortless walk-up, zero jumping, zero clipping wheels!)
3. Lush, towering coastal pine forest (1,767 trees + 1,500 grass + 850 ferns + 460 shrubs
   + rocks/logs/reeds) with dead bare stick trees automatically filtered out
4. Sparkling crescent ocean bay & wooden coastal arrival jetty directly behind the Cessna 172
5. Crisp PBR materials using verified Poly Haven CC0 textures (OpenGL nor_gl normals only)
   + TidewatchLite boardwalk & architectural glass
6. M0 C++ interactables re-wired cleanly (Door_Front, Door_Back, Switch_Interior,
   Switch_Porch, Seat_TerraceBench)

Run inside UE 5.9 Editor (via MCP execute_python):
    exec(open(r"D:/Lakeside-Cottage/unreal-lakeside/Tools/build_lodge_and_forest.py", encoding="utf-8").read())

Prerequisite:
    python unreal-lakeside/Tools/generate_island_terrain.py
"""

from __future__ import annotations

import json
import math
import random
from pathlib import Path

import unreal

PROJ_DIR = unreal.Paths.convert_relative_path_to_full(
    unreal.Paths.project_dir()
).replace("\\", "/")
assert "unreal-lakeside" in PROJ_DIR, f"Wrong project dir: {PROJ_DIR}"

META_PATH = Path(PROJ_DIR) / "Saved" / "M1Island" / "island_meta.json"
OBJ_PATH = Path(PROJ_DIR) / "Saved" / "M1Island" / "SM_IslandTerrain.obj"
CC0_TEX_DIR = Path(PROJ_DIR) / "Assets" / "SourceCC0" / "textures"
if not META_PATH.exists() or not OBJ_PATH.exists():
    raise RuntimeError(
        "Missing M1Island terrain artifacts. Run Tools/generate_island_terrain.py first."
    )

META = json.loads(META_PATH.read_text(encoding="utf-8"))
WATER_Z = float(META["water_z"])

eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
mel = unreal.MaterialEditingLibrary
eal = unreal.EditorAssetLibrary

# House floor constants (cm) — Z = 0 is flat terrain clearing
FLOOR_Z = 36.0
WALL_T = 20.0
INT_WALL_T = 14.0
X_WEST = -420.0
X_EAST = 420.0
Y_SOUTH = -600.0
Y_NORTH = 600.0
H_WEST = 340.0  # Top at Z=376
H_EAST = 320.0  # Top at Z=356
RIDGE_X = -40.0
RIDGE_Z = 516.0  # 4.8m dramatic vaulted ceiling!

# Wave 1 Turbo content (2026-12-25). Mirrors Tools/expand_wave1_content.py,
# which is the idempotent in-place editor for an already-built map; keep the
# parameters in sync so a full rebuild reproduces the same content.
W1_TRAIL_POINTS = [
    (700.0, 560.0),
    (1250.0, 760.0),
    (1950.0, 1060.0),
    (2750.0, 1360.0),
    (3550.0, 1510.0),
    (4350.0, 1420.0),
    (4700.0, 1100.0),
    (4850.0, 760.0),
    (4900.0, 690.0),
]
W1_PLATFORM_CENTER = (5900.0, 1300.0)
W1_PLATFORM_SIZE_X = 700.0
W1_PLATFORM_SIZE_Y = 1000.0
W1_MINT_POS = (4600.0, 3800.0)
W1_VIEW_WEDGE_RANGE = 8200.0

# Wave 2 Turbo content (2026-12-25). Mirrors Tools/expand_wave2_content.py,
# which is the idempotent in-place editor for an already-built map; keep the
# parameters in sync so a full rebuild reproduces the same content. The
# Wave 1 mint clearing at W1_MINT_POS now hosts LakeHouse2.
W2_HOUSE_POS = (4600.0, 3800.0)
W2_NORTH_TRAIL_POINTS = [
    (5900.0, 1800.0),
    (5900.0, 2100.0),
    (5750.0, 2650.0),
    (5450.0, 3150.0),
    (5100.0, 3400.0),
    (4820.0, 3320.0),
    (4750.0, 3380.0),
    (5150.0, 3600.0),
    (5250.0, 4150.0),
    (5100.0, 4750.0),
    (4700.0, 5300.0),
    (4200.0, 5750.0),
    (3650.0, 6150.0),
    (3050.0, 6500.0),
    (2400.0, 6750.0),
    (1700.0, 6950.0),
    (1050.0, 7050.0),
]
W2_REST_TERRACE_POS = (1050.0, 7050.0)

# Wave 3 Turbo content (2026-12-25). Mirrors Tools/expand_wave3_content.py,
# which is the idempotent in-place editor for an already-built map; keep the
# parameters in sync so a full rebuild reproduces the same content.
W3_HOUSE_POS = (4600.0, 3800.0)
W3_NW_TRAIL_POINTS = [
    (1050.0, 7050.0),
    (500.0, 7000.0),
    (0.0, 6900.0),
    (-700.0, 6750.0),
    (-1400.0, 6550.0),
    (-2000.0, 6400.0),
    (-2600.0, 6200.0),
]
W3_EAST_TRAIL_POINTS = [
    (-2600.0, 6200.0),
    (-1800.0, 5600.0),
    (-1000.0, 4800.0),
    (-400.0, 3800.0),
    (0.0, 2800.0),
    (-200.0, 1500.0),
    (0.0, 0.0),
]
W3_TRAIL_SAMPLE_STEP = 150.0
W3_TREAD_MAX_GRADE = 0.095
W3_WATERDECK_POS = (-450.0, 6400.0)
W3_WATERDECK_YAW = 0.0
W3_SHED_POS = (-2600.0, 6200.0)
W3_LODGE_POS = (0.0, 0.0)
W3_REST_TERRACE_POS = (1050.0, 7050.0)
W3_WARM_2700 = (255, 176, 96)
W3_WARM_3000 = (255, 204, 148)
W3_WARM_2100 = (255, 142, 68)
W3_LIGHT_CONTRACT = (
    ("LakeHouse2_LightRect", 0.8, W3_WARM_2700),
    ("LakeHouse2_LightPendant", 0.0, W3_WARM_3000),
    ("LakeHouse2_LightFire", 1.5, W3_WARM_2100),
    ("LakeHouse2_DeckLight_0", 0.0, W3_WARM_2700),
    ("LakeHouse2_DeckLight_1", 0.0, W3_WARM_2700),
    ("LakeHouse2_LightReading", 8.0, W3_WARM_3000),
)
W3_FURNITURE = {
    "sofa": "/Game/CC0Import/furniture/sofa_03/sofa_03_1k/StaticMeshes/sofa_03_1k.sofa_03_1k",
    "lounge": "/Game/CC0Import/furniture/mid_century_lounge_chair/mid_century_lounge_chair_1k/StaticMeshes/mid_century_lounge_chair_1k.mid_century_lounge_chair_1k",
    "coffee": "/Game/CC0Import/furniture/modern_coffee_table_01/modern_coffee_table_01_1k/StaticMeshes/modern_coffee_table_01_1k.modern_coffee_table_01_1k",
    "dchair": "/Game/CC0Import/furniture/dining_chair_02/dining_chair_02_1k/StaticMeshes/dining_chair_02_1k.dining_chair_02_1k",
    "logpile": "/Game/Modular_Rural_Cabin/Meshes/Props/Log_Pile_2.Log_Pile_2",
}


def _w1_dist_to_polyline(x, y, pts):
    best = 1e18
    for i in range(len(pts) - 1):
        ax, ay = pts[i]
        bx, by = pts[i + 1]
        vx, vy = bx - ax, by - ay
        len2 = vx * vx + vy * vy
        t = (
            0.0
            if len2 < 1e-6
            else max(0.0, min(1.0, ((x - ax) * vx + (y - ay) * vy) / len2))
        )
        best = min(best, math.hypot(x - (ax + vx * t), y - (ay + vy * t)))
    return best


def _w2_dist_to_segment(x, y, ax, ay, bx, by):
    vx, vy = bx - ax, by - ay
    len2 = vx * vx + vy * vy
    tt = (
        0.0
        if len2 < 1e-6
        else max(0.0, min(1.0, ((x - ax) * vx + (y - ay) * vy) / len2))
    )
    return math.hypot(x - (ax + vx * tt), y - (ay + vy * tt))


def _w2_in_rest_view_zone(x, y):
    if x >= W2_REST_TERRACE_POS[0]:
        return False
    return (
        _w2_dist_to_segment(
            x, y, W2_REST_TERRACE_POS[0], W2_REST_TERRACE_POS[1], -2600.0, 6200.0
        )
        < 430.0
    )


def _wave1_clear_zone(x, y):
    """Keep pines out of the Wave 1 trail corridor, overlook and mint clearing."""
    if _w1_dist_to_polyline(x, y, W1_TRAIL_POINTS) < 175.0:
        return True
    if _w1_dist_to_polyline(x, y, W2_NORTH_TRAIL_POINTS) < 175.0:
        return True
    if math.hypot(x - W2_REST_TERRACE_POS[0], y - W2_REST_TERRACE_POS[1]) < 380.0:
        return True
    cx, cy = W1_PLATFORM_CENTER
    if (
        abs(x - cx) < W1_PLATFORM_SIZE_X / 2.0 + 260.0
        and abs(y - cy) < W1_PLATFORM_SIZE_Y / 2.0 + 260.0
    ):
        return True
    hx2, hy2 = W2_HOUSE_POS
    if hx2 - 850.0 < x < hx2 + 480.0 and hy2 - 580.0 < y < hy2 + 580.0:
        return True
    if _w2_in_rest_view_zone(x, y):
        return True
    dx, dy = x - cx, y - cy
    dist = math.hypot(dx, dy)
    if 0.0 < dist < W1_VIEW_WEDGE_RANGE:
        wx, wy = -4000.0 - cx, 2900.0 - cy
        cosang = (dx * wx + dy * wy) / (dist * math.hypot(wx, wy))
        if cosang > math.cos(math.radians(26.0)):
            return True
    return False


def log(msg: str):
    unreal.log(f"[LodgeRebuild] {msg}")


def look_at(frm: unreal.Vector, to: unreal.Vector) -> unreal.Rotator:
    return unreal.MathLibrary.find_look_at_rotation(frm, to)


def roof_z_at(x: float) -> float:
    """Exact gable roof soffit/ceiling Z at world X."""
    if x <= RIDGE_X:
        t = (x - X_WEST) / (RIDGE_X - X_WEST)
        return (FLOOR_Z + H_WEST) + t * (RIDGE_Z - (FLOOR_Z + H_WEST))
    t = (x - RIDGE_X) / (X_EAST - RIDGE_X)
    return RIDGE_Z + t * ((FLOOR_Z + H_EAST) - RIDGE_Z)


def ensure_folder(path: str):
    if not eal.does_directory_exist(path):
        eal.make_directory(path)


def new_or_replace_mat(name: str, folder: str = "/Game/Materials"):
    ensure_folder(folder)
    path = f"{folder}/{name}"
    mat = unreal.load_asset(path)
    if mat is not None:
        mel.delete_all_material_expressions(mat)
        return mat, path
    tools = unreal.AssetToolsHelpers.get_asset_tools()
    mat = tools.create_asset(name, folder, unreal.Material, unreal.MaterialFactoryNew())
    if mat is None:
        mat = unreal.load_asset(path)
    if mat is None:
        raise RuntimeError(f"Failed to create or load material {path}")
    return mat, path


def import_cc0_tex_set(tex_id: str):
    """Import albedo, nor_gl, rough (if not already in /Game/CC0Import/tex_<id>)."""
    dst_folder = f"/Game/CC0Import/tex_{tex_id}"
    ensure_folder(dst_folder)
    src_dir = CC0_TEX_DIR / tex_id
    mapping = {
        "albedo": ("albedo.jpg", "Diffuse.jpg"),
        "nor_gl": ("nor_gl.jpg", "nor_gl.png"),
        "rough": ("rough.jpg", "Rough.jpg"),
    }
    imported = {}
    for stem, candidates in mapping.items():
        asset_path = f"{dst_folder}/{stem}"
        existing = unreal.load_asset(asset_path)
        if existing is not None:
            imported[stem] = existing
            continue
        src_file = None
        for cname in candidates:
            p = src_dir / cname
            if p.exists():
                src_file = p
                break
        if not src_file:
            continue
        task = unreal.AssetImportTask()
        task.filename = str(src_file)
        task.destination_path = dst_folder
        task.destination_name = stem
        task.automated = True
        task.replace_existing = True
        task.save = True
        unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
        tex = unreal.load_asset(asset_path)
        if tex:
            if stem == "nor_gl":
                tex.set_editor_property(
                    "compression_settings",
                    unreal.TextureCompressionSettings.TC_NORMALMAP,
                )
                tex.set_editor_property("srgb", False)
            elif stem == "rough":
                tex.set_editor_property("srgb", False)
            eal.save_asset(asset_path)
            imported[stem] = tex
    return imported


def tex_cc0(set_name: str, stem: str):
    return unreal.load_asset(f"/Game/CC0Import/tex_{set_name}/{stem}.{stem}")


def make_world_pbr_mat(
    name: str,
    tex_set: str,
    uv_scale: float,
    tint: tuple,
    rough_val: float,
    normal_strength: float = 0.75,
    metallic_val: float = 0.0,
    two_sided: bool = False,
):
    """Build crisp world-position triplanar-ish UV PBR material (zero stretched cubes!)."""
    mat, path = new_or_replace_mat(name)
    wpos = mel.create_material_expression(
        mat, unreal.MaterialExpressionWorldPosition, -1100, -100
    )
    mask_xy = mel.create_material_expression(
        mat, unreal.MaterialExpressionComponentMask, -920, -180
    )
    mask_xy.set_editor_property("r", True)
    mask_xy.set_editor_property("g", True)
    mask_xy.set_editor_property("b", False)
    mel.connect_material_expressions(wpos, "", mask_xy, "")

    mask_z = mel.create_material_expression(
        mat, unreal.MaterialExpressionComponentMask, -920, -60
    )
    mask_z.set_editor_property("r", False)
    mask_z.set_editor_property("g", False)
    mask_z.set_editor_property("b", True)
    mel.connect_material_expressions(wpos, "", mask_z, "")

    # Simple XY + Z bias avoids vertical-face stretching on walls/chimneys!
    wnrm = mel.create_material_expression(
        mat, unreal.MaterialExpressionVertexNormalWS, -1100, 120
    )
    nz = mel.create_material_expression(
        mat, unreal.MaterialExpressionComponentMask, -920, 120
    )
    nz.set_editor_property("r", False)
    nz.set_editor_property("g", False)
    nz.set_editor_property("b", True)
    mel.connect_material_expressions(wnrm, "", nz, "")
    nz_abs = mel.create_material_expression(
        mat, unreal.MaterialExpressionAbs, -800, 120
    )
    mel.connect_material_expressions(nz, "", nz_abs, "")

    nx = mel.create_material_expression(
        mat, unreal.MaterialExpressionComponentMask, -920, 220
    )
    nx.set_editor_property("r", True)
    nx.set_editor_property("g", False)
    nx.set_editor_property("b", False)
    mel.connect_material_expressions(wnrm, "", nx, "")
    nx_abs = mel.create_material_expression(
        mat, unreal.MaterialExpressionAbs, -800, 220
    )
    mel.connect_material_expressions(nx, "", nx_abs, "")

    # Horizontal projection (X, Y) vs wall projection (X+Y, Z)
    px = mel.create_material_expression(
        mat, unreal.MaterialExpressionComponentMask, -920, -300
    )
    px.set_editor_property("r", True)
    px.set_editor_property("g", False)
    px.set_editor_property("b", False)
    mel.connect_material_expressions(wpos, "", px, "")
    py = mel.create_material_expression(
        mat, unreal.MaterialExpressionComponentMask, -920, -240
    )
    py.set_editor_property("r", False)
    py.set_editor_property("g", True)
    py.set_editor_property("b", False)
    mel.connect_material_expressions(wpos, "", py, "")
    px_py = mel.create_material_expression(
        mat, unreal.MaterialExpressionAdd, -760, -270
    )
    mel.connect_material_expressions(px, "", px_py, "A")
    mel.connect_material_expressions(py, "", px_py, "B")
    uv_wall = mel.create_material_expression(
        mat, unreal.MaterialExpressionAppendVector, -620, -220
    )
    mel.connect_material_expressions(px_py, "", uv_wall, "A")
    mel.connect_material_expressions(mask_z, "", uv_wall, "B")

    is_horiz = mel.create_material_expression(
        mat, unreal.MaterialExpressionSaturate, -660, 120
    )
    sub_h = mel.create_material_expression(
        mat, unreal.MaterialExpressionSubtract, -740, 120
    )
    c_half = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, -800, 320
    )
    c_half.set_editor_property("r", 0.5)
    mel.connect_material_expressions(nz_abs, "", sub_h, "A")
    mel.connect_material_expressions(c_half, "", sub_h, "B")
    mul_sharp = mel.create_material_expression(
        mat, unreal.MaterialExpressionMultiply, -700, 220
    )
    c_sharp = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, -780, 400
    )
    c_sharp.set_editor_property("r", 10.0)
    mel.connect_material_expressions(sub_h, "", mul_sharp, "A")
    mel.connect_material_expressions(c_sharp, "", mul_sharp, "B")
    mel.connect_material_expressions(mul_sharp, "", is_horiz, "")

    uv_raw = mel.create_material_expression(
        mat, unreal.MaterialExpressionLinearInterpolate, -480, -160
    )
    mel.connect_material_expressions(uv_wall, "", uv_raw, "A")
    mel.connect_material_expressions(mask_xy, "", uv_raw, "B")
    mel.connect_material_expressions(is_horiz, "", uv_raw, "Alpha")

    sc = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, -480, -20
    )
    sc.set_editor_property("r", uv_scale)
    uv = mel.create_material_expression(
        mat, unreal.MaterialExpressionMultiply, -340, -120
    )
    mel.connect_material_expressions(uv_raw, "", uv, "A")
    mel.connect_material_expressions(sc, "", uv, "B")

    t_alb = tex_cc0(tex_set, "albedo")
    t_nor = tex_cc0(tex_set, "nor_gl")

    if t_alb:
        s_alb = mel.create_material_expression(
            mat, unreal.MaterialExpressionTextureSample, -180, -260
        )
        s_alb.set_editor_property("texture", t_alb)
        mel.connect_material_expressions(uv, "", s_alb, "UVs")
        c_tint = mel.create_material_expression(
            mat, unreal.MaterialExpressionConstant3Vector, -180, -60
        )
        c_tint.set_editor_property(
            "constant", unreal.LinearColor(tint[0], tint[1], tint[2], 1.0)
        )
        mul_c = mel.create_material_expression(
            mat, unreal.MaterialExpressionMultiply, 40, -180
        )
        mel.connect_material_expressions(s_alb, "RGB", mul_c, "A")
        mel.connect_material_expressions(c_tint, "", mul_c, "B")
        mel.connect_material_property(mul_c, "", unreal.MaterialProperty.MP_BASE_COLOR)
    else:
        c_tint = mel.create_material_expression(
            mat, unreal.MaterialExpressionConstant3Vector, -120, -180
        )
        c_tint.set_editor_property(
            "constant", unreal.LinearColor(tint[0], tint[1], tint[2], 1.0)
        )
        mel.connect_material_property(c_tint, "", unreal.MaterialProperty.MP_BASE_COLOR)

    if t_nor:
        s_nor = mel.create_material_expression(
            mat, unreal.MaterialExpressionTextureSample, -180, 120
        )
        s_nor.set_editor_property("texture", t_nor)
        s_nor.set_editor_property(
            "sampler_type", unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL
        )
        mel.connect_material_expressions(uv, "", s_nor, "UVs")
        if normal_strength < 0.99:
            flat_n = mel.create_material_expression(
                mat, unreal.MaterialExpressionConstant3Vector, -180, 320
            )
            flat_n.set_editor_property(
                "constant", unreal.LinearColor(0.0, 0.0, 1.0, 1.0)
            )
            n_lerp = mel.create_material_expression(
                mat, unreal.MaterialExpressionLinearInterpolate, 40, 180
            )
            c_ns = mel.create_material_expression(
                mat, unreal.MaterialExpressionConstant, -80, 360
            )
            c_ns.set_editor_property("r", normal_strength)
            mel.connect_material_expressions(flat_n, "", n_lerp, "A")
            mel.connect_material_expressions(s_nor, "", n_lerp, "B")
            mel.connect_material_expressions(c_ns, "", n_lerp, "Alpha")
            mel.connect_material_property(n_lerp, "", unreal.MaterialProperty.MP_NORMAL)
        else:
            mel.connect_material_property(s_nor, "", unreal.MaterialProperty.MP_NORMAL)

    c_rgh = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, 40, 340
    )
    c_rgh.set_editor_property("r", rough_val)
    mel.connect_material_property(c_rgh, "", unreal.MaterialProperty.MP_ROUGHNESS)

    if metallic_val > 0.0:
        c_met = mel.create_material_expression(
            mat, unreal.MaterialExpressionConstant, 40, 420
        )
        c_met.set_editor_property("r", metallic_val)
        mel.connect_material_property(c_met, "", unreal.MaterialProperty.MP_METALLIC)

    mat.set_editor_property("two_sided", two_sided)
    mel.recompile_material(mat)
    eal.save_asset(path)
    return mat


def make_solid_mat(
    name: str,
    col: tuple,
    rough: float = 0.5,
    metallic: float = 0.0,
    emissive: tuple = None,
    opacity: float = 1.0,
    two_sided: bool = False,
):
    mat, path = new_or_replace_mat(name)
    c_col = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant3Vector, -280, -140
    )
    c_col.set_editor_property(
        "constant", unreal.LinearColor(col[0], col[1], col[2], 1.0)
    )
    mel.connect_material_property(c_col, "", unreal.MaterialProperty.MP_BASE_COLOR)

    c_rgh = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, -280, 20
    )
    c_rgh.set_editor_property("r", rough)
    mel.connect_material_property(c_rgh, "", unreal.MaterialProperty.MP_ROUGHNESS)

    if metallic > 0.0:
        c_met = mel.create_material_expression(
            mat, unreal.MaterialExpressionConstant, -280, 120
        )
        c_met.set_editor_property("r", metallic)
        mel.connect_material_property(c_met, "", unreal.MaterialProperty.MP_METALLIC)

    if emissive:
        c_em = mel.create_material_expression(
            mat, unreal.MaterialExpressionConstant3Vector, -280, 220
        )
        c_em.set_editor_property(
            "constant", unreal.LinearColor(emissive[0], emissive[1], emissive[2], 1.0)
        )
        mel.connect_material_property(
            c_em, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR
        )

    if opacity < 0.99:
        mat.set_editor_property("blend_mode", unreal.BlendMode.BLEND_TRANSLUCENT)
        mat.set_editor_property(
            "translucency_lighting_mode", unreal.TranslucencyLightingMode.TLM_SURFACE
        )
        c_op = mel.create_material_expression(
            mat, unreal.MaterialExpressionConstant, -280, 340
        )
        c_op.set_editor_property("r", opacity)
        mel.connect_material_property(c_op, "", unreal.MaterialProperty.MP_OPACITY)
        c_spec = mel.create_material_expression(
            mat, unreal.MaterialExpressionConstant, -280, 420
        )
        c_spec.set_editor_property("r", 0.95)
        mel.connect_material_property(c_spec, "", unreal.MaterialProperty.MP_SPECULAR)

    mat.set_editor_property("two_sided", two_sided)
    mel.recompile_material(mat)
    eal.save_asset(path)
    return mat


def build_island_terrain_material():
    """3-layer island terrain: coastal sand beach + lush pine-meadow grass + warm granite cliffs."""
    mat, path = new_or_replace_mat("M_IslandTerrain")
    wpos = mel.create_material_expression(
        mat, unreal.MaterialExpressionWorldPosition, -1480, -100
    )
    mask_xy = mel.create_material_expression(
        mat, unreal.MaterialExpressionComponentMask, -1280, -100
    )
    mask_xy.set_editor_property("r", True)
    mask_xy.set_editor_property("g", True)
    mask_xy.set_editor_property("b", False)
    mel.connect_material_expressions(wpos, "", mask_xy, "")

    uv_scale = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, -1280, 40
    )
    uv_scale.set_editor_property("r", 0.0045)
    uv = mel.create_material_expression(
        mat, unreal.MaterialExpressionMultiply, -1100, -40
    )
    mel.connect_material_expressions(mask_xy, "", uv, "A")
    mel.connect_material_expressions(uv_scale, "", uv, "B")

    def sample(set_name, stem, x, y, normal=False):
        s = mel.create_material_expression(
            mat, unreal.MaterialExpressionTextureSample, x, y
        )
        t = tex_cc0(set_name, stem)
        if t:
            s.set_editor_property("texture", t)
        if normal:
            s.set_editor_property(
                "sampler_type", unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL
            )
        mel.connect_material_expressions(uv, "", s, "UVs")
        return s

    g_alb = sample("terrain_grass", "albedo", -860, -420)
    g_nor = sample("terrain_grass", "nor_gl", -860, -200, normal=True)

    r_alb = sample("rock", "albedo", -860, 80)
    r_nor = sample("rock", "nor_gl", -860, 280, normal=True)

    for gravel in (r_alb, r_nor):
        gravel.set_editor_property(
            "mip_value_mode", unreal.TextureMipValueMode.TMVM_MIP_BIAS
        )
        gravel.set_editor_property("const_mip_value", -1)
    sand_set = "terrain_sand" if tex_cc0("terrain_sand", "albedo") else "rock"
    s_alb = sample(sand_set, "albedo", -860, 540)

    g_tint = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant3Vector, -860, -600
    )
    g_tint.set_editor_property("constant", unreal.LinearColor(0.38, 0.72, 0.28, 1.0))
    g_col = mel.create_material_expression(
        mat, unreal.MaterialExpressionMultiply, -600, -480
    )
    mel.connect_material_expressions(g_alb, "RGB", g_col, "A")
    mel.connect_material_expressions(g_tint, "", g_col, "B")

    r_tint = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant3Vector, -860, 740
    )
    r_tint.set_editor_property("constant", unreal.LinearColor(0.76, 0.71, 0.63, 1.0))
    r_col = mel.create_material_expression(
        mat, unreal.MaterialExpressionMultiply, -600, 120
    )
    mel.connect_material_expressions(r_alb, "RGB", r_col, "A")
    mel.connect_material_expressions(r_tint, "", r_col, "B")

    s_tint = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant3Vector, -600, 620
    )
    s_tint.set_editor_property("constant", unreal.LinearColor(0.86, 0.79, 0.66, 1.0))
    s_col = mel.create_material_expression(
        mat, unreal.MaterialExpressionMultiply, -440, 540
    )
    mel.connect_material_expressions(s_alb, "RGB", s_col, "A")
    mel.connect_material_expressions(s_tint, "", s_col, "B")

    # Slope mask
    wnrm = mel.create_material_expression(
        mat, unreal.MaterialExpressionVertexNormalWS, -1280, 320
    )
    nz = mel.create_material_expression(
        mat, unreal.MaterialExpressionComponentMask, -1100, 320
    )
    nz.set_editor_property("r", False)
    nz.set_editor_property("g", False)
    nz.set_editor_property("b", True)
    mel.connect_material_expressions(wnrm, "", nz, "")
    nz_abs = mel.create_material_expression(
        mat, unreal.MaterialExpressionAbs, -980, 320
    )
    mel.connect_material_expressions(nz, "", nz_abs, "")

    sub_s = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, -1100, 420
    )
    sub_s.set_editor_property("r", 0.62)
    slope_d = mel.create_material_expression(
        mat, unreal.MaterialExpressionSubtract, -900, 400
    )
    mel.connect_material_expressions(nz_abs, "", slope_d, "A")
    mel.connect_material_expressions(sub_s, "", slope_d, "B")
    mul_s = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, -900, 500
    )
    mul_s.set_editor_property("r", 6.5)
    slope_m = mel.create_material_expression(
        mat, unreal.MaterialExpressionMultiply, -740, 420
    )
    mel.connect_material_expressions(slope_d, "", slope_m, "A")
    mel.connect_material_expressions(mul_s, "", slope_m, "B")
    slope_sat = mel.create_material_expression(
        mat, unreal.MaterialExpressionSaturate, -600, 420
    )
    mel.connect_material_expressions(slope_m, "", slope_sat, "")

    # Elevation mask for sand/gravel shore (WATER_Z=-180 -> blend up to Z=-35)
    pz = mel.create_material_expression(
        mat, unreal.MaterialExpressionComponentMask, -1280, 620
    )
    pz.set_editor_property("r", False)
    pz.set_editor_property("g", False)
    pz.set_editor_property("b", True)
    mel.connect_material_expressions(wpos, "", pz, "")

    shore_off = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, -1100, 720
    )
    shore_off.set_editor_property("r", -165.0)
    shore_d = mel.create_material_expression(
        mat, unreal.MaterialExpressionSubtract, -920, 660
    )
    mel.connect_material_expressions(pz, "", shore_d, "A")
    mel.connect_material_expressions(shore_off, "", shore_d, "B")
    shore_div = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, -920, 760
    )
    shore_div.set_editor_property("r", 155.0)
    shore_sc = mel.create_material_expression(
        mat, unreal.MaterialExpressionDivide, -760, 660
    )
    mel.connect_material_expressions(shore_d, "", shore_sc, "A")
    mel.connect_material_expressions(shore_div, "", shore_sc, "B")
    shore_sat = mel.create_material_expression(
        mat, unreal.MaterialExpressionSaturate, -620, 660
    )
    mel.connect_material_expressions(shore_sc, "", shore_sat, "")

    # Rock -> Grass by slope, then Sand -> Result by elevation
    lerp_rg = mel.create_material_expression(
        mat, unreal.MaterialExpressionLinearInterpolate, -320, -180
    )
    mel.connect_material_expressions(r_col, "", lerp_rg, "A")
    mel.connect_material_expressions(g_col, "", lerp_rg, "B")
    mel.connect_material_expressions(slope_sat, "", lerp_rg, "Alpha")

    lerp_sand = mel.create_material_expression(
        mat, unreal.MaterialExpressionLinearInterpolate, -180, -180
    )
    mel.connect_material_expressions(s_col, "", lerp_sand, "A")
    mel.connect_material_expressions(lerp_rg, "", lerp_sand, "B")
    mel.connect_material_expressions(shore_sat, "", lerp_sand, "Alpha")

    # Paint the trail on the terrain itself. The distance field joins at bends,
    # ends at the steps and skips the boardwalk crossing.
    points = META["trail_points"] + [[-790, -110, 0]]
    trail = mel.create_material_expression(
        mat, unreal.MaterialExpressionCustom, -420, -920
    )
    inputs = []
    for name in ("XY", "Grain"):
        pin = unreal.CustomInput()
        pin.set_editor_property("input_name", name)
        inputs.append(pin)
    trail.set_editor_property("inputs", inputs)
    trail.set_editor_property(
        "output_type", unreal.CustomMaterialOutputType.CMOT_FLOAT1
    )
    code = ["float d = 1e10;"]
    for i, (a, b) in enumerate(zip(points, points[1:])):
        if i == 3:
            continue
        code.append(
            f"{{float2 p=XY-float2({a[0]}, {a[1]}); "
            f"float2 v=float2({b[0] - a[0]}, {b[1] - a[1]}); "
            "float2 q=p-v*saturate(dot(p,v)/dot(v,v)); d=min(d,dot(q,q));}"
        )
    code.append("return 1-smoothstep(84,137,sqrt(d)+45*(Grain-0.4));")
    trail.set_editor_property("code", " ".join(code))
    assert mel.connect_material_expressions(mask_xy, "", trail, "XY")
    assert mel.connect_material_expressions(g_alb, "R", trail, "Grain")
    grass = mel.create_material_expression(
        mat, unreal.MaterialExpressionOneMinus, -510, -820
    )
    mel.connect_material_expressions(trail, "", grass, "")
    cover = mel.create_material_expression(
        mat, unreal.MaterialExpressionMultiply, -360, -720
    )
    mel.connect_material_expressions(grass, "", cover, "A")
    mel.connect_material_expressions(slope_sat, "", cover, "B")
    mel.connect_material_expressions(cover, "", lerp_rg, "Alpha")

    # Macro noise color richness
    noise = mel.create_material_expression(
        mat, unreal.MaterialExpressionNoise, -460, -640
    )
    noise.set_editor_property("scale", 0.00042)
    noise.set_editor_property("levels", 3)
    noise_bias = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, -460, -520
    )
    noise_bias.set_editor_property("r", 0.88)
    noise_amp = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, -460, -440
    )
    noise_amp.set_editor_property("r", 0.34)
    n_mul = mel.create_material_expression(
        mat, unreal.MaterialExpressionMultiply, -300, -560
    )
    mel.connect_material_expressions(noise, "", n_mul, "A")
    mel.connect_material_expressions(noise_amp, "", n_mul, "B")
    n_add = mel.create_material_expression(
        mat, unreal.MaterialExpressionAdd, -180, -560
    )
    mel.connect_material_expressions(n_mul, "", n_add, "A")
    mel.connect_material_expressions(noise_bias, "", n_add, "B")

    final_col = mel.create_material_expression(
        mat, unreal.MaterialExpressionMultiply, -20, -240
    )
    mel.connect_material_expressions(lerp_sand, "", final_col, "A")
    mel.connect_material_expressions(n_add, "", final_col, "B")
    mel.connect_material_property(final_col, "", unreal.MaterialProperty.MP_BASE_COLOR)

    lerp_nor = mel.create_material_expression(
        mat, unreal.MaterialExpressionLinearInterpolate, -240, 120
    )
    mel.connect_material_expressions(r_nor, "", lerp_nor, "A")
    mel.connect_material_expressions(g_nor, "", lerp_nor, "B")
    mel.connect_material_expressions(cover, "", lerp_nor, "Alpha")
    mel.connect_material_property(lerp_nor, "", unreal.MaterialProperty.MP_NORMAL)

    matte_rgh = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, -240, 320
    )
    matte_rgh.set_editor_property("r", 0.94)
    mel.connect_material_property(matte_rgh, "", unreal.MaterialProperty.MP_ROUGHNESS)

    mat.set_editor_property("two_sided", False)
    mel.recompile_material(mat)
    eal.save_asset(path)
    return mat


def build_water_material():
    mat, path = new_or_replace_mat("M_OceanLakeWater")
    col = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant3Vector, -520, -140
    )
    col.set_editor_property("constant", unreal.LinearColor(0.012, 0.068, 0.095, 1.0))
    mel.connect_material_property(col, "", unreal.MaterialProperty.MP_BASE_COLOR)

    rgh = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, -520, 40
    )
    rgh.set_editor_property("r", 0.035)
    mel.connect_material_property(rgh, "", unreal.MaterialProperty.MP_ROUGHNESS)

    spec = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, -520, 140
    )
    spec.set_editor_property("r", 1.0)
    mel.connect_material_property(spec, "", unreal.MaterialProperty.MP_SPECULAR)

    wpos = mel.create_material_expression(
        mat, unreal.MaterialExpressionWorldPosition, -1100, 260
    )
    mxy = mel.create_material_expression(
        mat, unreal.MaterialExpressionComponentMask, -920, 260
    )
    mxy.set_editor_property("r", True)
    mxy.set_editor_property("g", True)
    mxy.set_editor_property("b", False)
    mel.connect_material_expressions(wpos, "", mxy, "")

    sc1 = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, -920, 380
    )
    sc1.set_editor_property("r", 0.00075)
    uv1 = mel.create_material_expression(
        mat, unreal.MaterialExpressionMultiply, -760, 260
    )
    mel.connect_material_expressions(mxy, "", uv1, "A")
    mel.connect_material_expressions(sc1, "", uv1, "B")
    pan1 = mel.create_material_expression(
        mat, unreal.MaterialExpressionPanner, -620, 260
    )
    pan1.set_editor_property("speed_x", 0.022)
    pan1.set_editor_property("speed_y", 0.015)
    mel.connect_material_expressions(uv1, "", pan1, "Coordinate")

    sc2 = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, -920, 500
    )
    sc2.set_editor_property("r", 0.0017)
    uv2 = mel.create_material_expression(
        mat, unreal.MaterialExpressionMultiply, -760, 440
    )
    mel.connect_material_expressions(mxy, "", uv2, "A")
    mel.connect_material_expressions(sc2, "", uv2, "B")
    pan2 = mel.create_material_expression(
        mat, unreal.MaterialExpressionPanner, -620, 440
    )
    pan2.set_editor_property("speed_x", -0.018)
    pan2.set_editor_property("speed_y", 0.024)
    mel.connect_material_expressions(uv2, "", pan2, "Coordinate")

    ntex = tex_cc0("terrain_grass", "nor_gl")
    n1 = mel.create_material_expression(
        mat, unreal.MaterialExpressionTextureSample, -460, 240
    )
    if ntex:
        n1.set_editor_property("texture", ntex)
    n1.set_editor_property(
        "sampler_type", unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL
    )
    mel.connect_material_expressions(pan1, "", n1, "UVs")
    n2 = mel.create_material_expression(
        mat, unreal.MaterialExpressionTextureSample, -460, 460
    )
    if ntex:
        n2.set_editor_property("texture", ntex)
    n2.set_editor_property(
        "sampler_type", unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL
    )
    mel.connect_material_expressions(pan2, "", n2, "UVs")

    add_n = mel.create_material_expression(mat, unreal.MaterialExpressionAdd, -240, 340)
    mel.connect_material_expressions(n1, "", add_n, "A")
    mel.connect_material_expressions(n2, "", add_n, "B")
    flat = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant3Vector, -240, 500
    )
    flat.set_editor_property("constant", unreal.LinearColor(0.0, 0.0, 1.0, 1.0))
    soft_n = mel.create_material_expression(
        mat, unreal.MaterialExpressionLinearInterpolate, -80, 340
    )
    mel.connect_material_expressions(flat, "", soft_n, "A")
    mel.connect_material_expressions(add_n, "", soft_n, "B")
    alpha = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, -240, 620
    )
    alpha.set_editor_property("r", 0.095)
    mel.connect_material_expressions(alpha, "", soft_n, "Alpha")
    mel.connect_material_property(soft_n, "", unreal.MaterialProperty.MP_NORMAL)

    mat.set_editor_property("two_sided", False)
    mel.recompile_material(mat)
    eal.save_asset(path)
    return mat


def import_terrain_mesh():
    ensure_folder("/Game/Maps/Assets")
    asset_path = "/Game/Maps/Assets/SM_IslandTerrain"
    task = unreal.AssetImportTask()
    task.filename = str(OBJ_PATH)
    task.destination_path = "/Game/Maps/Assets"
    task.destination_name = "SM_IslandTerrain"
    task.automated = True
    task.replace_existing = True
    task.save = True
    unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
    mesh = unreal.load_asset(asset_path)
    if not mesh:
        raise RuntimeError(f"Failed to import {OBJ_PATH}")
    ses = unreal.get_editor_subsystem(unreal.StaticMeshEditorSubsystem)
    try:
        ns = mesh.get_editor_property("nanite_settings")
        ns.enabled = False
        ns.fallback_target = unreal.NaniteFallbackTarget.PERCENT_TRIANGLES
        ns.fallback_percent_triangles = 1.0
        ns.fallback_relative_error = 0.0
        ses.set_nanite_settings(mesh, ns, True)
    except Exception as e:
        log(f"WARN nanite_settings: {e}")
    bs = mesh.get_editor_property("body_setup")
    if bs:
        bs.set_editor_property(
            "collision_trace_flag", unreal.CollisionTraceFlag.CTF_USE_COMPLEX_AS_SIMPLE
        )
        try:
            bs.set_editor_property("double_sided_geometry", False)
        except Exception:
            pass
    try:
        mesh.post_edit_change()
    except Exception:
        pass
    eal.save_asset(asset_path)
    return mesh


def spawn_mesh(
    mesh_path_or_obj,
    label,
    loc,
    rot=None,
    scale=None,
    mat=None,
    no_collision=False,
    cast_shadow=True,
):
    mesh = (
        unreal.load_asset(mesh_path_or_obj)
        if isinstance(mesh_path_or_obj, str)
        else mesh_path_or_obj
    )
    if not mesh:
        return None
    a = eas.spawn_actor_from_class(
        unreal.StaticMeshActor, loc, rot or unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0)
    )
    a.set_actor_label(label)
    smc = a.static_mesh_component
    smc.set_static_mesh(mesh)
    smc.set_editor_property("cast_shadow", cast_shadow)
    if scale:
        a.set_actor_scale3d(scale)
    if mat:
        smc.set_material(0, mat)
    if no_collision:
        smc.set_collision_profile_name("NoCollision")
        smc.set_collision_enabled(unreal.CollisionEnabled.NO_COLLISION)
        smc.set_collision_response_to_all_channels(
            unreal.CollisionResponseType.ECR_IGNORE
        )
    return a


CUBE_MESH = None


def box(
    label: str,
    cx: float,
    cy: float,
    z0: float,
    z1: float,
    sx: float,
    sy: float,
    mat,
    yaw: float = 0.0,
    pitch: float = 0.0,
    roll: float = 0.0,
    collision: bool = True,
    cast_shadow: bool = True,
):
    """Exact millimeter-accurate box: z0=bottom, z1=top, sx/sy=full cm sizes."""
    global CUBE_MESH
    if CUBE_MESH is None:
        CUBE_MESH = unreal.load_asset("/Engine/BasicShapes/Cube.Cube")
    sz = max(0.2, z1 - z0)
    return spawn_mesh(
        CUBE_MESH,
        label,
        unreal.Vector(cx, cy, 0.5 * (z0 + z1)),
        rot=unreal.Rotator(roll=roll, pitch=pitch, yaw=yaw),
        scale=unreal.Vector(max(0.002, sx / 100.0), max(0.002, sy / 100.0), sz / 100.0),
        mat=mat,
        no_collision=not collision,
        cast_shadow=cast_shadow,
    )


def cyl(
    label: str,
    cx: float,
    cy: float,
    z0: float,
    z1: float,
    diam: float,
    mat,
    collision: bool = True,
    cast_shadow: bool = True,
):
    sz = max(0.2, z1 - z0)
    return spawn_mesh(
        "/Engine/BasicShapes/Cylinder.Cylinder",
        label,
        unreal.Vector(cx, cy, 0.5 * (z0 + z1)),
        scale=unreal.Vector(diam / 100.0, diam / 100.0, sz / 100.0),
        mat=mat,
        no_collision=not collision,
        cast_shadow=cast_shadow,
    )


def point_light(
    label: str,
    x: float,
    y: float,
    z: float,
    intensity: float,
    radius: float,
    color: tuple = (255, 200, 138),
    cast_shadows: bool = False,
):
    pl = eas.spawn_actor_from_class(
        unreal.PointLight,
        unreal.Vector(x, y, z),
        unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0),
    )
    pl.set_actor_label(label)
    plc = pl.get_component_by_class(unreal.PointLightComponent)
    plc.set_editor_property("intensity", intensity)
    plc.set_editor_property("attenuation_radius", radius)
    plc.set_editor_property(
        "light_color", unreal.Color(r=color[0], g=color[1], b=color[2], a=255)
    )
    plc.set_editor_property("cast_shadows", cast_shadows)
    return pl


def make_ism_group(
    label: str,
    mesh_obj,
    transforms: list,
    cast_shadow: bool = True,
    collision: bool = True,
):
    if not mesh_obj or not transforms:
        return None
    a = eas.spawn_actor_from_class(
        unreal.Actor,
        unreal.Vector(0.0, 0.0, 0.0),
        unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0),
    )
    a.set_actor_label(label)
    ism = unreal.ActorToolset.add_component(
        a, unreal.InstancedStaticMeshComponent, "ISM"
    )
    ism.set_static_mesh(mesh_obj)
    ism.set_editor_property("cast_shadow", cast_shadow)
    ism.set_collision_enabled(
        unreal.CollisionEnabled.QUERY_AND_PHYSICS
        if collision
        else unreal.CollisionEnabled.NO_COLLISION
    )
    for t in transforms:
        ism.add_instance(t, True)
    return a


def clear_level_actors():
    keep = {
        "Sun_Main",
        "Sky_Main",
        "SkyLight_Main",
        "Fog_Main",
        "PPV_Main",
        "PlayerStart_Main",
    }
    removed = 0
    for a in list(eas.get_all_level_actors()):
        lbl = a.get_actor_label()
        if lbl in keep:
            continue
        eas.destroy_actor(a)
        removed += 1
    log(f"Cleared {removed} old level actors (kept atmosphere & PlayerStart)")


def build_materials():
    # Ensure required CC0 textures are imported
    for tid in (
        "plaster",
        "fabric",
        "concrete",
        "roof",
        "terrain_sand",
        "terrain_leaves",
    ):
        import_cc0_tex_set(tid)

    mats = {
        "terrain": build_island_terrain_material(),
        "water": build_water_material(),
        "trail": make_world_pbr_mat(
            "M_TrailGravel", "rock", 0.0045, (0.78, 0.72, 0.62), 0.95, 0.85
        ),
        "stone": make_world_pbr_mat(
            "M_Lodge_Stone", "rock", 0.0048, (0.74, 0.71, 0.66), 0.88, 0.9
        ),
        "plaster": make_world_pbr_mat(
            "M_Lodge_Plaster", "plaster", 0.0038, (0.90, 0.87, 0.82), 0.85, 0.25
        ),
        "parquet": make_world_pbr_mat(
            "M_Lodge_Parquet", "parquet", 0.0062, (0.86, 0.74, 0.58), 0.42, 0.45
        ),
        "wood_ext": make_world_pbr_mat(
            "M_Lodge_WoodExt", "wood_planks", 0.0045, (0.56, 0.40, 0.26), 0.72, 0.72
        ),
        "wood_ceil": make_world_pbr_mat(
            "M_Lodge_WoodCeil", "wood_planks", 0.0052, (0.80, 0.63, 0.44), 0.56, 0.45
        ),
        "deck": make_world_pbr_mat(
            "M_Lodge_Deck", "wood_planks", 0.0058, (0.64, 0.49, 0.34), 0.76, 0.65
        ),
        "dark_slat": make_world_pbr_mat(
            "M_Lodge_DarkSlat", "wood_planks", 0.0065, (0.28, 0.19, 0.12), 0.54, 0.45
        ),
        "oak": make_world_pbr_mat(
            "M_Lodge_Oak", "wood_planks", 0.0075, (0.78, 0.62, 0.43), 0.48, 0.35
        ),
        "walnut": make_world_pbr_mat(
            "M_Lodge_Walnut", "wood_planks", 0.0075, (0.34, 0.21, 0.13), 0.42, 0.32
        ),
        "roof": make_world_pbr_mat(
            "M_Lodge_Roof", "roof", 0.0045, (0.22, 0.24, 0.27), 0.62, 0.75
        ),
        "counter": make_world_pbr_mat(
            "M_Lodge_Counter", "concrete", 0.0055, (0.90, 0.89, 0.86), 0.32, 0.18
        ),
        "fabric_cream": make_solid_mat(
            "M_Lodge_FabricCream", (0.87, 0.83, 0.76), rough=0.92
        ),
        "fabric_charcoal": make_solid_mat(
            "M_Lodge_FabricCharcoal", (0.21, 0.23, 0.26), rough=0.90
        ),
        "fabric_camel": make_solid_mat(
            "M_Lodge_FabricCamel", (0.64, 0.39, 0.20), rough=0.68
        ),
        "rug": make_solid_mat("M_Lodge_Rug", (0.72, 0.66, 0.56), rough=0.96),
        "steel_black": make_solid_mat(
            "M_Lodge_SteelBlack", (0.055, 0.06, 0.068), rough=0.34, metallic=0.82
        ),
        "steel_brushed": make_solid_mat(
            "M_Lodge_SteelBrushed", (0.66, 0.68, 0.70), rough=0.32, metallic=0.88
        ),
        "brass": make_solid_mat(
            "M_Lodge_Brass", (0.82, 0.66, 0.34), rough=0.26, metallic=0.95
        ),
        "glass": make_solid_mat(
            "M_Lodge_Glass",
            (0.78, 0.90, 0.96),
            rough=0.02,
            metallic=0.0,
            opacity=0.07,
            two_sided=True,
        ),
        "fire_glow": make_solid_mat(
            "M_Lodge_FireGlow", (0.95, 0.28, 0.04), rough=0.9, emissive=(6.5, 1.9, 0.25)
        ),
        "lamp_glow": make_solid_mat(
            "M_Lodge_LampGlow", (1.0, 0.88, 0.65), rough=0.4, emissive=(4.2, 2.8, 1.3)
        ),
        "pier_lamp_off": make_solid_mat(
            "M_PierLampOff", (0.13, 0.115, 0.09), rough=0.32
        ),
        "shed_frosted": make_solid_mat(
            "M_Shed_FrostedWarm",
            (0.74, 0.57, 0.38),
            rough=0.72,
            emissive=(0.20, 0.12, 0.05),
        ),
        "screen_glow": make_solid_mat(
            "M_Lodge_ScreenGlow",
            (0.06, 0.14, 0.26),
            rough=0.14,
            emissive=(0.18, 0.42, 0.72),
        ),
        "leaf_indoor": make_solid_mat(
            "M_Lodge_LeafIndoor", (0.16, 0.34, 0.14), rough=0.58
        ),
        "terracotta": make_solid_mat(
            "M_Lodge_Terracotta", (0.66, 0.38, 0.24), rough=0.78
        ),
        "book_a": make_solid_mat("M_Lodge_BookA", (0.24, 0.34, 0.44), rough=0.75),
        "book_b": make_solid_mat("M_Lodge_BookB", (0.64, 0.34, 0.24), rough=0.75),
        "book_c": make_solid_mat("M_Lodge_BookC", (0.76, 0.72, 0.64), rough=0.78),
        "switch_plate": make_solid_mat("M_SwitchPlate", (0.88, 0.85, 0.79), rough=0.42),
        "cessna_white": make_solid_mat(
            "M_Cessna_White", (0.91, 0.92, 0.94), rough=0.22, metallic=0.18
        ),
        "cessna_navy": make_solid_mat(
            "M_Cessna_Navy", (0.10, 0.18, 0.34), rough=0.26, metallic=0.25
        ),
    }
    return mats


def build_lodge(m: dict):
    """Build the 100.8 m² Nordic Modern Timber & Stone Lakeside Lodge (grounded at Z=0)."""
    # 1. Foundation Stone Plinth & Interior Oak Parquet Floor (top strictly at Z=36cm!)
    box("Lodge_Plinth", 0.0, 0.0, -50.0, 34.0, 844.0, 1204.0, m["stone"])
    box("Lodge_Floor", 0.0, 0.0, 34.0, FLOOR_Z, 840.0, 1200.0, m["parquet"])

    # 2. Wrap-Around Lakeside Timber Deck (top strictly at Z=36cm!) + dark fascia skirt
    #    West lakefront deck: 3.0m deep x 13.6m wide
    box("Lodge_Deck_Sub", -570.0, 0.0, -50.0, 28.0, 300.0, 1360.0, m["stone"])
    box("Lodge_Deck_West", -570.0, 0.0, 28.0, FLOOR_Z, 304.0, 1364.0, m["deck"])
    box(
        "Lodge_Deck_FasciaW",
        -722.0,
        0.0,
        -10.0,
        36.2,
        6.0,
        1368.0,
        m["dark_slat"],
        collision=False,
    )
    box(
        "Lodge_Deck_FasciaN",
        -570.0,
        682.0,
        -10.0,
        36.2,
        304.0,
        6.0,
        m["dark_slat"],
        collision=False,
    )

    #    South return deck connecting gracefully toward trail approach
    box("Lodge_Deck_SouthSub", -130.0, -680.0, -50.0, 28.0, 580.0, 160.0, m["stone"])
    box("Lodge_Deck_South", -130.0, -680.0, 28.0, FLOOR_Z, 584.0, 164.0, m["deck"])
    box(
        "Lodge_Deck_FasciaS",
        -130.0,
        -762.0,
        -10.0,
        36.2,
        586.0,
        6.0,
        m["dark_slat"],
        collision=False,
    )

    # 3. TWO WIDE, GENTLE STEP FLIGHTS (18cm rise x 38cm tread — ZERO jumping!)
    #    Main West front steps (4.4m wide centered on front living/entry zone!)
    box("Lodge_StepW_1", -779.0, -60.0, -25.0, 18.0, 42.0, 440.0, m["deck"])
    box("Lodge_StepW_2", -741.0, -60.0, -25.0, 36.0, 42.0, 440.0, m["deck"])
    box(
        "Lodge_StepW_Trim1",
        -800.0,
        -60.0,
        -18.0,
        18.2,
        4.0,
        442.0,
        m["dark_slat"],
        collision=False,
    )
    box(
        "Lodge_StepW_Trim2",
        -760.0,
        -60.0,
        0.0,
        36.2,
        4.0,
        442.0,
        m["dark_slat"],
        collision=False,
    )

    #    South trail entry steps (3.2m wide welcoming trail hikers!)
    box("Lodge_StepS_1", -200.0, -819.0, -25.0, 18.0, 320.0, 42.0, m["deck"])
    box("Lodge_StepS_2", -200.0, -781.0, -25.0, 36.0, 320.0, 42.0, m["deck"])
    box(
        "Lodge_StepS_Trim1",
        -200.0,
        -840.0,
        -18.0,
        18.2,
        322.0,
        4.0,
        m["dark_slat"],
        collision=False,
    )
    box(
        "Lodge_StepS_Trim2",
        -200.0,
        -800.0,
        0.0,
        36.2,
        322.0,
        4.0,
        m["dark_slat"],
        collision=False,
    )

    # Natural stone stepping path leading from front steps toward the inland lake shore
    for i, (sx, sy) in enumerate(
        [
            (-865, -40),
            (-940, -10),
            (-1020, 35),
            (-1105, 85),
            (-1190, 145),
            (-1270, 210),
            (-1350, 280),
            (-1440, 360),
        ]
    ):
        box(
            f"Lodge_PathStone_{i}",
            sx,
            sy,
            -8.0,
            5.0,
            54.0 + (i % 2) * 14.0,
            68.0,
            m["stone"],
            yaw=i * 7.0,
        )

    # Slim modern cable guard rail only on far North deck edge (keeps steps & views 100% open!)
    for rx in (-700, -560, -420):
        box(
            f"Lodge_RailPostN_{rx}",
            rx,
            672.0,
            FLOOR_Z,
            128.0,
            6.0,
            6.0,
            m["steel_black"],
        )
    box("Lodge_RailTopN", -560.0, 672.0, 124.0, 130.0, 290.0, 7.0, m["dark_slat"])
    for hz in (62, 86, 108):
        box(
            f"Lodge_RailCableN_{hz}",
            -560.0,
            672.0,
            hz,
            hz + 1.8,
            286.0,
            1.8,
            m["steel_black"],
            collision=False,
        )

    # 4. Corner & Structural Heavy Timber Columns (cantilevered roof needs NO stubby porch posts blocking lake view!)
    for label, cx, cy, z_top in [
        ("SW", X_WEST, Y_SOUTH, FLOOR_Z + H_WEST),
        ("NW", X_WEST, Y_NORTH, FLOOR_Z + H_WEST),
        ("SE", X_EAST, Y_SOUTH, FLOOR_Z + H_EAST),
        ("NE", X_EAST, Y_NORTH, FLOOR_Z + H_EAST),
    ]:
        box(f"Lodge_Col_{label}", cx, cy, FLOOR_Z, z_top, 24.0, 24.0, m["dark_slat"])

    # Measure Door_01 so doorway & vertical pivot align strictly to FLOOR_Z!
    door_mesh = unreal.load_asset(
        "/Game/Modular_Rural_Cabin/Meshes/Modular/Door_01.Door_01"
    )
    door_w, door_h, door_min_z = 98.0, 214.0, -103.2
    if door_mesh:
        dbb = door_mesh.get_bounding_box()
        door_w = max(86.0, dbb.max.y - dbb.min.y)
        door_h = max(202.0, dbb.max.z - dbb.min.z)
        door_min_z = dbb.min.z
        log(
            f"Measured Door_01 size width={door_w:.1f} height={door_h:.1f} minZ={dbb.min.z:.1f} maxZ={dbb.max.z:.1f}"
        )

    def wall_window_mullion_y(
        tag: str, x: float, y0: float, y1: float, z0: float, z1: float, panes: int = 2
    ):
        """Panoramic glass pane + slim matte-black frame centered at X along Y."""
        box(
            f"Lodge_FrameB_{tag}",
            x,
            0.5 * (y0 + y1),
            z0,
            z0 + 7.0,
            12.0,
            y1 - y0,
            m["steel_black"],
        )
        box(
            f"Lodge_FrameT_{tag}",
            x,
            0.5 * (y0 + y1),
            z1 - 7.0,
            z1,
            12.0,
            y1 - y0,
            m["steel_black"],
        )
        for k in range(panes + 1):
            my = y0 + (y1 - y0) * (k / panes)
            box(f"Lodge_MullY_{tag}_{k}", x, my, z0, z1, 10.0, 6.0, m["steel_black"])
        box(
            f"Lodge_Glass_{tag}",
            x,
            0.5 * (y0 + y1),
            z0 + 7.0,
            z1 - 7.0,
            2.2,
            (y1 - y0) - 6.0,
            m["glass"],
            collision=False,
            cast_shadow=False,
        )

    def wall_window_mullion_x(
        tag: str, y: float, x0: float, x1: float, z0: float, z1: float, panes: int = 2
    ):
        """Panoramic glass pane + slim matte-black frame centered at Y along X."""
        box(
            f"Lodge_FrameB_{tag}",
            0.5 * (x0 + x1),
            y,
            z0,
            z0 + 7.0,
            x1 - x0,
            12.0,
            m["steel_black"],
        )
        box(
            f"Lodge_FrameT_{tag}",
            0.5 * (x0 + x1),
            y,
            z1 - 7.0,
            z1,
            x1 - x0,
            12.0,
            m["steel_black"],
        )
        for k in range(panes + 1):
            mx = x0 + (x1 - x0) * (k / panes)
            box(f"Lodge_MullX_{tag}_{k}", mx, y, z0, z1, 6.0, 10.0, m["steel_black"])
        box(
            f"Lodge_Glass_{tag}",
            0.5 * (x0 + x1),
            y,
            z0 + 7.0,
            z1 - 7.0,
            (x1 - x0) - 6.0,
            2.2,
            m["glass"],
            collision=False,
            cast_shadow=False,
        )

    # 5. WEST FRONT LAKE FACADE (X = -410, Z = 36 -> 376cm)
    fw_x = X_WEST + 10.0
    fw_top = FLOOR_Z + H_WEST
    #    Living room giant panoramic lake window (Y: -588 .. -178)
    wall_window_mullion_y(
        "West_Living", fw_x, -588.0, -178.0, FLOOR_Z, fw_top - 12.0, panes=3
    )
    #    Transom beam above front facade
    box(
        "Lodge_West_Header",
        fw_x,
        0.0,
        fw_top - 12.0,
        fw_top,
        WALL_T,
        1200.0,
        m["dark_slat"],
    )
    #    Front Entry Door framing (centered at Y = -120, width matches Door_01)
    door_y0 = -120.0 - door_w * 0.5
    door_y1 = -120.0 + door_w * 0.5
    box(
        "Lodge_DoorPillarS",
        fw_x,
        door_y0 - 8.0,
        FLOOR_Z,
        fw_top - 12.0,
        WALL_T,
        16.0,
        m["dark_slat"],
    )
    box(
        "Lodge_DoorPillarN",
        fw_x,
        door_y1 + 8.0,
        FLOOR_Z,
        fw_top - 12.0,
        WALL_T,
        16.0,
        m["dark_slat"],
    )
    box(
        "Lodge_DoorHeader",
        fw_x,
        -120.0,
        FLOOR_Z + door_h,
        fw_top - 12.0,
        WALL_T,
        door_w + 16.0,
        m["dark_slat"],
    )
    #    Dining room giant panoramic lake window (Y: door_y1+16 .. +300)
    wall_window_mullion_y(
        "West_Dining", fw_x, door_y1 + 16.0, 300.0, FLOOR_Z, fw_top - 12.0, panes=3
    )
    #    Kitchen bay window (lower knee wall + panoramic glass above counter height!)
    box("Lodge_West_KitLow", fw_x, 444.0, FLOOR_Z, 126.0, WALL_T, 288.0, m["wood_ext"])
    wall_window_mullion_y(
        "West_Kitchen", fw_x, 300.0, 588.0, 126.0, fw_top - 12.0, panes=2
    )

    # 6. SOUTH GABLE WALL (Y = -590): Stone Fireplace + Flanking Windows + Bedroom Corner Forest Window
    sw_y = Y_SOUTH + 10.0
    #    Living room flanking windows around stone fireplace
    wall_window_mullion_x(
        "South_LivW", sw_y, -408.0, -295.0, FLOOR_Z, fw_top - 12.0, panes=1
    )
    wall_window_mullion_x(
        "South_LivE", sw_y, -75.0, 48.0, FLOOR_Z, fw_top - 12.0, panes=1
    )
    #    Feature wall behind stone fireplace
    box("Lodge_South_FPBack", -185.0, sw_y, FLOOR_Z, RIDGE_Z, 220.0, WALL_T, m["stone"])
    #    Solid bedroom south wall + tall corner forest panoramic window (ref 10!)
    box(
        "Lodge_South_BedW",
        125.0,
        sw_y,
        FLOOR_Z,
        roof_z_at(125.0),
        154.0,
        WALL_T,
        m["wood_ext"],
    )
    box("Lodge_South_BedLow", 304.0, sw_y, FLOOR_Z, 78.0, 204.0, WALL_T, m["wood_ext"])
    wall_window_mullion_x("South_Bed", sw_y, 202.0, 408.0, 78.0, 326.0, panes=2)
    box(
        "Lodge_South_BedTop",
        304.0,
        sw_y,
        326.0,
        roof_z_at(304.0),
        204.0,
        WALL_T,
        m["wood_ext"],
    )
    #    Upper header fill above Living windows matching gable roof slope
    for k in range(12):
        gx0 = -410.0 + k * (460.0 / 12.0)
        gx1 = gx0 + (460.0 / 12.0)
        gxc = 0.5 * (gx0 + gx1)
        zt = roof_z_at(gxc)
        if zt > fw_top + 2.0 and not (-285.0 < gxc < -85.0):
            # Glazed gable clerestory for dramatic mountain lodge light (refs 06 & 08!)
            box(
                f"Lodge_GableGlassS_{k}",
                gxc,
                sw_y,
                fw_top - 10.0,
                zt - 10.0,
                38.0,
                2.5,
                m["glass"],
                collision=False,
                cast_shadow=False,
            )
            box(
                f"Lodge_GableCapS_{k}",
                gxc,
                sw_y,
                zt - 10.0,
                zt + 6.0,
                42.0,
                WALL_T,
                m["dark_slat"],
            )
        elif zt <= fw_top + 2.0:
            box(
                f"Lodge_GableCapS_{k}",
                gxc,
                sw_y,
                fw_top - 12.0,
                zt + 6.0,
                42.0,
                WALL_T,
                m["dark_slat"],
            )

    # 7. NORTH GABLE WALL (Y = +590): Kitchen/Dining Wall + Corner Forest/Lake Window
    nw_y = Y_NORTH - 10.0
    box("Lodge_North_WinLow", -270.0, nw_y, FLOOR_Z, 80.0, 240.0, WALL_T, m["wood_ext"])
    wall_window_mullion_x("North_Dining", nw_y, -390.0, -150.0, 80.0, 338.0, panes=2)
    box(
        "Lodge_North_Right",
        130.0,
        nw_y,
        FLOOR_Z,
        FLOOR_Z + H_EAST,
        560.0,
        WALL_T,
        m["wood_ext"],
    )
    #    Seal North gable triangle with warm cedar planks + high ridge transom
    for k in range(16):
        gx0 = -410.0 + k * (820.0 / 16.0)
        gxc = gx0 + (820.0 / 32.0)
        zt = roof_z_at(gxc)
        z_base = 338.0 if (-390.0 < gxc < -150.0) else (FLOOR_Z + H_EAST)
        if zt > z_base:
            box(
                f"Lodge_GableN_{k}",
                gxc,
                nw_y,
                z_base,
                zt + 6.0,
                54.0,
                WALL_T,
                m["wood_ext"],
            )

    # 8. EAST REAR FOREST WALL (X = +410, Z = 36 -> 356cm)
    ew_x = X_EAST - 10.0
    ew_top = FLOOR_Z + H_EAST
    #    Solid Bedroom headboard wall (no window gaps peeking behind the vertical oak slats!)
    box(
        "Lodge_East_BedSolid",
        ew_x,
        -368.0,
        FLOOR_Z,
        ew_top,
        WALL_T,
        444.0,
        m["wood_ext"],
    )
    box(
        "Lodge_Plaster_EastBed",
        ew_x - 10.6,
        -368.0,
        FLOOR_Z,
        ew_top,
        1.5,
        438.0,
        m["plaster"],
        collision=False,
    )
    #    Study / PC Room picture window directly ahead of desk (Y: -145 .. +185)
    box("Lodge_East_StudyS", ew_x, -108.0, FLOOR_Z, ew_top, WALL_T, 74.0, m["wood_ext"])
    box("Lodge_East_StudyLow", ew_x, 30.0, FLOOR_Z, 108.0, WALL_T, 204.0, m["wood_ext"])
    wall_window_mullion_y("East_Study", ew_x, -72.0, 132.0, 108.0, 306.0, panes=2)
    box("Lodge_East_StudyTop", ew_x, 30.0, 306.0, ew_top, WALL_T, 204.0, m["wood_ext"])
    box("Lodge_East_StudyN", ew_x, 159.0, FLOOR_Z, ew_top, WALL_T, 54.0, m["wood_ext"])
    #    Kitchen backsplash window + rear door (Y: +185 .. +588)
    box("Lodge_East_KitLow", ew_x, 315.0, FLOOR_Z, 140.0, WALL_T, 260.0, m["wood_ext"])
    wall_window_mullion_y("East_Kitchen", ew_x, 220.0, 410.0, 140.0, 262.0, panes=2)
    box("Lodge_East_KitTop", ew_x, 315.0, 262.0, ew_top, WALL_T, 260.0, m["wood_ext"])
    #    Rear door opening centered at Y = +495
    bdoor_y0 = 495.0 - door_w * 0.5
    bdoor_y1 = 495.0 + door_w * 0.5
    box(
        "Lodge_East_DoorS",
        ew_x,
        0.5 * (410.0 + bdoor_y0),
        FLOOR_Z,
        ew_top,
        WALL_T,
        max(12.0, bdoor_y0 - 410.0),
        m["wood_ext"],
    )
    box(
        "Lodge_East_DoorN",
        ew_x,
        0.5 * (bdoor_y1 + 590.0),
        FLOOR_Z,
        ew_top,
        WALL_T,
        max(12.0, 590.0 - bdoor_y1),
        m["wood_ext"],
    )
    box(
        "Lodge_East_DoorHead",
        ew_x,
        495.0,
        FLOOR_Z + door_h,
        ew_top,
        WALL_T,
        door_w + 4.0,
        m["wood_ext"],
    )

    #    Interior plaster lining thin planes on North solid wall
    box(
        "Lodge_Plaster_North",
        130.0,
        nw_y - 10.6,
        FLOOR_Z,
        ew_top,
        550.0,
        1.5,
        m["plaster"],
        collision=False,
    )

    # 9. VAULTED TIMBER GABLE ROOF (wide overhangs, dark slate top, warm wood plank ceiling!)
    west_dx = RIDGE_X - (-730.0)
    west_dz = RIDGE_Z - roof_z_at(-730.0)
    west_len = math.hypot(west_dx, west_dz) + 30.0
    west_pitch = -math.degrees(math.atan2(west_dz, west_dx))
    west_cx = 0.5 * (RIDGE_X - 730.0)
    west_cz = 0.5 * (RIDGE_Z + roof_z_at(-730.0))
    box(
        "Lodge_Roof_WestCeil",
        west_cx,
        0.0,
        west_cz,
        west_cz + 8.0,
        west_len,
        1410.0,
        m["wood_ceil"],
        pitch=west_pitch,
    )
    box(
        "Lodge_Roof_WestSlate",
        west_cx,
        0.0,
        west_cz + 8.0,
        west_cz + 26.0,
        west_len + 12.0,
        1424.0,
        m["roof"],
        pitch=west_pitch,
    )

    east_dx = 505.0 - RIDGE_X
    east_dz = roof_z_at(505.0) - RIDGE_Z
    east_len = math.hypot(east_dx, east_dz) + 30.0
    east_pitch = -math.degrees(math.atan2(east_dz, east_dx))
    east_cx = 0.5 * (RIDGE_X + 505.0)
    east_cz = 0.5 * (RIDGE_Z + roof_z_at(505.0))
    box(
        "Lodge_Roof_EastCeil",
        east_cx,
        0.0,
        east_cz,
        east_cz + 8.0,
        east_len,
        1410.0,
        m["wood_ceil"],
        pitch=east_pitch,
    )
    box(
        "Lodge_Roof_EastSlate",
        east_cx,
        0.0,
        east_cz + 8.0,
        east_cz + 26.0,
        east_len + 12.0,
        1424.0,
        m["roof"],
        pitch=east_pitch,
    )

    # Exposed ridge beam + 6 cathedral rafters spanning the vaulted ceiling!
    box(
        "Lodge_RidgeBeam",
        RIDGE_X,
        0.0,
        RIDGE_Z - 26.0,
        RIDGE_Z + 12.0,
        22.0,
        1418.0,
        m["dark_slat"],
    )
    for ry in (-580, -390, -200, 0, 200, 390, 580):
        box(
            f"Lodge_RafterW_{ry}",
            west_cx,
            ry,
            west_cz - 18.0,
            west_cz + 4.0,
            west_len - 10.0,
            14.0,
            m["dark_slat"],
            pitch=west_pitch,
            collision=False,
        )
        box(
            f"Lodge_RafterE_{ry}",
            east_cx,
            ry,
            east_cz - 18.0,
            east_cz + 4.0,
            east_len - 10.0,
            14.0,
            m["dark_slat"],
            pitch=east_pitch,
            collision=False,
        )

    # 10. INTERIOR FUNCTIONAL ZONE PARTITIONS (matching ref 09!)
    #     Main spine wall at X = +60 separating Living/Dining/Kitchen from Bedroom/Study
    sp_top = roof_z_at(60.0) - 2.0
    #     Bedroom doorway Y in [-365, -255], Study doorway Y in [-55, +55]
    box(
        "Lodge_Part_SpineS",
        60.0,
        -478.0,
        FLOOR_Z,
        sp_top,
        INT_WALL_T,
        226.0,
        m["plaster"],
    )
    box(
        "Lodge_Part_SpineBedHead",
        60.0,
        -310.0,
        256.0,
        sp_top,
        INT_WALL_T,
        110.0,
        m["plaster"],
    )
    box(
        "Lodge_Part_SpineMid",
        60.0,
        -155.0,
        FLOOR_Z,
        sp_top,
        INT_WALL_T,
        200.0,
        m["plaster"],
    )
    box(
        "Lodge_Part_SpineStudyHead",
        60.0,
        0.0,
        256.0,
        sp_top,
        INT_WALL_T,
        110.0,
        m["plaster"],
    )
    box(
        "Lodge_Part_SpineN",
        60.0,
        120.0,
        FLOOR_Z,
        sp_top,
        INT_WALL_T,
        130.0,
        m["plaster"],
    )
    #     Slim matte-black steel doorway trims (Bedroom & Study)
    for dy0, dy1, tag in ((-365.0, -255.0, "Bed"), (-55.0, 55.0, "Study")):
        box(
            f"Lodge_DoorTrim_{tag}_S",
            60.0,
            dy0,
            FLOOR_Z,
            258.0,
            18.0,
            6.0,
            m["steel_black"],
        )
        box(
            f"Lodge_DoorTrim_{tag}_N",
            60.0,
            dy1,
            FLOOR_Z,
            258.0,
            18.0,
            6.0,
            m["steel_black"],
        )
        box(
            f"Lodge_DoorTrim_{tag}_T",
            60.0,
            0.5 * (dy0 + dy1),
            252.0,
            259.0,
            18.0,
            dy1 - dy0 + 6.0,
            m["steel_black"],
        )

    #     Wall between Bedroom & Study (Y = -145, X: 60..405)
    box(
        "Lodge_Part_BedStudy",
        232.0,
        -145.0,
        FLOOR_Z,
        sp_top - 45.0,
        340.0,
        INT_WALL_T,
        m["plaster"],
    )
    #     Half-height wood + slat screen between Study & Kitchen (Y = +185, X: 60..405)
    box(
        "Lodge_Part_StudyKitBase",
        232.0,
        185.0,
        FLOOR_Z,
        126.0,
        340.0,
        INT_WALL_T,
        m["plaster"],
    )
    for sx in range(88, 388, 28):
        box(
            f"Lodge_StudyKitSlat_{sx}",
            sx,
            185.0,
            126.0,
            316.0,
            5.0,
            10.0,
            m["dark_slat"],
        )
    #     Architectural timber slat screen separating Living Room & Dining Room (wide open sightlines!)
    for sx in range(-220, -20, 26):
        box(
            f"Lodge_LivDinSlat_{sx}",
            sx,
            -50.0,
            FLOOR_Z,
            roof_z_at(sx) - 24.0,
            5.0,
            11.0,
            m["dark_slat"],
        )

    # 11. FEATURE STONE FIREPLACE & CHIMNEY (South Living Room Wall, refs 04/07/08!)
    box("FP_Hearth", -185.0, -545.0, FLOOR_Z, 50.0, 240.0, 82.0, m["stone"])
    box("FP_LeftPillar", -262.0, -548.0, 50.0, 152.0, 62.0, 68.0, m["stone"])
    box("FP_RightPillar", -108.0, -548.0, 50.0, 152.0, 62.0, 68.0, m["stone"])
    box("FP_FireboxBack", -185.0, -572.0, 50.0, 146.0, 96.0, 18.0, m["steel_black"])
    box(
        "FP_Embers",
        -185.0,
        -552.0,
        50.0,
        56.0,
        68.0,
        22.0,
        m["fire_glow"],
        collision=False,
        cast_shadow=False,
    )
    # Horizontal stacked fireplace logs (NOT upright cans!)
    for lx, ly, lz, lyaw in (
        (-188, -554, 62, 12),
        (-180, -550, 62, -16),
        (-185, -552, 72, 6),
    ):
        spawn_mesh(
            "/Engine/BasicShapes/Cylinder.Cylinder",
            f"FP_Log_{lx}_{lz}",
            unreal.Vector(lx, ly, lz),
            rot=unreal.Rotator(roll=90.0, pitch=0.0, yaw=lyaw),
            scale=unreal.Vector(0.11, 0.11, 0.54),
            mat=m["walnut"],
            no_collision=True,
        )
    box("FP_Mantel", -185.0, -542.0, 152.0, 166.0, 248.0, 78.0, m["walnut"])
    # Chimney breast soaring cleanly through roof
    box("FP_Chimney", -185.0, -556.0, 166.0, 620.0, 168.0, 58.0, m["stone"])
    box("FP_ChimneyCap", -185.0, -556.0, 620.0, 634.0, 188.0, 74.0, m["steel_black"])
    # Stacked horizontal firewood logs in hearth niche beside fireplace
    for r in range(3):
        for c in range(3):
            spawn_mesh(
                "/Engine/BasicShapes/Cylinder.Cylinder",
                f"FP_WoodPile_{r}_{c}",
                unreal.Vector(-274.0 + c * 13.0, -536.0, 56.0 + r * 11.5),
                rot=unreal.Rotator(roll=0.0, pitch=90.0, yaw=90.0),
                scale=unreal.Vector(0.105, 0.105, 0.42),
                mat=m["oak"],
                no_collision=True,
            )

    # 12. ZONE 1: LIVING ROOM (cream L-sofa, woven rug, walnut coffee table, lamp, plants!)
    box(
        "Liv_Rug",
        -205.0,
        -320.0,
        FLOOR_Z,
        FLOOR_Z + 1.8,
        250.0,
        290.0,
        m["rug"],
        collision=False,
    )
    #     L-sofa main lake-facing wing
    box("Liv_Sofa_Base1", -120.0, -315.0, FLOOR_Z, 52.0, 92.0, 238.0, m["walnut"])
    box("Liv_Sofa_Seat1", -120.0, -315.0, 52.0, 78.0, 90.0, 232.0, m["fabric_cream"])
    box("Liv_Sofa_Back1", -84.0, -315.0, 72.0, 116.0, 20.0, 232.0, m["fabric_cream"])
    #     L-sofa chaise wing returning along north edge of living room
    box("Liv_Sofa_Base2", -212.0, -238.0, FLOOR_Z, 52.0, 108.0, 86.0, m["walnut"])
    box("Liv_Sofa_Seat2", -212.0, -238.0, 52.0, 78.0, 104.0, 84.0, m["fabric_cream"])
    box("Liv_Sofa_Back2", -212.0, -206.0, 72.0, 116.0, 104.0, 20.0, m["fabric_cream"])
    #     Accent throw pillows
    for i, (px, py, pm) in enumerate(
        [
            (-102, -395, m["fabric_camel"]),
            (-102, -340, m["fabric_charcoal"]),
            (-102, -260, m["fabric_camel"]),
            (-220, -222, m["fabric_charcoal"]),
        ]
    ):
        box(
            f"Liv_Pillow_{i}",
            px,
            py,
            78.0,
            106.0,
            16.0,
            32.0,
            pm,
            yaw=18.0 + i * 12.0,
            collision=False,
        )
    #     Solid walnut coffee table + tray + ceramic mug
    box("Liv_Table_Top", -225.0, -352.0, 68.0, 74.0, 72.0, 124.0, m["walnut"])
    for lx, ly in ((-252, -402), (-198, -402), (-252, -302), (-198, -302)):
        cyl(f"Liv_Table_Leg_{lx}_{ly}", lx, ly, FLOOR_Z, 68.0, 7.0, m["walnut"])
    box("Liv_Tray", -222.0, -350.0, 74.0, 77.0, 32.0, 44.0, m["oak"], collision=False)
    cyl("Liv_Mug", -220.0, -344.0, 77.0, 87.0, 9.0, m["fabric_cream"], collision=False)
    #     Warm corner floor lamp
    cyl("Liv_LampBase", -88.0, -478.0, FLOOR_Z, 41.0, 30.0, m["steel_black"])
    cyl("Liv_LampPole", -88.0, -478.0, 41.0, 198.0, 3.8, m["steel_black"])
    cyl(
        "Liv_LampShade",
        -105.0,
        -468.0,
        188.0,
        214.0,
        34.0,
        m["lamp_glow"],
        collision=False,
    )
    #     Indoor potted greenery using REAL lush bush mesh (no blocky green rectangles!)
    pot_bush = unreal.load_asset(
        "/Game/Modular_Rural_Cabin/Meshes/Foliage/Bush_1.Bush_1"
    )
    for idx, (px, py) in enumerate([(-362, -525), (-356, 250)]):
        cyl(f"Plant_Pot_{idx}", px, py, FLOOR_Z, 78.0, 38.0, m["terracotta"])
        cyl(
            f"Plant_Soil_{idx}",
            px,
            py,
            75.0,
            78.5,
            34.0,
            m["dark_slat"],
            collision=False,
        )
        if pot_bush:
            pb_min = pot_bush.get_bounding_box().min.z
            spawn_mesh(
                pot_bush,
                f"Plant_Bush_{idx}",
                unreal.Vector(px, py, 74.0 - pb_min * 0.58),
                rot=unreal.Rotator(roll=0.0, pitch=0.0, yaw=idx * 65.0),
                scale=unreal.Vector(0.58, 0.58, 0.72),
                no_collision=True,
            )

    # 13. ZONE 2: DINING ROOM (walnut 6-seat dining table + sculpted chairs + dual pendants)
    box("Din_Table_Top", -205.0, 115.0, 106.0, 112.0, 104.0, 212.0, m["walnut"])
    for lx, ly in ((-246, 22), (-164, 22), (-246, 208), (-164, 208)):
        box(f"Din_Leg_{lx}_{ly}", lx, ly, FLOOR_Z, 106.0, 8.0, 8.0, m["steel_black"])
    cyl("Din_Bowl", -205.0, 115.0, 112.0, 117.0, 34.0, m["plaster"], collision=False)
    for i, cy in enumerate((52, 115, 178)):
        for side, cx in (("W", -278), ("E", -132)):
            box(f"Din_ChSeat_{side}_{i}", cx, cy, 78.0, 83.0, 42.0, 44.0, m["oak"])
            bx = cx - 18.0 if side == "W" else cx + 18.0
            box(f"Din_ChBack_{side}_{i}", bx, cy, 83.0, 122.0, 6.0, 42.0, m["oak"])
            for lox in (-16, 16):
                for loy in (-17, 17):
                    box(
                        f"Din_ChLeg_{side}_{i}_{lox}_{loy}",
                        cx + lox,
                        cy + loy,
                        FLOOR_Z,
                        78.0,
                        4.0,
                        4.0,
                        m["steel_black"],
                    )
    # Twin dining pendant lamps hanging from vaulted roof
    for i, py in enumerate((65, 165)):
        cz = roof_z_at(-205.0)
        cyl(
            f"Din_PendCord_{i}",
            -205.0,
            py,
            260.0,
            cz,
            2.0,
            m["steel_black"],
            collision=False,
        )
        cyl(
            f"Din_PendShade_{i}",
            -205.0,
            py,
            246.0,
            262.0,
            28.0,
            m["brass"],
            collision=False,
        )
        cyl(
            f"Din_PendBulb_{i}",
            -205.0,
            py,
            242.0,
            248.0,
            12.0,
            m["lamp_glow"],
            collision=False,
        )

    # 14. ZONE 3: KITCHEN (L-shape Nordic cabinets, stone counters, island + 3 stools, fridge!)
    #     North rear wall run + West lake-view counter run
    box("Kit_Cab_North", -45.0, 540.0, FLOOR_Z, 122.0, 420.0, 72.0, m["oak"])
    box("Kit_Ctr_North", -45.0, 540.0, 122.0, 127.0, 424.0, 76.0, m["counter"])
    box(
        "Kit_Cooktop",
        -145.0,
        538.0,
        127.0,
        128.5,
        76.0,
        54.0,
        m["steel_black"],
        collision=False,
    )
    box(
        "Kit_Hood",
        -145.0,
        548.0,
        208.0,
        325.0,
        82.0,
        46.0,
        m["dark_slat"],
        collision=False,
    )
    #     Tall brushed-steel refrigerator placed cleanly beside North counter (clear of Door_Back!)
    box("Kit_Fridge", 216.0, 532.0, FLOOR_Z, 242.0, 92.0, 78.0, m["steel_brushed"])
    box(
        "Kit_FridgeHandle",
        174.0,
        492.0,
        118.0,
        198.0,
        3.0,
        3.0,
        m["steel_black"],
        collision=False,
    )
    #     West lake-window counter with recessed sink + gooseneck faucet
    box("Kit_Cab_West", -362.0, 430.0, FLOOR_Z, 122.0, 72.0, 280.0, m["oak"])
    box("Kit_Ctr_West", -362.0, 430.0, 122.0, 127.0, 76.0, 284.0, m["counter"])
    box(
        "Kit_Sink",
        -362.0,
        420.0,
        126.0,
        128.0,
        48.0,
        66.0,
        m["steel_brushed"],
        collision=False,
    )
    cyl(
        "Kit_Faucet",
        -386.0,
        420.0,
        127.0,
        162.0,
        3.2,
        m["steel_black"],
        collision=False,
    )
    #     Kitchen Island facing the lake with 3 bar stools
    box("Kit_Island_Base", -45.0, 368.0, FLOOR_Z, 122.0, 220.0, 84.0, m["dark_slat"])
    box("Kit_Island_Top", -45.0, 368.0, 122.0, 128.0, 232.0, 102.0, m["counter"])
    for i, sx in enumerate((-115, -45, 25)):
        cyl(f"Kit_StoolSeat_{i}", sx, 304.0, 94.0, 99.0, 34.0, m["fabric_camel"])
        cyl(f"Kit_StoolLeg_{i}", sx, 304.0, FLOOR_Z, 94.0, 4.5, m["steel_black"])
        cyl(f"Kit_StoolFoot_{i}", sx, 304.0, FLOOR_Z, 39.0, 28.0, m["steel_black"])
    # Floating oak wall shelves + ceramics
    box("Kit_Shelf_1", 55.0, 562.0, 194.0, 199.0, 165.0, 26.0, m["oak"])
    for i, mx in enumerate((10, 45, 80)):
        cyl(
            f"Kit_Mug_{i}",
            mx,
            558.0,
            199.0,
            212.0,
            10.0,
            m["fabric_cream"],
            collision=False,
        )

    # 15. ZONE 4: BEDROOM SUITE (slatted headboard, low king bed, nightstands, rug, wardrobe!)
    #     Vertical dark oak headboard accent wall + warm LED cove bar (ref 10!)
    for sy in range(-520, -210, 18):
        box(f"Bed_Slat_{sy}", 394.0, sy, FLOOR_Z, 290.0, 5.0, 10.0, m["dark_slat"])
    box(
        "Bed_CoveGlow",
        389.0,
        -365.0,
        282.0,
        288.0,
        3.0,
        290.0,
        m["lamp_glow"],
        collision=False,
        cast_shadow=False,
    )
    box(
        "Bed_Rug",
        268.0,
        -368.0,
        FLOOR_Z,
        FLOOR_Z + 1.8,
        260.0,
        270.0,
        m["rug"],
        collision=False,
    )
    #     King low platform bed
    box("Bed_Frame", 295.0, -368.0, FLOOR_Z, 58.0, 212.0, 204.0, m["walnut"])
    box("Bed_Mattress", 298.0, -368.0, 58.0, 82.0, 202.0, 192.0, m["fabric_cream"])
    box("Bed_Duvet", 268.0, -368.0, 82.0, 88.0, 138.0, 196.0, m["fabric_cream"])
    box(
        "Bed_Throw",
        220.0,
        -368.0,
        88.0,
        91.5,
        48.0,
        198.0,
        m["fabric_charcoal"],
        collision=False,
    )
    for i, py in enumerate((-422, -314)):
        box(
            f"Bed_Pillow_{i}",
            368.0,
            py,
            82.0,
            98.0,
            42.0,
            68.0,
            m["plaster"],
            collision=False,
        )
        box(
            f"Bed_PillowF_{i}",
            348.0,
            py,
            82.0,
            96.0,
            24.0,
            50.0,
            m["fabric_camel"],
            collision=False,
        )
    #     Twin nightstands + glowing bedside lamps
    for i, ny in enumerate((-508, -228)):
        box(f"Bed_Nightstand_{i}", 362.0, ny, FLOOR_Z, 80.0, 48.0, 48.0, m["oak"])
        cyl(
            f"Bed_LampBase_{i}",
            362.0,
            ny,
            80.0,
            96.0,
            14.0,
            m["brass"],
            collision=False,
        )
        cyl(
            f"Bed_LampShade_{i}",
            362.0,
            ny,
            96.0,
            118.0,
            24.0,
            m["lamp_glow"],
            collision=False,
        )
    #     Built-in oak wardrobe closet along interior spine wall
    box("Bed_Wardrobe", 102.0, -498.0, FLOOR_Z, 266.0, 64.0, 162.0, m["oak"])
    #     Lounge bench beneath South-East corner forest window
    box("Bed_Bench", 295.0, -542.0, FLOOR_Z, 78.0, 130.0, 44.0, m["fabric_cream"])

    # 16. ZONE 5: STUDY / PC ROOM (wide walnut desk under forest window, dual monitors,
    #     grounded ergonomic chair — ZERO clipping wheels — bookshelf!)
    box(
        "Study_Rug",
        230.0,
        32.0,
        FLOOR_Z,
        FLOOR_Z + 1.8,
        190.0,
        210.0,
        m["rug"],
        collision=False,
    )
    #     Walnut computer desk facing East forest window (Lakeside OS desk anchor!)
    box("Study_DeskTop", 342.0, 32.0, 108.0, 114.0, 78.0, 184.0, m["walnut"])
    box("Study_DeskLegS", 342.0, -52.0, FLOOR_Z, 108.0, 68.0, 8.0, m["steel_black"])
    box("Study_DeskLegN", 342.0, 116.0, FLOOR_Z, 108.0, 68.0, 8.0, m["steel_black"])
    #     Dual monitors (wide main + vertical secondary) + stands + keyboard + desk mat + tower!
    box(
        "Study_Mat",
        326.0,
        28.0,
        114.0,
        114.8,
        36.0,
        84.0,
        m["fabric_charcoal"],
        collision=False,
    )
    box(
        "Study_Keyboard",
        324.0,
        22.0,
        114.8,
        117.2,
        14.0,
        38.0,
        m["steel_black"],
        collision=False,
    )
    box(
        "Study_MonStand1",
        358.0,
        22.0,
        114.0,
        136.0,
        6.0,
        8.0,
        m["steel_brushed"],
        collision=False,
    )
    box(
        "Study_MonFrame1",
        354.0,
        22.0,
        130.0,
        168.0,
        4.0,
        68.0,
        m["steel_black"],
        collision=False,
    )
    box(
        "Study_MonScr1",
        351.8,
        22.0,
        133.0,
        165.0,
        1.0,
        62.0,
        m["screen_glow"],
        collision=False,
    )
    box(
        "Study_MonFrame2",
        349.0,
        78.0,
        124.0,
        174.0,
        4.0,
        36.0,
        m["steel_black"],
        yaw=-18.0,
        collision=False,
    )
    scr2_yaw = -18.0
    scr2_dx = -math.cos(math.radians(scr2_yaw)) * 2.2
    scr2_dy = -math.sin(math.radians(scr2_yaw)) * 2.2
    box(
        "Study_MonScr2",
        349.0 + scr2_dx,
        78.0 + scr2_dy,
        127.0,
        171.0,
        1.0,
        31.0,
        m["screen_glow"],
        yaw=scr2_yaw,
        collision=False,
    )
    box("Study_Tower", 344.0, -34.0, 114.0, 160.0, 46.0, 22.0, m["steel_black"])
    cyl("Study_Mug", 322.0, 72.0, 114.0, 124.0, 8.5, m["fabric_cream"], collision=False)
    #     Warm articulated desk lamp shifted cleanly clear of monitor bezel
    cyl("Study_LampBase", 336.0, -54.0, 114.0, 118.0, 15.0, m["brass"], collision=False)
    cyl("Study_LampArm", 336.0, -54.0, 118.0, 162.0, 2.5, m["brass"], collision=False)
    cyl(
        "Study_LampHead",
        330.0,
        -48.0,
        156.0,
        168.0,
        17.0,
        m["lamp_glow"],
        collision=False,
    )
    #     Grounded modern ergonomic chair strictly at Z=36cm (ZERO clipping!)
    cx_ch, cy_ch = 266.0, 24.0
    for j in range(5):
        ang = math.radians(j * 72.0)
        wx = cx_ch + math.cos(ang) * 24.0
        wy = cy_ch + math.sin(ang) * 24.0
        cyl(
            f"Study_ChairWheel_{j}",
            wx,
            wy,
            FLOOR_Z,
            FLOOR_Z + 5.0,
            5.5,
            m["steel_black"],
            collision=False,
        )
        box(
            f"Study_ChairSpoke_{j}",
            0.5 * (cx_ch + wx),
            0.5 * (cy_ch + wy),
            FLOOR_Z + 5.0,
            FLOOR_Z + 9.0,
            24.0,
            3.5,
            m["steel_black"],
            yaw=j * 72.0,
            collision=False,
        )
    cyl("Study_ChairStem", cx_ch, cy_ch, FLOOR_Z + 9.0, 80.0, 6.0, m["steel_black"])
    box("Study_ChairSeat", cx_ch, cy_ch, 80.0, 87.0, 48.0, 48.0, m["fabric_charcoal"])
    box(
        "Study_ChairBack",
        cx_ch - 22.0,
        cy_ch,
        87.0,
        138.0,
        7.0,
        44.0,
        m["fabric_charcoal"],
    )
    #     Built-in oak bookshelf with books on Bedroom/Study divider wall
    box("Study_ShelfBack", 215.0, -118.0, FLOOR_Z, 244.0, 178.0, 32.0, m["oak"])
    for sz in (82, 122, 162, 202):
        box(
            f"Study_ShelfBoard_{sz}",
            215.0,
            -116.0,
            sz,
            sz + 4.0,
            174.0,
            34.0,
            m["walnut"],
            collision=False,
        )
        for bi in range(5):
            bx = 148.0 + bi * 32.0
            bm = (m["book_a"], m["book_b"], m["book_c"])[(sz + bi) % 3]
            box(
                f"Study_Book_{sz}_{bi}",
                bx,
                -114.0,
                sz + 4.0,
                sz + 26.0 + (bi % 2) * 5.0,
                14.0,
                20.0,
                bm,
                collision=False,
            )

    # 17. EXTERIOR TERRACE FURNITURE (cozy bench + side table facing lake!)
    box(
        "Terrace_BenchSeat",
        -618.0,
        -340.0,
        FLOOR_Z + 40.0,
        FLOOR_Z + 46.0,
        52.0,
        170.0,
        m["oak"],
    )
    box(
        "Terrace_BenchBack",
        -594.0,
        -340.0,
        FLOOR_Z + 46.0,
        FLOOR_Z + 86.0,
        8.0,
        170.0,
        m["oak"],
    )
    for ly in (-410, -270):
        box(
            f"Terrace_BenchLeg_{ly}",
            -618.0,
            ly,
            FLOOR_Z,
            FLOOR_Z + 40.0,
            46.0,
            8.0,
            m["dark_slat"],
        )
    cyl("Terrace_SideTable", -618.0, -455.0, FLOOR_Z, FLOOR_Z + 46.0, 44.0, m["oak"])

    # 18. WARM ARCHITECTURAL INTERIOR & EXTERIOR LIGHTING (balanced for Lumen!)
    point_light(
        "CABIN_Light_0",
        -205.0,
        -320.0,
        310.0,
        68.0,
        1100.0,
        (255, 204, 142),
        cast_shadows=False,
    )
    point_light(
        "CABIN_Light_1",
        -205.0,
        115.0,
        240.0,
        58.0,
        1000.0,
        (255, 200, 134),
        cast_shadows=False,
    )
    point_light(
        "CABIN_Light_2",
        -90.0,
        420.0,
        285.0,
        52.0,
        950.0,
        (255, 214, 162),
        cast_shadows=False,
    )
    point_light(
        "CABIN_Light_Fireplace",
        -185.0,
        -520.0,
        95.0,
        38.0,
        520.0,
        (255, 130, 52),
        cast_shadows=False,
    )
    point_light(
        "CABIN_Light_Bedroom",
        285.0,
        -365.0,
        235.0,
        44.0,
        820.0,
        (255, 196, 132),
        cast_shadows=False,
    )
    point_light(
        "CABIN_Light_Study",
        295.0,
        32.0,
        245.0,
        46.0,
        780.0,
        (255, 216, 168),
        cast_shadows=False,
    )
    point_light(
        "PorchLight",
        -485.0,
        -120.0,
        275.0,
        52.0,
        1150.0,
        (255, 194, 122),
        cast_shadows=False,
    )
    # Exterior brass welcome sconces flush on the solid door jamb pillars
    # (door_y0 - 8 / door_y1 + 8), 0.15 cm off the exterior face
    # (fw_x - WALL_T * 0.5); labels keep their historic -190/-50 ids.
    sconce_x = fw_x - WALL_T * 0.5 - 0.15 - 5.0
    for sconce_id, sy in (("-190", door_y0 - 8.0), ("-50", door_y1 + 8.0)):
        box(
            f"Lodge_Sconce_{sconce_id}",
            sconce_x,
            sy,
            185.0,
            212.0,
            10.0,
            10.0,
            m["brass"],
            collision=False,
        )
        box(
            f"Lodge_SconceGlow_{sconce_id}",
            sconce_x - 2.0,
            sy,
            189.0,
            208.0,
            6.0,
            6.0,
            m["lamp_glow"],
            collision=False,
        )

    # 19. WIRE M0 C++ INTERACTABLES (Door_Front, Door_Back, Switch_Interior, Switch_Porch, Seat_TerraceBench)
    by_label = {a.get_actor_label(): a for a in eas.get_all_level_actors()}

    def spawn_cpp(cls_name, label, loc, rot):
        cls = getattr(unreal, cls_name, None)
        if not cls:
            log(f"WARN: C++ class {cls_name} unavailable")
            return None
        a = eas.spawn_actor_from_class(cls, loc, rot)
        a.set_actor_label(label)
        if label in ("Door_Front", "Door_Back"):
            # Packaged builds strip editor labels; the audio subsystem identifies
            # exterior doors by this tag first (label/coordinate are fallbacks).
            try:
                a.tags = [unreal.Name("ExteriorDoor")]
            except Exception as exc:
                log(f"WARN: could not tag exterior door {label}: {exc}")
        return a

    if door_mesh:
        door_z = FLOOR_Z - door_min_z
        df = spawn_cpp(
            "LakesideDoorActor",
            "Door_Front",
            unreal.Vector(fw_x, -120.0 + door_w * 0.5, door_z),
            unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0),
        )
        if df:
            df.get_door_mesh().set_static_mesh(door_mesh)
            df.set_editor_property("closed_yaw", 0.0)
            df.set_editor_property("open_yaw", 95.0)
            df.set_editor_property("start_open", True)
            df.set_open(True, True)
        db = spawn_cpp(
            "LakesideDoorActor",
            "Door_Back",
            unreal.Vector(ew_x + 10.0, 495.0 + door_w * 0.5, door_z),
            unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0),
        )
        if db:
            db.get_door_mesh().set_static_mesh(door_mesh)
            db.set_editor_property("closed_yaw", 0.0)
            db.set_editor_property("open_yaw", -92.0)
            db.set_editor_property("start_open", False)
            db.set_open(False, True)

    int_lights = [
        by_label[n]
        for n in (
            "CABIN_Light_0",
            "CABIN_Light_1",
            "CABIN_Light_2",
            "CABIN_Light_Bedroom",
            "CABIN_Light_Study",
        )
        if n in by_label
    ]
    # Both plates flush on the solid door south pillar (door_y0 - 8), 0.15 cm off its faces.
    sw_int = spawn_cpp(
        "LakesideLightActor",
        "Switch_Interior",
        unreal.Vector(fw_x + WALL_T * 0.5 + 1.65, door_y0 - 8.0, 152.0),
        unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0),
    )
    if sw_int:
        sw_int.get_component_by_class(unreal.StaticMeshComponent).set_material(
            0, m["switch_plate"]
        )
        sw_int.set_editor_property("controlled_lights", int_lights)
        sw_int.set_editor_property("start_on", True)

    sw_porch = spawn_cpp(
        "LakesideLightActor",
        "Switch_Porch",
        unreal.Vector(fw_x - WALL_T * 0.5 - 1.65, door_y0 - 8.0, 152.0),
        unreal.Rotator(roll=0.0, pitch=0.0, yaw=180.0),
    )
    if sw_porch:
        sw_porch.get_component_by_class(unreal.StaticMeshComponent).set_material(
            0, m["switch_plate"]
        )
        sw_porch.set_editor_property(
            "controlled_lights",
            [by_label["PorchLight"]] if "PorchLight" in by_label else [],
        )
        sw_porch.set_editor_property("start_on", True)

    seat = spawn_cpp(
        "LakesideSeatActor",
        "Seat_TerraceBench",
        unreal.Vector(-622.0, -340.0, FLOOR_Z + 12.0),
        unreal.Rotator(roll=0.0, pitch=0.0, yaw=180.0),
    )
    if seat:
        seat.set_editor_property("sit_prompt_text", unreal.Text("E 坐下看湖"))
    log(
        "Built 100.8 m² Nordic Lakeside Lodge with 5 functional zones & gentle 18cm steps"
    )


def build_world_and_forest(m: dict, terrain_mesh):
    # 1. Island terrain & sparkling ocean/lake water plane
    spawn_mesh(
        terrain_mesh, "M1_IslandTerrain", unreal.Vector(0.0, 0.0, 0.0), mat=m["terrain"]
    )
    spawn_mesh(
        "/Engine/BasicShapes/Plane",
        "M1_OceanAndLakeWater",
        unreal.Vector(-22000.0, 0.0, WATER_Z),
        scale=unreal.Vector(1900.0, 1900.0, 1.0),
        mat=m["water"],
        no_collision=True,
    )

    # 2. Coastal Arrival Plane (Cessna 172) parked directly in front of the ocean bay!
    px, py, pz = META["plane_pos"]
    cessna_skm = unreal.load_asset(
        "/Game/Fab/Cessna_172_Aircraft/cessna/SkeletalMeshes/cessna.cessna"
    )
    if cessna_skm:
        pa = eas.spawn_actor_from_class(
            unreal.SkeletalMeshActor,
            unreal.Vector(px, py, pz + 200.0),
            unreal.Rotator(roll=0.0, pitch=-90.0, yaw=128.0),
        )
        pa.set_actor_label("Plane_Cessna172")
        skc = pa.skeletal_mesh_component
        skc.set_skeletal_mesh(cessna_skm)
        skc.set_collision_enabled(unreal.CollisionEnabled.QUERY_AND_PHYSICS)
        # Apply crisp white/navy aviation livery by exact slot name
        skm_asset = skc.get_skeletal_mesh_asset()
        slot_names = [
            str(sm.material_slot_name).lower()
            for sm in (skm_asset.materials if skm_asset else [])
        ]
        for idx in range(skc.get_num_materials()):
            nm = slot_names[idx] if idx < len(slot_names) else ""
            if "glass" in nm or "light" in nm:
                continue
            elif "wheel" in nm or "propeller" in nm or "grill" in nm:
                skc.set_material(idx, m["steel_black"])
            elif "metal" in nm or "exhaust" in nm:
                skc.set_material(idx, m["steel_brushed"])
            elif "aileron" in nm or "rudder" in nm:
                skc.set_material(idx, m["cessna_navy"])
            else:
                skc.set_material(idx, m["cessna_white"])
        o, e = pa.get_actor_bounds(False)
        delta_z = pz - (o.z - e.z)
        pa.set_actor_location(
            unreal.Vector(px, py, pz + 200.0 + delta_z - 252.0), False, False
        )
        log(
            f"Placed Cessna 172 at ({px:.0f},{py:.0f}), crisp livery on {len(slot_names)} slots"
        )

    # Small coastal wooden jetty jutting into the ocean cove next to the Cessna!
    bw_deck = unreal.load_asset(
        "/Game/TidewatchLite/Meshes/SM_TW_BW_Deck_2m_Spline.SM_TW_BW_Deck_2m_Spline"
    )
    bw_pile = unreal.load_asset(
        "/Game/TidewatchLite/Meshes/SM_TW_BW_Pile_Bent_2m.SM_TW_BW_Pile_Bent_2m"
    )
    bw_rail = unreal.load_asset(
        "/Game/TidewatchLite/Meshes/SM_TW_BW_Rail_2m_Spline.SM_TW_BW_Rail_2m_Spline"
    )
    if bw_deck:
        for k in range(6):
            jx = -19920.0 - k * 200.0
            jy = -3450.0
            spawn_mesh(
                bw_deck,
                f"CoastJetty_Deck_{k}",
                unreal.Vector(jx, jy, WATER_Z + 112.0),
                rot=unreal.Rotator(roll=0.0, pitch=0.0, yaw=180.0),
                scale=unreal.Vector(1.05, 1.35, 1.0),
            )
            if bw_pile and k % 2 == 1:
                spawn_mesh(
                    bw_pile,
                    f"CoastJetty_Pile_{k}",
                    unreal.Vector(jx, jy, WATER_Z - 72.0),
                    rot=unreal.Rotator(roll=0.0, pitch=0.0, yaw=180.0),
                    scale=unreal.Vector(1.0, 1.3, 1.0),
                )

    # 4. TidewatchLite Boardwalk across the pine ravine (segment 3: P3 -> P4)
    p3, p4 = META["trail_points"][3], META["trail_points"][4]
    bw_len = math.hypot(p4[0] - p3[0], p4[1] - p3[1])
    bw_yaw = math.degrees(math.atan2(p4[1] - p3[1], p4[0] - p3[0]))
    bw_pitch = math.degrees(math.atan2(p4[2] - p3[2], bw_len))
    n_seg = max(1, int(round(bw_len / 200.0)))
    if bw_deck:
        for k in range(n_seg):
            t = (k + 0.5) / n_seg
            bx = p3[0] + (p4[0] - p3[0]) * t
            by = p3[1] + (p4[1] - p3[1]) * t
            bz = p3[2] + (p4[2] - p3[2]) * t + 12.0
            spawn_mesh(
                bw_deck,
                f"Boardwalk_Deck_{k}",
                unreal.Vector(bx, by, bz),
                rot=unreal.Rotator(roll=0.0, pitch=bw_pitch, yaw=bw_yaw),
                scale=unreal.Vector(1.05, 1.35, 1.0),
            )
            if bw_pile and k % 2 == 0:
                spawn_mesh(
                    bw_pile,
                    f"Boardwalk_Pile_{k}",
                    unreal.Vector(bx, by, bz - 180.0),
                    rot=unreal.Rotator(roll=0.0, pitch=0.0, yaw=bw_yaw),
                    scale=unreal.Vector(1.0, 1.3, 1.1),
                )
            if bw_rail:
                nx, ny = -(p4[1] - p3[1]) / bw_len, (p4[0] - p3[0]) / bw_len
                for s_idx, side in enumerate((-125.0, 125.0)):
                    spawn_mesh(
                        bw_rail,
                        f"Boardwalk_Rail_{k}_{s_idx}",
                        unreal.Vector(bx + nx * side, by + ny * side, bz + 8.0),
                        rot=unreal.Rotator(roll=0.0, pitch=bw_pitch, yaw=bw_yaw),
                    )

    # 5. Warm knee-height wood trail marker lamps
    for i, (lx, ly, lz, seg_i) in enumerate(META["lamps"]):
        cyl(f"TrailLamp_Post_{i}", lx, ly, lz - 8.0, lz + 86.0, 11.0, m["dark_slat"])
        box(
            f"TrailLamp_Cap_{i}",
            lx,
            ly,
            lz + 86.0,
            lz + 106.0,
            16.0,
            16.0,
            m["lamp_glow"],
            collision=False,
        )
        point_light(
            f"TrailLamp_Light_{i}",
            lx,
            ly,
            lz + 112.0,
            12.0,
            820.0,
            (255, 178, 98),
            cast_shadows=False,
        )

    # 6. Lao Gu's Pier Shed across the inland lake (Horizon Beacon landmark)
    sx, sy, sz = META["shed_pos"]
    box("Shed_Floor", sx, sy, sz - 10.0, sz + 26.0, 520.0, 460.0, m["deck"])
    box(
        "Shed_WallBack",
        sx,
        sy + 215.0,
        sz + 26.0,
        sz + 310.0,
        500.0,
        18.0,
        m["wood_ext"],
    )
    box("Shed_WallW", sx - 245.0, sy, sz + 26.0, sz + 310.0, 18.0, 430.0, m["wood_ext"])
    box("Shed_WallE", sx + 245.0, sy, sz + 26.0, sz + 310.0, 18.0, 430.0, m["wood_ext"])
    box(
        "Shed_WallFrontL",
        sx - 170.0,
        sy - 215.0,
        sz + 26.0,
        sz + 310.0,
        150.0,
        18.0,
        m["wood_ext"],
    )
    box(
        "Shed_WallFrontR",
        sx + 170.0,
        sy - 215.0,
        sz + 26.0,
        sz + 310.0,
        150.0,
        18.0,
        m["wood_ext"],
    )
    box(
        "Shed_WindowGlow",
        sx,
        sy - 215.0,
        sz + 110.0,
        sz + 235.0,
        175.0,
        10.0,
        m["lamp_glow"],
        collision=False,
    )
    box("Shed_Roof", sx, sy, sz + 310.0, sz + 332.0, 565.0, 510.0, m["roof"])
    point_light(
        "ShedLight_Main",
        sx,
        sy - 280.0,
        sz + 225.0,
        62.0,
        1450.0,
        (255, 182, 102),
        cast_shadows=False,
    )
    if bw_deck:
        for k in range(8):
            py_p = sy - 320.0 - k * 200.0
            spawn_mesh(
                bw_deck,
                f"Shed_PierDeck_{k}",
                unreal.Vector(sx, py_p, WATER_Z + 115.0),
                rot=unreal.Rotator(roll=0.0, pitch=0.0, yaw=-90.0),
                scale=unreal.Vector(1.05, 1.35, 1.0),
            )
            if bw_pile and k % 2 == 1:
                spawn_mesh(
                    bw_pile,
                    f"Shed_PierPile_{k}",
                    unreal.Vector(sx, py_p, WATER_Z - 65.0),
                    rot=unreal.Rotator(roll=0.0, pitch=0.0, yaw=-90.0),
                    scale=unreal.Vector(1.0, 1.3, 1.0),
                )

    # 7. LUSH, TOWERING FOREST (filter out bare dead stick poles!)
    pine_candidates = [
        "/Game/Modular_Rural_Cabin/Meshes/Foliage/SM_Pine_Tree_01.SM_Pine_Tree_01",
        "/Game/Modular_Rural_Cabin/Meshes/Foliage/SM_Pine_Tree_02.SM_Pine_Tree_02",
        "/Game/Modular_Rural_Cabin/Meshes/Foliage/SM_Pine_Tree_03.SM_Pine_Tree_03",
        "/Game/Modular_Rural_Cabin/Meshes/Foliage/SM_Pine_Tree_04.SM_Pine_Tree_04",
        "/Game/Modular_Rural_Cabin/Meshes/Foliage/SM_Pine_Tree_05.SM_Pine_Tree_05",
        "/Game/Modular_Rural_Cabin/Meshes/Foliage/Pine_Tree.Pine_Tree",
    ]
    pine_assets = []
    for pp in pine_candidates:
        mesh = unreal.load_asset(pp)
        if not mesh:
            continue
        bb = mesh.get_bounding_box()
        w = max(bb.max.x - bb.min.x, bb.max.y - bb.min.y)
        h = max(10.0, bb.max.z - bb.min.z)
        ratio = w / h
        log(
            f"Tree candidate {pp.split('/')[-1]}: w={w:.0f} h={h:.0f} ratio={ratio:.2f} minZ={bb.min.z:.0f}"
        )
        # Keep only lush full-crowned conifers (skip skinny dead poles!)
        if ratio >= 0.24:
            pine_assets.append((pp, mesh, bb.min.z, h))
    if not pine_assets:
        for pp in pine_candidates:
            mesh = unreal.load_asset(pp)
            if mesh:
                bb = mesh.get_bounding_box()
                pine_assets.append((pp, mesh, bb.min.z, max(10.0, bb.max.z - bb.min.z)))

    rng = random.Random(20261223)
    buckets = [[] for _ in pine_assets]
    sp_x0, sp_y0, _ = META["spawn_pos"]
    placed_trees = 0
    for x, y, z, sc, yaw in META["trees"]:
        # Keep immediate camera lens bubbles clear (spawn trailhead + hero lodge view)
        if math.hypot(x - sp_x0, y - sp_y0) < 420.0:
            continue
        if math.hypot(x + 1580.0, y + 1180.0) < 460.0:
            continue
        if -1550.0 < x < -650.0 and -1250.0 < y < 260.0:
            continue
        if _wave1_clear_zone(x, y):
            continue
        idx = rng.randrange(len(pine_assets))
        _, _, min_z, h = pine_assets[idx]
        target_h = 1650.0 * sc  # Tall towering old-growth coastal pines (14–26m!)
        s = target_h / h
        loc = unreal.Vector(x, y, z - min_z * s - 38.0)
        buckets[idx].append(
            unreal.Transform(
                loc,
                unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw),
                unreal.Vector(s, s, s),
            )
        )
        placed_trees += 1
    for idx, (pp, mesh, _, _) in enumerate(pine_assets):
        make_ism_group(
            f"ISM_Pine_{idx}", mesh, buckets[idx], cast_shadow=True, collision=True
        )
    log(
        f"Instanced {placed_trees} towering lush pines across {len(pine_assets)} full-crowned species"
    )

    # 7.5 Hero Quixel Megaplants Baltic Pine SkeletalMeshes (now DDC-cached! ~16 hero trees around spawn & lodge)
    mp_pine_paths = [
        "/Game/Megaplant_Library/Tree_Baltic_Pine/Tree_Baltic_Pine_01/Tree_Baltic_Pine_01_A.Tree_Baltic_Pine_01_A",
        "/Game/Megaplant_Library/Tree_Baltic_Pine/Tree_Baltic_Pine_01/Tree_Baltic_Pine_01_C.Tree_Baltic_Pine_01_C",
    ]
    mp_pines = [unreal.load_asset(p) for p in mp_pine_paths if unreal.load_asset(p)]
    if mp_pines and META.get("hero_pines"):
        placed_mp = 0
        for idx, (hx, hy, hz, hsc, hyaw) in enumerate(META["hero_pines"][:16]):
            skm = mp_pines[idx % len(mp_pines)]
            ha = eas.spawn_actor_from_class(
                unreal.SkeletalMeshActor,
                unreal.Vector(hx, hy, hz - 32.0),
                unreal.Rotator(roll=0.0, pitch=0.0, yaw=hyaw),
            )
            ha.set_actor_label(f"M1_MegaplantPine_{idx}")
            hsc_c = ha.skeletal_mesh_component
            hsc_c.set_skeletal_mesh(skm)
            s_mp = max(1.05, min(1.55, hsc * 1.08))
            ha.set_actor_scale3d(unreal.Vector(s_mp, s_mp, s_mp))
            hsc_c.set_collision_enabled(unreal.CollisionEnabled.NO_COLLISION)
            placed_mp += 1
        log(
            f"Placed {placed_mp} hero Quixel Megaplants Baltic Pines (DDC-cached Nanite Foliage)"
        )

    # 8. Dense Understory: Grass Tufts, Grounded Ferns, Shrubs, Moss Boulders, Fallen Logs & Reeds!
    grass_meshes = [
        unreal.load_asset(p)
        for p in [
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/Grass_Patch_1.Grass_Patch_1",
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/Grass_Patch_2.Grass_Patch_2",
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/Grass_Patch_Long.Grass_Patch_Long",
        ]
        if unreal.load_asset(p)
    ]
    if grass_meshes:
        gbuckets = [[] for _ in grass_meshes]
        gmins = [gm.get_bounding_box().min.z for gm in grass_meshes]
        for x, y, z, sc, yaw in META["grass"]:
            idx = rng.randrange(len(grass_meshes))
            s = sc * 1.45
            gbuckets[idx].append(
                unreal.Transform(
                    unreal.Vector(x, y, z - gmins[idx] * s - 8.0),
                    unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw),
                    unreal.Vector(s, s, s),
                )
            )
        for idx, gm in enumerate(grass_meshes):
            make_ism_group(
                f"ISM_Grass_{idx}",
                gm,
                gbuckets[idx],
                cast_shadow=False,
                collision=False,
            )

    # Skip floating twisted fern_02_a cutouts! Use crisp Quixel Megaplants Bracken Fern + lush grass/shrubs!
    mp_fern_paths = [
        "/Game/Megaplant_Library/Plant_Bracken_Fern/Plant_Bracken_Fern_01/Plant_Bracken_Fern_01_A.Plant_Bracken_Fern_01_A",
        "/Game/Megaplant_Library/Plant_Bracken_Fern/Plant_Bracken_Fern_01/Plant_Bracken_Fern_01_B.Plant_Bracken_Fern_01_B",
        "/Game/Megaplant_Library/Plant_Bracken_Fern/Plant_Bracken_Fern_01/Plant_Bracken_Fern_01_C.Plant_Bracken_Fern_01_C",
    ]
    mp_ferns = [unreal.load_asset(p) for p in mp_fern_paths if unreal.load_asset(p)]
    if mp_ferns:
        f_count = 0
        for idx, (x, y, z, sc, yaw) in enumerate(META["ferns"]):
            # Keep trail surface clean & prioritize ferns near arrival + reveal + lodge!
            if f_count >= 55:
                break
            if math.hypot(x - sp_x0, y - sp_y0) > 12000.0 and abs(x) > 3500.0:
                continue
            skm = mp_ferns[f_count % len(mp_ferns)]
            fa = eas.spawn_actor_from_class(
                unreal.SkeletalMeshActor,
                unreal.Vector(x, y, z - 8.0),
                unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw),
            )
            fa.set_actor_label(f"M1_MegaplantFern_{f_count}")
            fsc = fa.skeletal_mesh_component
            fsc.set_skeletal_mesh(skm)
            fa.set_actor_scale3d(unreal.Vector(sc * 1.15, sc * 1.15, sc * 1.15))
            fsc.set_collision_enabled(unreal.CollisionEnabled.NO_COLLISION)
            f_count += 1
        log(
            f"Placed {f_count} clean grounded Quixel Megaplants Bracken Ferns (replaced twisted CC0 fern_02_a)"
        )

    shrub_meshes = [
        unreal.load_asset(p)
        for p in [
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/Bush_1.Bush_1",
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/Bush_Tree.Bush_Tree",
            "/Game/CC0Import/models/shrub_meadow/StaticMeshes/shrub_03_a.shrub_03_a",
        ]
        if unreal.load_asset(p)
    ]
    if shrub_meshes:
        sbuckets = [[] for _ in shrub_meshes]
        smins = [sm.get_bounding_box().min.z for sm in shrub_meshes]
        for x, y, z, sc, yaw in META["shrubs"]:
            idx = rng.randrange(len(shrub_meshes))
            s = sc * (1.8 if idx < 2 else 2.6)
            sbuckets[idx].append(
                unreal.Transform(
                    unreal.Vector(x, y, z - smins[idx] * s - 16.0),
                    unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw),
                    unreal.Vector(s, s, s),
                )
            )
        for idx, sm in enumerate(shrub_meshes):
            make_ism_group(
                f"ISM_Shrub_{idx}", sm, sbuckets[idx], cast_shadow=True, collision=False
            )

    rock1 = unreal.load_asset(
        "/Game/CC0Import/models/moss_rocks/StaticMeshes/rock_moss_set_01_rock01.rock_moss_set_01_rock01"
    )
    rock2 = unreal.load_asset(
        "/Game/CC0Import/models/boulder_rock_2/StaticMeshes/boulder_rock_2.boulder_rock_2"
    )
    r1_t, r2_t = [], []
    for k, (x, y, z, sc, yaw) in enumerate(META["rocks"]):
        t = unreal.Transform(
            unreal.Vector(x, y, z - 28.0),
            unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw),
            unreal.Vector(sc * 1.75, sc * 1.75, sc * 1.45),
        )
        (r1_t if k % 2 == 0 else r2_t).append(t)
    if rock1:
        make_ism_group("ISM_Rocks_A", rock1, r1_t, cast_shadow=True, collision=True)
    if rock2:
        make_ism_group("ISM_Rocks_B", rock2, r2_t, cast_shadow=True, collision=True)

    log_mesh = unreal.load_asset(
        "/Game/CC0Import/models/fallen_log/StaticMeshes/fallen_log.fallen_log"
    )
    if log_mesh and META.get("logs"):
        lt = [
            unreal.Transform(
                unreal.Vector(x, y, z - 12.0),
                unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw),
                unreal.Vector(sc * 1.35, sc * 1.35, sc * 1.35),
            )
            for x, y, z, sc, yaw in META["logs"]
        ]
        make_ism_group("ISM_FallenLogs", log_mesh, lt, cast_shadow=True, collision=True)

    reed_mesh = unreal.load_asset(
        "/Game/Modular_Rural_Cabin/Meshes/Foliage/Cat_Tail.Cat_Tail"
    )
    if reed_mesh:
        rt = [
            unreal.Transform(
                unreal.Vector(x, y, z - 14.0),
                unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw),
                unreal.Vector(sc * 1.4, sc * 1.4, sc * 1.4),
            )
            for x, y, z, sc, yaw in META["reeds"]
        ]
        make_ism_group("ISM_Reeds", reed_mesh, rt, cast_shadow=False, collision=False)

    # 9. PlayerStart at Coastal Arrival Beach (facing forest canopy trail, Cessna + ocean behind!)
    sp_x, sp_y, sp_z = META["spawn_pos"]
    p1_x, p1_y, _ = META["trail_points"][1]
    ues = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem)
    ew = ues.get_editor_world()
    if ew:
        h_sp = unreal.SystemLibrary.line_trace_single(
            ew,
            unreal.Vector(sp_x, sp_y, sp_z + 2000.0),
            unreal.Vector(sp_x, sp_y, sp_z - 2000.0),
            unreal.TraceTypeQuery.ECC_VISIBILITY,
            True,
            [],
            unreal.DrawDebugTrace.NONE,
            True,
        )
        if h_sp:
            sp_z = h_sp.to_tuple()[5].z
    by_label = {a.get_actor_label(): a for a in eas.get_all_level_actors()}
    if "PlayerStart_Main" in by_label:
        ps = by_label["PlayerStart_Main"]
        ps.set_actor_location(unreal.Vector(sp_x, sp_y, sp_z + 92.0), False, False)
        spawn_yaw = look_at(
            unreal.Vector(sp_x, sp_y, sp_z), unreal.Vector(p1_x, p1_y, sp_z)
        ).yaw
        ps.set_actor_rotation(unreal.Rotator(roll=0.0, pitch=0.0, yaw=spawn_yaw), False)

    # 10. Bright Sunlit Emerald Morning Forest Atmosphere (reproducible v7 calibration!)
    if "Sun_Main" in by_label:
        s = by_label["Sun_Main"]
        s.set_actor_rotation(unreal.Rotator(roll=0.0, pitch=-38.0, yaw=122.0), False)
        sc_c = s.get_component_by_class(unreal.DirectionalLightComponent)
        sc_c.set_editor_property("intensity", 7.6)
        sc_c.set_editor_property(
            "light_color", unreal.Color(r=255, g=244, b=222, a=255)
        )
        sc_c.set_editor_property("mobility", unreal.ComponentMobility.MOVABLE)
    if "SkyLight_Main" in by_label:
        sk = by_label["SkyLight_Main"].get_component_by_class(unreal.SkyLightComponent)
        sk.set_editor_property("real_time_capture", False)
        sk.set_editor_property("mobility", unreal.ComponentMobility.MOVABLE)
        sk.set_editor_property("cast_shadows", False)
        sk.set_editor_property("intensity", 1.55)
        sk.set_editor_property("light_color", unreal.Color(r=220, g=236, b=255, a=255))
        sk.set_editor_property("lower_hemisphere_is_black", False)
        sk.set_editor_property(
            "lower_hemisphere_color", unreal.LinearColor(0.12, 0.16, 0.11, 1.0)
        )
        sk.set_editor_property("sky_distance_threshold", 150000.0)
        sk.recapture_sky()
    if "PPV_Main" in by_label:
        ppv = by_label["PPV_Main"]
        st = ppv.get_editor_property("settings")
        st.set_editor_property("override_auto_exposure_bias", True)
        st.set_editor_property("auto_exposure_bias", 0.05)
        ppv.set_editor_property("settings", st)
    if "Fog_Main" in by_label:
        fg = by_label["Fog_Main"].get_component_by_class(
            unreal.ExponentialHeightFogComponent
        )
        fg.set_editor_property("fog_density", 0.0045)
        fg.set_editor_property("fog_height_falloff", 0.18)
        fg.set_editor_property(
            "fog_inscattering_luminance", unreal.LinearColor(0.55, 0.66, 0.72, 1.0)
        )


def _w1_island_height():
    import importlib.util

    spec = importlib.util.spec_from_file_location(
        "generate_island_terrain",
        str(Path(PROJ_DIR) / "Tools" / "generate_island_terrain.py"),
    )
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod.island_height


def build_wave1_content(m: dict):
    """Wave 1 Turbo content (see Tools/expand_wave1_content.py, the in-place
    idempotent editor). Same labels and parameters so a rebuild keeps the
    pier lamps, East Ridge trail and overlook, and the mint house landmark."""
    island_height = _w1_island_height()
    shed_x, shed_y = -2600.0, 6200.0

    # 1. Three pier lamps on the shed pier with M3 repair spots at their bases.
    for i, (seg_k, side) in enumerate([(1, -95.0), (3, 95.0), (5, -95.0)]):
        top_z = WATER_Z + 115.2
        x = shed_x + side
        y = shed_y - 320.0 - seg_k * 200.0
        box(f"PierLamp_Base_{i}", x, y, top_z, top_z + 8.0, 40.0, 40.0, m["wood_ext"])
        box(
            f"PierLamp_Post_{i}",
            x,
            y,
            top_z + 8.0,
            top_z + 196.0,
            14.0,
            14.0,
            m["dark_slat"],
        )
        box(
            f"PierLamp_Collar_{i}",
            x,
            y,
            top_z + 188.0,
            top_z + 202.0,
            21.0,
            21.0,
            m["wood_ext"],
        )
        box(
            f"PierLamp_Glow_{i}",
            x,
            y,
            top_z + 204.0,
            top_z + 230.0,
            20.0,
            20.0,
            m["pier_lamp_off"],
            collision=False,
        )
        box(
            f"PierLamp_Cap_{i}",
            x,
            y,
            top_z + 230.0,
            top_z + 242.0,
            34.0,
            34.0,
            m["dark_slat"],
        )
        point_light(
            f"PierLamp_Light_{i}",
            x,
            y,
            top_z + 217.0,
            0.0,
            1500.0,
            (255, 182, 102),
            cast_shadows=False,
        )
        cls = unreal.load_class(
            None, "/Script/LakesideCottageUE.LakesideRepairSpotActor"
        )
        if cls is None:
            log("WARN: LakesideRepairSpotActor unavailable for pier lamps")
            continue
        toward_center = -48.0 if side > 0 else 48.0
        repair_x = x + toward_center
        repair_z = max(top_z, island_height(repair_x, y)) + 3.0
        repair = eas.spawn_actor_from_class(
            cls,
            unreal.Vector(repair_x, y, repair_z),
            unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0),
        )
        repair.set_actor_label(f"M3_Repair_PierLamp_{i}")
        repair.set_editor_property(
            "tags",
            [unreal.Name(f"M3_Repair_PierLamp_{i}"), unreal.Name("M3_Repair_PierLamp")],
        )
        repair.set_editor_property("SpotLabel", "栈桥灯座")

    # 2. East Ridge footpath: stepping stones, knee lamps, seeded dressing.
    dressing_paths = [
        "/Game/CC0Import/models/moss_rocks/StaticMeshes/rock_moss_set_01_rock01.rock_moss_set_01_rock01",
        "/Game/CC0Import/models/boulder_rock_1/StaticMeshes/boulder_rock_1.boulder_rock_1",
        "/Game/CC0Import/models/tree_stump/StaticMeshes/tree_stump.tree_stump",
        "/Game/CC0Import/models/shrub_meadow/StaticMeshes/shrub_03_a.shrub_03_a",
    ]
    dressing = []
    for pth in dressing_paths:
        mesh = unreal.load_asset(pth)
        dressing.append((pth, mesh.get_bounding_box().min.z if mesh else 0.0, mesh))
    rng_w1 = random.Random(20261225)
    samples = []
    total_along = 0.0
    for si in range(len(W1_TRAIL_POINTS) - 1):
        ax, ay = W1_TRAIL_POINTS[si]
        bx, by = W1_TRAIL_POINTS[si + 1]
        seg_len = math.hypot(bx - ax, by - ay)
        yaw = math.degrees(math.atan2(by - ay, bx - ax))
        n = max(1, int(seg_len / 170.0))
        for k in range(n):
            t = (k + 0.5) / n
            samples.append(
                (ax + (bx - ax) * t, ay + (by - ay) * t, yaw, total_along + seg_len * t)
            )
        total_along += seg_len
    next_lamp_at = 420.0
    lamp_side = 1.0
    for si, (x, y, yaw, along) in enumerate(samples):
        h = island_height(x, y)
        lat = 25.0 if si % 2 == 0 else -25.0
        na_x, na_y = -math.sin(math.radians(yaw)), math.cos(math.radians(yaw))
        box(
            f"EastRidge_PathStone_{si}",
            x + na_x * lat,
            y + na_y * lat,
            h - 6.0,
            h + 5.0,
            95.0,
            70.0,
            m["stone"],
            yaw=yaw + rng_w1.uniform(-4.0, 4.0),
        )
        if along >= next_lamp_at:
            lx, ly = x + na_x * 150.0 * lamp_side, y + na_y * 150.0 * lamp_side
            lh = island_height(lx, ly)
            cyl(
                f"EastRidge_LampPost_{si}",
                lx,
                ly,
                lh - 6.0,
                lh + 80.0,
                11.0,
                m["dark_slat"],
            )
            box(
                f"EastRidge_LampGlow_{si}",
                lx,
                ly,
                lh + 80.0,
                lh + 100.0,
                18.0,
                18.0,
                m["lamp_glow"],
                collision=False,
            )
            point_light(
                f"EastRidge_LampLight_{si}",
                lx,
                ly,
                lh + 104.0,
                7.0,
                650.0,
                (255, 182, 102),
                cast_shadows=False,
            )
            lamp_side *= -1.0
            next_lamp_at += 850.0
        side = 1.0 if (si % 2 == 0) else -1.0
        off = rng_w1.uniform(215.0, 330.0) * side
        dx, dy = x + na_x * off, y + na_y * off
        path, min_z, mesh = dressing[rng_w1.randrange(len(dressing))]
        if mesh is None:
            continue
        is_shrub = "shrub" in path
        scale = rng_w1.uniform(2.2, 3.0) if is_shrub else rng_w1.uniform(0.35, 0.8)
        dh = island_height(dx, dy)
        spawn_mesh(
            mesh,
            f"EastRidge_Dressing_{si}",
            unreal.Vector(dx, dy, dh - min_z * scale - 4.0),
            rot=unreal.Rotator(roll=0.0, pitch=0.0, yaw=rng_w1.uniform(0.0, 360.0)),
            scale=unreal.Vector(scale, scale, scale),
            no_collision=is_shrub,
        )

    # 3. Raised overlook platform with stair flight, rails, bench and lamp.
    cx, cy = W1_PLATFORM_CENTER
    half_x, half_y = W1_PLATFORM_SIZE_X / 2.0, W1_PLATFORM_SIZE_Y / 2.0
    deck_top = island_height(cx, cy) + 300.0
    box(
        "EastRidge_Platform_Deck",
        cx,
        cy,
        deck_top - 24.0,
        deck_top,
        W1_PLATFORM_SIZE_X,
        W1_PLATFORM_SIZE_Y,
        m["deck"],
    )
    for li, lx in enumerate((cx - 250.0, cx, cx + 250.0)):
        for lj, ly in enumerate((cy - 350.0, cy + 350.0)):
            box(
                f"EastRidge_PlatformLeg_{li}_{lj}",
                lx,
                ly,
                island_height(lx, ly) - 60.0,
                deck_top - 24.0,
                22.0,
                22.0,
                m["wood_ext"],
            )
    box(
        "EastRidge_PlatformBeamS",
        cx,
        cy - half_y + 12.0,
        deck_top - 44.0,
        deck_top - 24.0,
        W1_PLATFORM_SIZE_X,
        18.0,
        m["dark_slat"],
    )
    base_top = deck_top - 17 * 18.0
    for i in range(17):
        top = base_top + (i + 1) * 18.0
        box(
            f"EastRidge_Step_{i}",
            4900.0 + 38.0 * (i + 0.5),
            690.0,
            top - 130.0,
            top,
            38.0,
            220.0,
            m["deck"],
        )
    sign_h = island_height(4880.0, 700.0)
    box(
        "EastRidge_SignPost",
        4880.0,
        700.0,
        sign_h - 8.0,
        sign_h + 150.0,
        12.0,
        12.0,
        m["dark_slat"],
    )
    box(
        "EastRidge_SignBoardA",
        4880.0,
        700.0,
        sign_h + 118.0,
        sign_h + 138.0,
        110.0,
        26.0,
        m["wood_ext"],
        yaw=35.0,
    )
    box(
        "EastRidge_SignBoardB",
        4880.0,
        700.0,
        sign_h + 92.0,
        sign_h + 112.0,
        100.0,
        24.0,
        m["wood_ext"],
        yaw=-140.0,
    )

    def w1_railing(label, x0, y0, x1, y1):
        length = math.hypot(x1 - x0, y1 - y0)
        yaw = math.degrees(math.atan2(y1 - y0, x1 - x0))
        mx, my = 0.5 * (x0 + x1), 0.5 * (y0 + y1)
        box(
            f"{label}Top",
            mx,
            my,
            deck_top + 98.0,
            deck_top + 104.0,
            length,
            8.0,
            m["dark_slat"],
            yaw=yaw,
        )
        box(
            f"{label}Mid",
            mx,
            my,
            deck_top + 52.0,
            deck_top + 56.0,
            length,
            5.0,
            m["dark_slat"],
            yaw=yaw,
            collision=False,
        )
        n = max(2, int(length / 170.0) + 1)
        for pi in range(n):
            t = pi / (n - 1)
            box(
                f"{label}Post_{pi}",
                x0 + (x1 - x0) * t,
                y0 + (y1 - y0) * t,
                deck_top,
                deck_top + 98.0,
                9.0,
                9.0,
                m["dark_slat"],
            )

    # North rail leaves a 300cm gap at the centre for the Wave 2 north trail.
    w1_railing(
        "EastRidge_RailNW",
        cx - half_x + 8.0,
        cy + half_y - 8.0,
        cx - 150.0,
        cy + half_y - 8.0,
    )
    w1_railing(
        "EastRidge_RailNE",
        cx + 150.0,
        cy + half_y - 8.0,
        cx + half_x - 8.0,
        cy + half_y - 8.0,
    )
    w1_railing(
        "EastRidge_RailE",
        cx + half_x - 8.0,
        cy - half_y + 8.0,
        cx + half_x - 8.0,
        cy + half_y - 8.0,
    )
    w1_railing(
        "EastRidge_RailS",
        cx - 120.0,
        cy - half_y + 8.0,
        cx + half_x - 8.0,
        cy - half_y + 8.0,
    )
    bench_x = cx - half_x + 135.0
    box(
        "EastRidge_BenchSeat",
        bench_x,
        cy,
        deck_top + 42.0,
        deck_top + 50.0,
        55.0,
        480.0,
        m["deck"],
    )
    for bi, by in enumerate((cy - 190.0, cy + 190.0)):
        box(
            f"EastRidge_BenchLeg_{bi}",
            bench_x,
            by,
            deck_top,
            deck_top + 42.0,
            48.0,
            16.0,
            m["wood_ext"],
        )
    box(
        "EastRidge_BenchBack",
        bench_x + 34.0,
        cy,
        deck_top + 78.0,
        deck_top + 128.0,
        10.0,
        480.0,
        m["wood_ext"],
    )
    box(
        "EastRidge_BenchBackRail",
        bench_x + 34.0,
        cy,
        deck_top + 132.0,
        deck_top + 140.0,
        10.0,
        480.0,
        m["dark_slat"],
    )
    cyl(
        "EastRidge_Stool_0",
        cx - 130.0,
        cy - 330.0,
        deck_top,
        deck_top + 46.0,
        56.0,
        m["wood_ext"],
    )
    cyl(
        "EastRidge_Stool_1",
        cx - 130.0,
        cy + 330.0,
        deck_top,
        deck_top + 46.0,
        56.0,
        m["wood_ext"],
    )
    lamp_x, lamp_y = cx + half_x - 70.0, cy - half_y + 70.0
    cyl(
        "EastRidge_PlatformLampPost",
        lamp_x,
        lamp_y,
        deck_top,
        deck_top + 120.0,
        12.0,
        m["dark_slat"],
    )
    box(
        "EastRidge_PlatformLampGlow",
        lamp_x,
        lamp_y,
        deck_top + 120.0,
        deck_top + 146.0,
        20.0,
        20.0,
        m["lamp_glow"],
        collision=False,
    )
    point_light(
        "EastRidge_PlatformLampLight",
        lamp_x,
        lamp_y,
        deck_top + 150.0,
        10.0,
        800.0,
        (255, 182, 102),
        cast_shadows=False,
    )

    # 4. The far pavilion landmark is replaced by LakeHouse2 in
    #    build_wave2_content below (Wave 2, 2026-12-25).
    log("Built Wave 1 pier lamps, East Ridge trail and overlook")


def build_wave2_content(m: dict):
    """Wave 2 Turbo content (see Tools/expand_wave2_content.py, the in-place
    idempotent editor). Same labels and parameters so a rebuild keeps the
    LakeHouse2 stone and timber glass house, the shed rear warm window, the
    EastRidgeVeg ISM groups and the north trail to the rest terrace. The
    overlook north rail gap is built in build_wave1_content above."""
    island_height = _w1_island_height()
    warm_2700 = (255, 176, 96)
    warm_3000 = (255, 190, 118)

    def rect_light(label, x, y, z, yaw, width, height, intensity, color=warm_2700):
        a = eas.spawn_actor_from_class(
            unreal.RectLight,
            unreal.Vector(x, y, z),
            unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw),
        )
        a.set_actor_label(label)
        c = a.get_component_by_class(unreal.RectLightComponent)
        for prop in ("intensity", "source_width", "source_height", "cast_shadows"):
            val = {
                "intensity": intensity,
                "source_width": width,
                "source_height": height,
                "cast_shadows": False,
            }[prop]
            try:
                c.set_editor_property(prop, val)
            except Exception:
                pass
        try:
            c.set_editor_property(
                "light_color", unreal.Color(r=color[0], g=color[1], b=color[2], a=255)
            )
        except Exception:
            pass
        return a

    def dist_poly(x, y, pts):
        return _w1_dist_to_polyline(x, y, pts)

    # 1. Shed rear window retrofit: segmented back wall, frosted warm glass,
    #    2700K rect light inside, front window softened to the same material.
    shed_x, shed_y = -2600.0, 6200.0
    sz = island_height(shed_x, shed_y)
    for a in list(eas.get_all_level_actors()):
        if a.get_actor_label() == "Shed_WallBack":
            eas.destroy_actor(a)
    wy = shed_y + 215.0
    box(
        "Shed_WallBackL",
        shed_x - 167.5,
        wy,
        sz + 12.0,
        sz + 322.0,
        165.0,
        24.0,
        m["wood_ext"],
    )
    box(
        "Shed_WallBackR",
        shed_x + 167.5,
        wy,
        sz + 12.0,
        sz + 322.0,
        165.0,
        24.0,
        m["wood_ext"],
    )
    box(
        "Shed_WallBackSill",
        shed_x,
        wy,
        sz + 12.0,
        sz + 120.0,
        170.0,
        24.0,
        m["wood_ext"],
    )
    box(
        "Shed_WallBackLintel",
        shed_x,
        wy,
        sz + 250.0,
        sz + 322.0,
        170.0,
        24.0,
        m["wood_ext"],
    )
    box(
        "Shed_BackWin_Glass",
        shed_x,
        wy,
        sz + 122.0,
        sz + 248.0,
        166.0,
        8.0,
        m["shed_frosted"],
        collision=False,
    )
    box(
        "Shed_BackWin_FrameT",
        shed_x,
        wy + 14.0,
        sz + 246.0,
        sz + 256.0,
        190.0,
        10.0,
        m["dark_slat"],
    )
    box(
        "Shed_BackWin_FrameB",
        shed_x,
        wy + 14.0,
        sz + 114.0,
        sz + 124.0,
        190.0,
        10.0,
        m["dark_slat"],
    )
    box(
        "Shed_BackWin_FrameL",
        shed_x - 90.0,
        wy + 14.0,
        sz + 120.0,
        sz + 250.0,
        10.0,
        10.0,
        m["dark_slat"],
    )
    box(
        "Shed_BackWin_FrameR",
        shed_x + 90.0,
        wy + 14.0,
        sz + 120.0,
        sz + 250.0,
        10.0,
        10.0,
        m["dark_slat"],
    )
    box(
        "Shed_BackWin_MullV",
        shed_x,
        wy + 10.0,
        sz + 120.0,
        sz + 250.0,
        7.0,
        8.0,
        m["dark_slat"],
        collision=False,
    )
    box(
        "Shed_BackWin_MullH",
        shed_x,
        wy + 10.0,
        sz + 181.0,
        sz + 188.0,
        170.0,
        8.0,
        m["dark_slat"],
        collision=False,
    )
    box(
        "Shed_BackWin_SillBoard",
        shed_x,
        wy + 18.0,
        sz + 108.0,
        sz + 116.0,
        210.0,
        26.0,
        m["wood_ext"],
    )
    rect_light(
        "ShedRear_RectLight",
        shed_x,
        shed_y + 110.0,
        sz + 175.0,
        90.0,
        220.0,
        150.0,
        6.0,
        warm_2700,
    )
    point_light(
        "ShedRear_PointLight",
        shed_x,
        shed_y + 60.0,
        sz + 170.0,
        6.0,
        1200.0,
        warm_2700,
        cast_shadows=False,
    )
    front_found = False
    for a in eas.get_all_level_actors():
        if a.get_actor_label() == "Shed_WindowGlow":
            a.static_mesh_component.set_material(0, m["shed_frosted"])
            front_found = True
    fy = shed_y - 215.0
    if front_found:
        box(
            "Shed_FrontWin_FrameT",
            shed_x,
            fy - 10.0,
            sz + 231.0,
            sz + 239.0,
            195.0,
            8.0,
            m["dark_slat"],
        )
        box(
            "Shed_FrontWin_FrameB",
            shed_x,
            fy - 10.0,
            sz + 106.0,
            sz + 114.0,
            195.0,
            8.0,
            m["dark_slat"],
        )
        box(
            "Shed_FrontWin_MullV",
            shed_x,
            fy - 9.0,
            sz + 110.0,
            sz + 235.0,
            7.0,
            7.0,
            m["dark_slat"],
            collision=False,
        )
        box(
            "Shed_FrontWin_MullH",
            shed_x,
            fy - 9.0,
            sz + 169.0,
            sz + 176.0,
            175.0,
            7.0,
            m["dark_slat"],
            collision=False,
        )

    # 2. LakeHouse2 on the north-east terrace (replaces the Wave 1 pavilion).
    hx, hy = W2_HOUSE_POS
    samples = [
        island_height(hx + dx, hy + dy)
        for dx, dy in ((-300, -410), (300, -410), (-300, 410), (300, 410), (0, 0))
    ]
    floor_z = max(samples) + 24.0
    plinth_bottom = min(samples) - 140.0
    tanp = math.tan(math.radians(2.0))

    def roof_bottom(x):
        return floor_z + 338.0 + (x - hx) * tanp

    def seg_top(x):
        return roof_bottom(x) + 10.0

    west_x, east_x = hx - 290.0, hx + 290.0
    box(
        "LakeHouse2_Base",
        hx,
        hy,
        plinth_bottom,
        floor_z - 24.0,
        600.0,
        820.0,
        m["stone"],
    )
    box("LakeHouse2_Floor", hx, hy, floor_z - 24.0, floor_z, 580.0, 800.0, m["parquet"])
    terr_g = [
        island_height(hx - 570, hy - 420),
        island_height(hx - 570, hy + 420),
        island_height(hx - 290, hy - 420),
        island_height(hx - 290, hy + 420),
    ]
    deck_top = floor_z - 6.0
    box(
        "LakeHouse2_TerrSub",
        hx - 430,
        hy,
        min(terr_g) - 120.0,
        deck_top - 22.0,
        280.0,
        840.0,
        m["stone"],
    )
    box(
        "LakeHouse2_DeckWest",
        hx - 430,
        hy,
        deck_top - 22.0,
        deck_top,
        284.0,
        844.0,
        m["deck"],
    )
    for pi, py in enumerate((hy - 380.0, hy + 380.0)):
        box(
            f"LakeHouse2_TerrPost_{pi}",
            hx - 545,
            py,
            deck_top,
            floor_z + 292.0,
            20.0,
            20.0,
            m["dark_slat"],
        )
    box(
        "LakeHouse2_TerrBeam",
        hx - 545,
        hy,
        floor_z + 276.0,
        floor_z + 296.0,
        18.0,
        800.0,
        m["dark_slat"],
    )
    for ri, (ry0, ry1) in enumerate(
        ((hy - 420.0, hy - 120.0), (hy + 150.0, hy + 420.0))
    ):
        rlen, rcy = ry1 - ry0, 0.5 * (ry0 + ry1)
        box(
            f"LakeHouse2_RailTop_{ri}",
            hx - 558,
            rcy,
            deck_top + 92.0,
            deck_top + 100.0,
            8.0,
            rlen,
            m["dark_slat"],
        )
        box(
            f"LakeHouse2_RailMid_{ri}",
            hx - 558,
            rcy,
            deck_top + 50.0,
            deck_top + 54.0,
            5.0,
            rlen,
            m["dark_slat"],
            collision=False,
        )
        for pi in range(max(2, int(rlen / 150.0) + 1)):
            t = pi / (max(2, int(rlen / 150.0) + 1) - 1)
            box(
                f"LakeHouse2_RailPost_{ri}_{pi}",
                hx - 558,
                ry0 + rlen * t,
                deck_top,
                deck_top + 92.0,
                9.0,
                9.0,
                m["dark_slat"],
            )
    for si in range(2):
        sx_c = hx - 605.0 - si * 58.0
        g = island_height(sx_c, hy + 15.0)
        top = deck_top - 20.0 - si * 16.0
        box(
            f"LakeHouse2_TerrStep_{si}",
            sx_c,
            hy + 15.0,
            min(g, top) - 30.0,
            top,
            56.0,
            270.0,
            m["stone"],
        )
    for si, (px, py) in enumerate(
        ((hx - 780.0, hy + 30.0), (hx - 900.0, hy - 10.0), (hx - 1020.0, hy - 60.0))
    ):
        g = island_height(px, py)
        box(
            f"LakeHouse2_PathStoneW_{si}",
            px,
            py,
            g - 8.0,
            g + 5.0,
            120.0,
            85.0,
            m["stone"],
            yaw=-8.0 + si * 6.0,
        )
    box(
        "LakeHouse2_WestSill",
        west_x,
        hy,
        floor_z,
        floor_z + 12.0,
        28.0,
        800.0,
        m["wood_ext"],
    )
    box(
        "LakeHouse2_WestLintel",
        west_x,
        hy,
        floor_z + 322.0,
        seg_top(west_x),
        28.0,
        800.0,
        m["wood_ext"],
    )
    for mi, (my0, my1) in enumerate(
        ((-400.0, -374.0), (-140.0, -114.0), (114.0, 140.0), (374.0, 400.0))
    ):
        box(
            f"LakeHouse2_WestMull_{mi}",
            west_x,
            hy + 0.5 * (my0 + my1),
            floor_z + 12.0,
            floor_z + 322.0,
            28.0,
            my1 - my0,
            m["dark_slat"],
        )
    for gi, (gy0, gy1) in enumerate(
        ((-374.0, -140.0), (-114.0, 114.0), (140.0, 374.0))
    ):
        box(
            f"LakeHouse2_MainGlass_{gi}",
            west_x,
            hy + 0.5 * (gy0 + gy1),
            floor_z + 14.0,
            floor_z + 320.0,
            5.0,
            (gy1 - gy0) - 4.0,
            m["glass"],
            collision=False,
        )
    box(
        "LakeHouse2_EastS1",
        east_x,
        hy - 245.0,
        floor_z,
        seg_top(east_x),
        26.0,
        310.0,
        m["wood_ext"],
    )
    box(
        "LakeHouse2_EastS2",
        east_x,
        hy + 255.0,
        floor_z,
        seg_top(east_x),
        26.0,
        290.0,
        m["wood_ext"],
    )
    box(
        "LakeHouse2_EastSill",
        east_x,
        hy + 10.0,
        floor_z,
        floor_z + 150.0,
        26.0,
        200.0,
        m["wood_ext"],
    )
    box(
        "LakeHouse2_EastHead",
        east_x,
        hy + 10.0,
        floor_z + 245.0,
        seg_top(east_x),
        26.0,
        200.0,
        m["wood_ext"],
    )
    box(
        "LakeHouse2_EastWinGlass",
        east_x,
        hy + 10.0,
        floor_z + 152.0,
        floor_z + 243.0,
        5.0,
        192.0,
        m["glass"],
        collision=False,
    )
    box(
        "LakeHouse2_EastWinSill",
        east_x - 4.0,
        hy + 10.0,
        floor_z + 144.0,
        floor_z + 152.0,
        34.0,
        216.0,
        m["dark_slat"],
    )
    box(
        "LakeHouse2_EastWinHead",
        east_x - 4.0,
        hy + 10.0,
        floor_z + 243.0,
        floor_z + 251.0,
        34.0,
        216.0,
        m["dark_slat"],
    )
    syth = hy - 400.0
    box(
        "LakeHouse2_SouthPierW",
        hx - 260.0,
        syth,
        floor_z,
        seg_top(hx - 260.0),
        60.0,
        26.0,
        m["wood_ext"],
    )
    box(
        "LakeHouse2_SouthPierM",
        hx + 10.0,
        syth,
        floor_z,
        seg_top(hx + 10.0),
        160.0,
        26.0,
        m["wood_ext"],
    )
    box(
        "LakeHouse2_SouthPierE",
        hx + 245.0,
        syth,
        floor_z,
        seg_top(hx + 245.0),
        90.0,
        26.0,
        m["wood_ext"],
    )
    box(
        "LakeHouse2_SouthWinSill",
        hx - 150.0,
        syth,
        floor_z,
        floor_z + 120.0,
        160.0,
        26.0,
        m["wood_ext"],
    )
    box(
        "LakeHouse2_SouthWinHead",
        hx - 150.0,
        syth,
        floor_z + 245.0,
        seg_top(hx - 150.0),
        160.0,
        26.0,
        m["wood_ext"],
    )
    box(
        "LakeHouse2_SouthDoorHead",
        hx + 145.0,
        syth,
        floor_z + 220.0,
        seg_top(hx + 145.0),
        110.0,
        26.0,
        m["wood_ext"],
    )
    box(
        "LakeHouse2_DoorSlab",
        hx + 145.0,
        syth + 8.0,
        floor_z + 2.0,
        floor_z + 218.0,
        104.0,
        8.0,
        m["dark_slat"],
    )
    box(
        "LakeHouse2_DoorHandle",
        hx + 188.0,
        syth - 6.0,
        floor_z + 102.0,
        floor_z + 114.0,
        8.0,
        10.0,
        m["dark_slat"],
    )
    box(
        "LakeHouse2_SouthWinGlass",
        hx - 150.0,
        syth,
        floor_z + 122.0,
        floor_z + 243.0,
        154.0,
        5.0,
        m["glass"],
        collision=False,
    )
    box(
        "LakeHouse2_SouthWinFrameB",
        hx - 150.0,
        syth - 14.0,
        floor_z + 116.0,
        floor_z + 124.0,
        172.0,
        8.0,
        m["dark_slat"],
    )
    box(
        "LakeHouse2_SouthWinFrameT",
        hx - 150.0,
        syth - 14.0,
        floor_z + 241.0,
        floor_z + 249.0,
        172.0,
        8.0,
        m["dark_slat"],
    )
    box(
        "LakeHouse2_SouthWinMullV",
        hx - 150.0,
        syth - 14.0,
        floor_z + 120.0,
        floor_z + 245.0,
        8.0,
        8.0,
        m["dark_slat"],
    )
    nyth = hy + 400.0
    box(
        "LakeHouse2_NorthPierW",
        hx - 250.0,
        nyth,
        floor_z,
        seg_top(hx - 250.0),
        80.0,
        26.0,
        m["wood_ext"],
    )
    box(
        "LakeHouse2_NorthPierE1",
        hx - 53.0,
        nyth,
        floor_z,
        seg_top(hx - 53.0),
        194.0,
        26.0,
        m["wood_ext"],
    )
    box(
        "LakeHouse2_NorthPierE2",
        hx + 193.0,
        nyth,
        floor_z,
        seg_top(hx + 193.0),
        194.0,
        26.0,
        m["wood_ext"],
    )
    box(
        "LakeHouse2_NorthWinSill",
        hx - 180.0,
        nyth,
        floor_z,
        floor_z + 110.0,
        60.0,
        26.0,
        m["wood_ext"],
    )
    box(
        "LakeHouse2_NorthWinHead",
        hx - 180.0,
        nyth,
        floor_z + 255.0,
        seg_top(hx - 180.0),
        60.0,
        26.0,
        m["wood_ext"],
    )
    box(
        "LakeHouse2_NorthWinGlass",
        hx - 180.0,
        nyth,
        floor_z + 112.0,
        floor_z + 253.0,
        54.0,
        5.0,
        m["glass"],
        collision=False,
    )
    box(
        "LakeHouse2_NorthWinFrame",
        hx - 180.0,
        nyth + 14.0,
        floor_z + 108.0,
        floor_z + 257.0,
        8.0,
        8.0,
        m["dark_slat"],
    )
    chim_x, chim_y = hx + 180.0, hy + 200.0
    box(
        "LakeHouse2_Chimney",
        chim_x,
        chim_y,
        plinth_bottom,
        floor_z + 462.0,
        180.0,
        180.0,
        m["stone"],
    )
    box(
        "LakeHouse2_ChimneyCap",
        chim_x,
        chim_y,
        floor_z + 462.0,
        floor_z + 480.0,
        220.0,
        220.0,
        m["dark_slat"],
    )
    box(
        "LakeHouse2_Firebox",
        chim_x - 94.0,
        chim_y,
        floor_z + 8.0,
        floor_z + 112.0,
        10.0,
        104.0,
        m["dark_slat"],
    )
    box(
        "LakeHouse2_FireGlow",
        chim_x - 102.0,
        chim_y,
        floor_z + 14.0,
        floor_z + 46.0,
        6.0,
        58.0,
        m["fire_glow"],
        collision=False,
    )
    box(
        "LakeHouse2_Mantel",
        chim_x - 102.0,
        chim_y,
        floor_z + 114.0,
        floor_z + 132.0,
        28.0,
        156.0,
        m["wood_ext"],
    )
    roof_cx = hx - 60.0
    rb_c = roof_bottom(roof_cx)
    box(
        "LakeHouse2_Roof",
        roof_cx,
        hy,
        rb_c,
        rb_c + 18.0,
        1160.0,
        1040.0,
        m["roof"],
        pitch=-2.0,
    )
    for fi, (fx, fy2, fsx, fsy) in enumerate(
        (
            (hx - 640.0, hy, 12.0, 1040.0),
            (hx + 520.0, hy, 12.0, 1040.0),
            (roof_cx, hy + 520.0, 1160.0, 12.0),
            (roof_cx, hy - 520.0, 1160.0, 12.0),
        )
    ):
        fz = roof_bottom(fx) + 4.0
        box(
            f"LakeHouse2_Fascia_{fi}",
            fx,
            fy2,
            fz - 16.0,
            fz + 20.0,
            fsx,
            fsy,
            m["dark_slat"],
            pitch=-2.0,
        )
    ceil_cx = hx - 465.0
    box(
        "LakeHouse2_EaveCeil",
        ceil_cx,
        hy,
        roof_bottom(ceil_cx) - 9.0,
        roof_bottom(ceil_cx) - 1.0,
        350.0,
        980.0,
        m["wood_ceil"],
        pitch=-2.0,
        collision=False,
    )
    box(
        "LakeHouse2_Ceil",
        hx,
        hy,
        roof_bottom(hx) - 9.0,
        roof_bottom(hx) - 1.0,
        580.0,
        800.0,
        m["wood_ceil"],
        pitch=-2.0,
        collision=False,
    )
    box(
        "LakeHouse2_InCabinet",
        hx + 218.0,
        hy - 180.0,
        floor_z,
        floor_z + 72.0,
        96.0,
        340.0,
        m["wood_ext"],
    )
    box(
        "LakeHouse2_InCabinetTop",
        hx + 212.0,
        hy - 180.0,
        floor_z + 72.0,
        floor_z + 80.0,
        110.0,
        356.0,
        m["dark_slat"],
    )
    box(
        "LakeHouse2_InTable",
        hx - 20.0,
        hy - 60.0,
        floor_z + 70.0,
        floor_z + 78.0,
        280.0,
        118.0,
        m["wood_ext"],
    )
    for li, (lx, ly) in enumerate(
        (
            (hx - 135.0, hy - 105.0),
            (hx + 95.0, hy - 105.0),
            (hx - 135.0, hy - 15.0),
            (hx + 95.0, hy - 15.0),
        )
    ):
        box(
            f"LakeHouse2_InTableLeg_{li}",
            lx,
            ly,
            floor_z,
            floor_z + 70.0,
            14.0,
            14.0,
            m["dark_slat"],
        )
    for ci, (cxm, cym) in enumerate(
        (
            (hx - 20.0, hy - 155.0),
            (hx - 20.0, hy + 35.0),
            (hx - 165.0, hy - 60.0),
            (hx + 125.0, hy - 60.0),
        )
    ):
        box(
            f"LakeHouse2_InChair_{ci}",
            cxm,
            cym,
            floor_z + 40.0,
            floor_z + 48.0,
            62.0,
            54.0,
            m["wood_ext"],
        )
    for si in range(9):
        box(
            f"LakeHouse2_InSlat_{si}",
            hx - 60.0,
            hy - 300.0 + si * 30.0,
            floor_z,
            floor_z + 238.0,
            7.0,
            10.0,
            m["dark_slat"],
            collision=False,
        )
    box(
        "LakeHouse2_InSofaSeat",
        hx - 150.0,
        hy + 235.0,
        floor_z + 34.0,
        floor_z + 56.0,
        190.0,
        80.0,
        m["wood_ext"],
    )
    box(
        "LakeHouse2_InSofaBack",
        hx - 58.0,
        hy + 235.0,
        floor_z + 56.0,
        floor_z + 118.0,
        14.0,
        220.0,
        m["wood_ext"],
    )
    cyl(
        "LakeHouse2_PendantRod",
        hx - 20.0,
        hy - 60.0,
        floor_z + 252.0,
        floor_z + 322.0,
        5.0,
        m["dark_slat"],
        collision=False,
    )
    box(
        "LakeHouse2_PendantGlow",
        hx - 20.0,
        hy - 60.0,
        floor_z + 230.0,
        floor_z + 252.0,
        36.0,
        36.0,
        m["lamp_glow"],
        collision=False,
    )
    rect_light(
        "LakeHouse2_LightRect",
        hx - 170.0,
        hy,
        floor_z + 245.0,
        180.0,
        640.0,
        240.0,
        9.0,
        warm_2700,
    )
    point_light(
        "LakeHouse2_LightPendant",
        hx - 20.0,
        hy - 60.0,
        floor_z + 228.0,
        16.0,
        1500.0,
        warm_2700,
        cast_shadows=False,
    )
    point_light(
        "LakeHouse2_LightFire",
        hx + 40.0,
        hy + 200.0,
        floor_z + 90.0,
        10.0,
        1200.0,
        warm_2700,
        cast_shadows=False,
    )
    step_g = island_height(hx + 145.0, hy - 445.0)
    box(
        "LakeHouse2_EntryStep",
        hx + 145.0,
        hy - 432.0,
        step_g - 16.0,
        floor_z - 10.0,
        190.0,
        76.0,
        m["stone"],
    )
    for pi, (px, py, pyaw) in enumerate(
        ((hx + 150.0, hy - 500.0, -6.0), (hx + 185.0, hy - 545.0, 12.0))
    ):
        g = island_height(px, py)
        box(
            f"LakeHouse2_EntryStone_{pi}",
            px,
            py,
            g - 8.0,
            g + 5.0,
            190.0,
            130.0,
            m["stone"],
            yaw=pyaw,
        )
    log(f"Built Wave 2 LakeHouse2 floor={floor_z:.1f} plinthBottom={plinth_bottom:.1f}")

    # 3. North trail from the overlook to the rest terrace.
    rng_w2 = random.Random(20261226)
    samples2 = []
    total2 = 0.0
    for si in range(len(W2_NORTH_TRAIL_POINTS) - 1):
        ax, ay = W2_NORTH_TRAIL_POINTS[si]
        bx, by = W2_NORTH_TRAIL_POINTS[si + 1]
        seg_len = math.hypot(bx - ax, by - ay)
        yaw = math.degrees(math.atan2(by - ay, bx - ax))
        n = max(1, int(seg_len / 170.0))
        for k in range(n):
            t = (k + 0.5) / n
            samples2.append(
                (ax + (bx - ax) * t, ay + (by - ay) * t, yaw, total2 + seg_len * t)
            )
        total2 += seg_len
    next_lamp_at, lamp_side = 420.0, 1.0
    for si, (x, y, yaw, along) in enumerate(samples2):
        h = island_height(x, y)
        lat = 25.0 if si % 2 == 0 else -25.0
        na_x, na_y = -math.sin(math.radians(yaw)), math.cos(math.radians(yaw))
        box(
            f"NorthTrail_Gravel_{si}",
            x + na_x * lat,
            y + na_y * lat,
            h - 12.0,
            h - 2.0,
            135.0,
            105.0,
            m["trail"],
            yaw=yaw + rng_w2.uniform(-4.0, 4.0),
            collision=False,
        )
        box(
            f"NorthTrail_Stone_{si}",
            x + na_x * lat,
            y + na_y * lat,
            h - 8.0,
            h + 5.0,
            95.0,
            70.0,
            m["stone"],
            yaw=yaw + rng_w2.uniform(-4.0, 4.0),
        )
        if along >= next_lamp_at:
            lx, ly = x + na_x * 150.0 * lamp_side, y + na_y * 150.0 * lamp_side
            lh = island_height(lx, ly)
            cyl(
                f"NorthTrail_LampPost_{si}",
                lx,
                ly,
                lh - 6.0,
                lh + 80.0,
                11.0,
                m["dark_slat"],
            )
            box(
                f"NorthTrail_LampGlow_{si}",
                lx,
                ly,
                lh + 80.0,
                lh + 100.0,
                18.0,
                18.0,
                m["lamp_glow"],
                collision=False,
            )
            point_light(
                f"NorthTrail_LampLight_{si}",
                lx,
                ly,
                lh + 104.0,
                7.0,
                650.0,
                warm_3000,
                cast_shadows=False,
            )
            lamp_side *= -1.0
            next_lamp_at += 850.0
    rx, ry = W2_REST_TERRACE_POS
    rg = island_height(rx, ry)
    box("NorthRest_Terrace", rx, ry, rg - 24.0, rg + 18.0, 440.0, 330.0, m["stone"])
    box(
        "NorthRest_BenchSeat",
        rx - 150.0,
        ry,
        rg + 18.0,
        rg + 62.0,
        58.0,
        300.0,
        m["deck"],
    )
    for bi, by in enumerate((ry - 110.0, ry + 110.0)):
        box(
            f"NorthRest_BenchLeg_{bi}",
            rx - 150.0,
            by,
            rg + 18.0,
            rg + 44.0,
            50.0,
            16.0,
            m["wood_ext"],
        )
    box(
        "NorthRest_BenchBack",
        rx - 112.0,
        ry,
        rg + 80.0,
        rg + 130.0,
        10.0,
        300.0,
        m["wood_ext"],
    )
    # Backrest posts run from the stone terrace through behind the seat up
    # into the back board, so nothing floats.
    for pi, py in enumerate((ry - 110.0, ry, ry + 110.0)):
        box(
            f"NorthRest_BenchPost_{pi}",
            rx - 112.0,
            py,
            rg + 18.0,
            rg + 132.0,
            14.0,
            14.0,
            m["wood_ext"],
        )
    cyl(
        "NorthRest_Stool_0",
        rx + 60.0,
        ry - 100.0,
        rg + 18.0,
        rg + 64.0,
        56.0,
        m["wood_ext"],
    )
    cyl(
        "NorthRest_Stool_1",
        rx + 60.0,
        ry + 100.0,
        rg + 18.0,
        rg + 64.0,
        56.0,
        m["wood_ext"],
    )
    box(
        "NorthRest_SignPost",
        rx + 190.0,
        ry + 120.0,
        rg - 8.0,
        rg + 150.0,
        12.0,
        12.0,
        m["dark_slat"],
    )
    box(
        "NorthRest_SignBoard",
        rx + 190.0,
        ry + 120.0,
        rg + 112.0,
        rg + 134.0,
        115.0,
        26.0,
        m["wood_ext"],
        yaw=215.0,
    )
    log(f"Built Wave 2 north trail length={total2:.0f} stones={len(samples2)}")

    # 4. EastRidgeVeg directed ISM groups (same zones, targets and clearances
    #    as expand_wave2_content.py; pines stay out via _wave1_clear_zone).
    def _w2_dist_seg(x, y, ax, ay, bx, by):
        vx, vy = bx - ax, by - ay
        len2 = vx * vx + vy * vy
        tt = (
            0.0
            if len2 < 1e-6
            else max(0.0, min(1.0, ((x - ax) * vx + (y - ay) * vy) / len2))
        )
        return math.hypot(x - (ax + vx * tt), y - (ay + vy * tt))

    def _w2_in_house_cam(x, y):
        if _w2_dist_seg(x, y, 3060.0, 3350.0, 4310.0, 3800.0) >= 320.0:
            return False
        return math.hypot(x - 3060.0, y - 3350.0) < 750.0

    def _w2_in_rest_view(x, y):
        if x >= rx:
            return False
        return _w2_dist_seg(x, y, rx, ry, -2600.0, 6200.0) < 430.0

    def veg_rejected(x, y, high):
        h = island_height(x, y)
        if h <= WATER_Z + 40.0 or h > 900.0:
            return True
        if (
            dist_poly(x, y, W1_TRAIL_POINTS) < 150.0
            or dist_poly(x, y, W2_NORTH_TRAIL_POINTS) < 150.0
        ):
            return True
        pcx, pcy = W1_PLATFORM_CENTER
        if (
            abs(x - pcx) < W1_PLATFORM_SIZE_X / 2.0 + 90.0
            and abs(y - pcy) < W1_PLATFORM_SIZE_Y / 2.0 + 90.0
        ):
            return True
        if hx - 1150.0 < x < hx + 430.0 and hy - 560.0 < y < hy + 560.0:
            return True
        if math.hypot(x - rx, y - ry) < 320.0:
            return True
        if _w2_in_house_cam(x, y):
            return True
        if high and _w2_in_rest_view(x, y):
            return True
        if high:
            dx, dy = x - pcx, y - pcy
            dist = math.hypot(dx, dy)
            if 0.0 < dist < W1_VIEW_WEDGE_RANGE:
                wx, wyv = -4000.0 - pcx, 2900.0 - pcy
                if (dx * wx + dy * wyv) / (dist * math.hypot(wx, wyv)) > math.cos(
                    math.radians(26.0)
                ):
                    return True
        return False

    rng_v = random.Random(20261227)

    def veg_on_poly(pts):
        segs, tot = [], 0.0
        for i in range(len(pts) - 1):
            ln = math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1])
            segs.append((pts[i], pts[i + 1], ln, tot))
            tot += ln
        pick = rng_v.uniform(0.0, tot)
        for (ax, ay), (bx, by), ln, start in segs:
            if start <= pick <= start + ln:
                t = 0.0 if ln < 1e-6 else (pick - start) / ln
                yaw = math.degrees(math.atan2(by - ay, bx - ax))
                off = rng_v.uniform(160.0, 720.0) * rng_v.choice((-1.0, 1.0))
                return ax + (bx - ax) * t - math.sin(math.radians(yaw)) * off, ay + (
                    by - ay
                ) * t + math.cos(math.radians(yaw)) * off
        return pts[0]

    def veg_point():
        r = rng_v.random()
        if r < 0.38:
            return veg_on_poly(W1_TRAIL_POINTS)
        if r < 0.63:
            return veg_on_poly(W2_NORTH_TRAIL_POINTS)
        if r < 0.81:
            ang, rad = rng_v.uniform(0.0, math.tau), rng_v.uniform(620.0, 1350.0)
            return W1_PLATFORM_CENTER[0] + math.cos(ang) * rad, W1_PLATFORM_CENTER[
                1
            ] + math.sin(ang) * rad
        ang, rad = rng_v.uniform(0.0, math.tau), rng_v.uniform(780.0, 1500.0)
        return hx + math.cos(ang) * rad, hy + math.sin(ang) * rad

    veg_groups = [
        (
            "EastRidgeVeg_Grass1",
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/Grass_Patch_1.Grass_Patch_1",
            150.0,
            False,
            False,
            300,
        ),
        (
            "EastRidgeVeg_Grass2",
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/Grass_Patch_2.Grass_Patch_2",
            150.0,
            False,
            False,
            300,
        ),
        (
            "EastRidgeVeg_Grass3",
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/Grass_Patch_Long.Grass_Patch_Long",
            170.0,
            False,
            False,
            260,
        ),
        (
            "EastRidgeVeg_Bush1",
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/Bush_1.Bush_1",
            175.0,
            True,
            False,
            28,
        ),
        (
            "EastRidgeVeg_ShrubSingle",
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/Shrubs_1_Single.Shrubs_1_Single",
            160.0,
            True,
            False,
            24,
        ),
        (
            "EastRidgeVeg_MossRock",
            "/Game/CC0Import/models/moss_rocks/StaticMeshes/rock_moss_set_01_rock01.rock_moss_set_01_rock01",
            115.0,
            False,
            True,
            26,
        ),
        (
            "EastRidgeVeg_Boulder",
            "/Game/CC0Import/models/boulder_rock_1/StaticMeshes/boulder_rock_1.boulder_rock_1",
            115.0,
            False,
            True,
            24,
        ),
        (
            "EastRidgeVeg_CC0Shrub",
            "/Game/CC0Import/models/shrub_meadow/StaticMeshes/shrub_03_a.shrub_03_a",
            170.0,
            True,
            False,
            20,
        ),
    ]
    for label, path, target_w, high, collision, target_n in veg_groups:
        mesh = unreal.load_asset(path)
        if mesh is None:
            continue
        bb = mesh.get_bounding_box()
        width = max(10.0, bb.max.x - bb.min.x, bb.max.y - bb.min.y)
        transforms = []
        attempts = 0
        while len(transforms) < target_n and attempts < target_n * 30:
            attempts += 1
            x, y = veg_point()
            if veg_rejected(x, y, high):
                continue
            s = max(0.5, min(2.8, target_w / width * rng_v.uniform(0.75, 1.3)))
            hh = island_height(x, y)
            transforms.append(
                unreal.Transform(
                    unreal.Vector(x, y, hh - bb.min.z * s - 5.0),
                    unreal.Rotator(roll=0.0, pitch=0.0, yaw=rng_v.uniform(0.0, 360.0)),
                    unreal.Vector(s, s, s),
                )
            )
        make_ism_group(label, mesh, transforms, cast_shadow=high, collision=collision)
        log(f"Wave2 veg {label}: {len(transforms)} instances")
    # Obstruction post-pass (mirrors clear_wave2_obstructions in expand).
    _lamps = []
    for _a in eas.get_all_level_actors():
        if _a.get_actor_label().startswith(
            (
                "EastRidge_LampPost_",
                "NorthTrail_LampPost_",
                "EastRidge_PlatformLampPost",
            )
        ):
            _loc = _a.get_actor_location()
            _lamps.append((_loc.x, _loc.y))

    def _near_lamp(x, y, radius=130.0):
        return any(math.hypot(x - lx, y - ly) < radius for lx, ly in _lamps)

    _stones = []
    for _a in eas.get_all_level_actors():
        if _a.get_actor_label().startswith(
            ("LakeHouse2_PathStoneW_", "LakeHouse2_EntryStone_")
        ):
            _loc = _a.get_actor_location()
            _stones.append((_loc.x, _loc.y))

    def _near_stone(x, y, radius=110.0):
        return any(math.hypot(x - sx2, y - sy2) < radius for sx2, sy2 in _stones)

    for _actor in list(eas.get_all_level_actors()):
        if _actor.get_actor_label().startswith("EastRidge_Dressing_"):
            _loc = _actor.get_actor_location()
            if _near_lamp(_loc.x, _loc.y, 140.0):
                eas.destroy_actor(_actor)
    for _actor in eas.get_all_level_actors():
        _lbl = _actor.get_actor_label()
        _is_pine = _lbl.startswith("ISM_Pine_")
        _is_veg = _lbl.startswith("EastRidgeVeg_")
        _is_shrub = _lbl.startswith("ISM_Shrub")
        _is_grass = _lbl.startswith("ISM_Grass_")
        if not (_is_pine or _is_veg or _is_shrub or _is_grass):
            continue
        _comps = _actor.get_components_by_class(unreal.InstancedStaticMeshComponent)
        if not _comps:
            continue
        _ism = _comps[0]
        _doomed = []
        for _idx in range(_ism.get_instance_count()):
            try:
                _tr = _ism.get_instance_transform(_idx, False)
            except Exception:
                continue
            _px, _py = _tr.translation.x, _tr.translation.y
            _bad = False
            if _is_pine and (_w2_in_rest_view(_px, _py) or _near_lamp(_px, _py)):
                _bad = True
            if _is_veg and (_w2_in_house_cam(_px, _py) or _near_lamp(_px, _py)):
                _bad = True
            if (
                _is_veg
                and _lbl
                in (
                    "EastRidgeVeg_Bush1",
                    "EastRidgeVeg_ShrubSingle",
                    "EastRidgeVeg_CC0Shrub",
                )
                and _w2_in_rest_view(_px, _py)
            ):
                _bad = True
            if _is_shrub and (_w2_in_rest_view(_px, _py) or _w2_in_house_cam(_px, _py)):
                _bad = True
            if _is_grass and _w2_in_house_cam(_px, _py):
                _bad = True
            if (_is_grass or _lbl.startswith("EastRidgeVeg_Grass")) and _near_stone(
                _px, _py
            ):
                _bad = True
            if _bad:
                _doomed.append(_idx)
        for _idx in sorted(_doomed, reverse=True):
            _ism.remove_instance(_idx)
        if _doomed:
            log(f"Wave2 obstructions {_lbl}: cleared {len(_doomed)}")
    log("Built Wave 2 shed rear window, LakeHouse2, north trail and EastRidgeVeg")


def _w3_dist_to_polyline(x, y, pts):
    best = 1e18
    for i in range(len(pts) - 1):
        ax, ay = pts[i]
        bx, by = pts[i + 1]
        vx, vy = bx - ax, by - ay
        len2 = vx * vx + vy * vy
        t = (
            0.0
            if len2 < 1e-6
            else max(0.0, min(1.0, ((x - ax) * vx + (y - ay) * vy) / len2))
        )
        best = min(best, math.hypot(x - (ax + vx * t), y - (ay + vy * t)))
    return best


def _w3_dist_to_segment(x, y, ax, ay, bx, by):
    vx, vy = bx - ax, by - ay
    len2 = vx * vx + vy * vy
    t = (
        0.0
        if len2 < 1e-6
        else max(0.0, min(1.0, ((x - ax) * vx + (y - ay) * vy) / len2))
    )
    return math.hypot(x - (ax + vx * t), y - (ay + vy * t))


def _w3_polyline_samples(pts, step):
    total = 0.0
    out = []
    for i in range(len(pts) - 1):
        ax, ay = pts[i]
        bx, by = pts[i + 1]
        seg_len = math.hypot(bx - ax, by - ay)
        yaw = math.degrees(math.atan2(by - ay, bx - ax))
        n = max(1, int(seg_len / step))
        for k in range(n):
            t = (k + 0.5) / n
            out.append(
                (ax + (bx - ax) * t, ay + (by - ay) * t, yaw, total + seg_len * t)
            )
        total += seg_len
    return out, total


def _w3_trail_profile(pts):
    samples, total = _w3_polyline_samples(pts, W3_TRAIL_SAMPLE_STEP)
    raw = [(x, y, yaw, along, island_height(x, y)) for x, y, yaw, along in samples]
    n = len(raw)
    sm = [r[4] for r in raw]
    for _ in range(2):
        prev = sm[:]
        for i in range(n):
            sm[i] = (
                0.25 * prev[max(0, i - 1)]
                + 0.5 * prev[i]
                + 0.25 * prev[min(n - 1, i + 1)]
            )
    for _ in range(80):
        for i in range(1, n):
            d = max(
                1.0, math.hypot(raw[i][0] - raw[i - 1][0], raw[i][1] - raw[i - 1][1])
            )
            lim = W3_TREAD_MAX_GRADE * d
            dz = sm[i] - sm[i - 1]
            if dz > lim:
                sm[i] = sm[i - 1] + lim
            elif dz < -lim:
                sm[i] = sm[i - 1] - lim
        for i in range(n - 2, -1, -1):
            d = max(
                1.0, math.hypot(raw[i + 1][0] - raw[i][0], raw[i + 1][1] - raw[i][1])
            )
            lim = W3_TREAD_MAX_GRADE * d
            dz = sm[i] - sm[i + 1]
            if dz > lim:
                sm[i] = sm[i + 1] + lim
            elif dz < -lim:
                sm[i] = sm[i + 1] - lim
    out = []
    for i, r in enumerate(raw):
        board = r[4] < WATER_Z + 120.0 or abs(r[4] - sm[i]) > 28.0
        out.append((r[0], r[1], r[2], r[3], r[4], sm[i], board))
    return out, total


def _w3_find_actor(label):
    matches = [a for a in eas.get_all_level_actors() if a.get_actor_label() == label]
    return matches[0] if len(matches) == 1 else None


def _w3_set_light_contract():
    for label, intensity, color in W3_LIGHT_CONTRACT:
        actor = _w3_find_actor(label)
        if actor is None:
            continue
        comp = actor.get_component_by_class(unreal.PointLightComponent)
        if comp is None:
            comp = actor.get_component_by_class(unreal.RectLightComponent)
        if comp is None:
            raise RuntimeError(f"{label} has no point/rect light component")
        comp.set_editor_property("intensity", intensity)
        comp.set_editor_property(
            "light_color", unreal.Color(r=color[0], g=color[1], b=color[2], a=255)
        )
        log(f"Wave3 light contract {label} intensity={intensity} color={color}")


def _w3_spawn_mesh_grounded(label, mesh_path, x, y, floor_z, yaw, target_width):
    mesh = unreal.load_asset(mesh_path)
    if mesh is None:
        raise RuntimeError(f"Required furniture mesh missing: {mesh_path}")
    bb = mesh.get_bounding_box()
    width = max(10.0, bb.max.x - bb.min.x, bb.max.y - bb.min.y)
    s = target_width / width
    loc = unreal.Vector(x, y, floor_z - bb.min.z * s)
    actor = spawn_mesh(
        mesh,
        label,
        loc,
        rot=unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw),
        scale=unreal.Vector(s, s, s),
    )
    if actor is None:
        raise RuntimeError(f"failed to place {label}")
    log(f"Wave3 placed {label} scale={s:.3f} baseZ={loc.z:.1f} floorZ={floor_z:.1f}")
    return actor


def _w3_spawn_cpp_actor(class_path, label, loc, yaw, tag):
    cls = None
    try:
        cls = unreal.load_class(None, class_path)
    except Exception:
        cls = None
    if cls is None:
        try:
            cls = unreal.load_object(None, class_path)
        except Exception:
            cls = None
    if cls is None:
        raise RuntimeError(f"C++ actor class unavailable: {class_path}")
    actor = eas.spawn_actor_from_class(
        cls, loc, unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw)
    )
    actor.set_actor_label(label)
    try:
        actor.set_editor_property("tags", [unreal.Name(tag)])
    except Exception as exc:
        raise RuntimeError(f"failed to tag {label} with {tag}: {exc}")
    return actor


def build_wave3_content(m: dict):
    """Wave 3: LakeHouse2 interior upgrade + M3 actors, lakeside loop trail,
    north-shore Wave3Veg ISM and the stilted WaterDeck. Mirrors
    Tools/expand_wave3_content.py exactly (coords, prefixes, anchors)."""
    global island_height
    island_height = _w1_island_height()
    hx, hy = W3_HOUSE_POS
    samples = [
        island_height(hx + dx, hy + dy)
        for dx, dy in ((-300, -410), (300, -410), (-300, 410), (300, 410), (0, 0))
    ]
    floor_z = max(samples) + 24.0
    chim_x, chim_y = hx + 180.0, hy + 200.0

    # Replace the Wave 2 block placeholders created just above.
    exact = {
        "LakeHouse2_InCabinet",
        "LakeHouse2_InCabinetTop",
        "LakeHouse2_InTable",
        "LakeHouse2_InSofaSeat",
        "LakeHouse2_InSofaBack",
        "LakeHouse2_PendantGlow",
        "LakeHouse2_PendantRod",
    }
    for li in range(4):
        exact.add(f"LakeHouse2_InTableLeg_{li}")
        exact.add(f"LakeHouse2_InChair_{li}")
    for actor in list(eas.get_all_level_actors()):
        if actor.get_actor_label() in exact:
            eas.destroy_actor(actor)
    log("Wave3 removed Wave 2 LakeHouse2 block placeholders")

    box(
        "LakeHouse2_Rug",
        hx - 70.0,
        hy + 190.0,
        floor_z,
        floor_z + 3.0,
        310.0,
        250.0,
        m["rug"],
    )
    box(
        "LakeHouse2_InNewCredenza",
        hx + 228.0,
        hy - 180.0,
        floor_z,
        floor_z + 58.0,
        84.0,
        320.0,
        m["wood_ext"],
    )
    box(
        "LakeHouse2_InNewCredenzaTop",
        hx + 224.0,
        hy - 180.0,
        floor_z + 58.0,
        floor_z + 66.0,
        98.0,
        338.0,
        m["dark_slat"],
    )
    box(
        "LakeHouse2_InNewDiningTop",
        hx - 20.0,
        hy - 60.0,
        floor_z + 70.0,
        floor_z + 78.0,
        280.0,
        118.0,
        m["wood_ext"],
    )
    for li, (lx, ly) in enumerate(
        (
            (hx - 135.0, hy - 105.0),
            (hx + 95.0, hy - 105.0),
            (hx - 135.0, hy - 15.0),
            (hx + 95.0, hy - 15.0),
        )
    ):
        box(
            f"LakeHouse2_InNewDiningLeg_{li}",
            lx,
            ly,
            floor_z,
            floor_z + 70.0,
            14.0,
            14.0,
            m["dark_slat"],
        )
    for hi, hy_off in enumerate((-80.0, 80.0)):
        box(
            f"LakeHouse2_HearthStone_{hi}",
            chim_x - 116.0,
            chim_y + hy_off,
            floor_z,
            floor_z + 132.0,
            26.0,
            34.0,
            m["stone"],
        )
    box(
        "LakeHouse2_HearthIron",
        chim_x - 124.0,
        chim_y,
        floor_z + 6.0,
        floor_z + 104.0,
        8.0,
        126.0,
        m["dark_slat"],
    )
    box(
        "LakeHouse2_EmberBed",
        chim_x - 110.0,
        chim_y,
        floor_z + 4.0,
        floor_z + 15.0,
        18.0,
        80.0,
        m["fire_glow"],
        collision=False,
    )
    # Corner closures: seal the pocket between chimney, east wall and north
    # wall, plus both jambs of the east window glass (2-4cm slit gaps).
    box(
        "LakeHouse2_CornerPost_NE",
        hx + 285.5,
        hy + 350.5,
        floor_z,
        floor_z + 358.0,
        35.0,
        125.0,
        m["wood_ext"],
    )
    for jamb_y in (hy + 110.0, hy - 88.0):
        box(
            "LakeHouse2_CornerPost_WinN"
            if jamb_y > hy
            else "LakeHouse2_CornerPost_WinS",
            hx + 290.0,
            jamb_y,
            floor_z + 145.0,
            floor_z + 250.0,
            26.0,
            16.0,
            m["wood_ext"],
        )
    # Fill the dead pockets east and north of the chimney stack (trench
    # between chimney east face and east wall, alcove between chimney
    # north face and north wall). The east window glass stays a normal
    # pane between the WinN/WinS jambs; only the pocket behind the
    # chimney is sealed solid.
    box(
        "LakeHouse2_CornerPost_EastPocket",
        hx + 282.5,
        hy + 200.0,
        floor_z,
        floor_z + 358.0,
        41.0,
        184.0,
        m["wood_ext"],
    )
    box(
        "LakeHouse2_CornerPost_NorthPocket",
        hx + 171.5,
        hy + 350.5,
        floor_z,
        floor_z + 358.0,
        263.0,
        125.0,
        m["wood_ext"],
    )
    _w3_spawn_mesh_grounded(
        "LakeHouse2_InNewSofa",
        W3_FURNITURE["sofa"],
        hx - 140.0,
        hy + 235.0,
        floor_z + 3.0,
        180.0,
        220.0,
    )
    _w3_spawn_mesh_grounded(
        "LakeHouse2_InNewLounge",
        W3_FURNITURE["lounge"],
        hx + 60.0,
        hy + 140.0,
        floor_z + 3.0,
        200.0,
        88.0,
    )
    _w3_spawn_mesh_grounded(
        "LakeHouse2_InNewCoffeeTable",
        W3_FURNITURE["coffee"],
        hx - 55.0,
        hy + 200.0,
        floor_z + 3.0,
        0.0,
        115.0,
    )
    _w3_spawn_mesh_grounded(
        "LakeHouse2_InNewLogPile",
        W3_FURNITURE["logpile"],
        hx + 210.0,
        hy + 300.0,
        floor_z,
        90.0,
        120.0,
    )
    for ci, (cxm, cym, cyaw) in enumerate(
        (
            (hx - 20.0, hy - 168.0, 0.0),
            (hx - 20.0, hy + 48.0, 180.0),
            (hx - 185.0, hy - 60.0, 90.0),
            (hx + 145.0, hy - 60.0, -90.0),
        )
    ):
        _w3_spawn_mesh_grounded(
            f"LakeHouse2_InNewDiningChair_{ci}",
            W3_FURNITURE["dchair"],
            cxm,
            cym,
            floor_z,
            cyaw,
            56.0,
        )
    cyl(
        "LakeHouse2_InNewPendantRod",
        hx - 20.0,
        hy - 60.0,
        floor_z + 244.0,
        floor_z + 322.0,
        5.0,
        m["dark_slat"],
        collision=False,
    )
    cyl(
        "LakeHouse2_PendantShade",
        hx - 20.0,
        hy - 60.0,
        floor_z + 226.0,
        floor_z + 246.0,
        46.0,
        m["shed_frosted"],
        collision=False,
    )
    cyl(
        "LakeHouse2_ReadingLampPole",
        hx + 208.0,
        hy - 288.0,
        floor_z,
        floor_z + 148.0,
        10.0,
        m["dark_slat"],
    )
    cyl(
        "LakeHouse2_ReadingLampShade",
        hx + 208.0,
        hy - 288.0,
        floor_z + 140.0,
        floor_z + 162.0,
        34.0,
        m["shed_frosted"],
        collision=False,
    )
    reading_light = point_light(
        "LakeHouse2_LightReading",
        hx + 192.0,
        hy - 272.0,
        floor_z + 152.0,
        8.0,
        720.0,
        W3_WARM_3000,
    )
    for di, py in enumerate((hy - 380.0, hy + 380.0)):
        box(
            f"LakeHouse2_DeckGlow_{di}",
            hx - 556.0,
            py,
            floor_z + 226.0,
            floor_z + 248.0,
            16.0,
            16.0,
            m["shed_frosted"],
            collision=False,
        )
        point_light(
            f"LakeHouse2_DeckLight_{di}",
            hx - 566.0,
            py,
            floor_z + 237.0,
            0.0,
            900.0,
            W3_WARM_2700,
        )
    _w3_spawn_cpp_actor(
        "/Script/LakesideCottageUE.LakesideRepairSpotActor",
        "M3_Repair_LakeHouse2_Hearth",
        unreal.Vector(chim_x - 175.0, chim_y, floor_z + 42.0),
        180.0,
        "M3_Repair_LakeHouse2",
    )
    _w3_spawn_cpp_actor(
        "/Script/LakesideCottageUE.LakesideDirtActor",
        "M3_Dirt_LakeHouse2_Floor",
        unreal.Vector(hx - 70.0, hy + 60.0, floor_z + 8.0),
        0.0,
        "M3_Dirt_LakeHouse2",
    )
    switch = _w3_spawn_cpp_actor(
        "/Script/LakesideCottageUE.LakesideLightActor",
        "M3_Light_LakeHouse2_Switch",
        unreal.Vector(hx + 268.0, hy - 252.0, floor_z + 135.0),
        180.0,
        "M3_Light_LakeHouse2",
    )
    try:
        # The reading lamp starts off: undelivered, the house keeps only the
        # faint watch glow. The player flips this switch by hand.
        switch.set_editor_property("start_on", False)
        if switch.get_editor_property("start_on"):
            raise RuntimeError("start_on did not stick")
        switch.set_editor_property("controlled_lights", [reading_light])
    except Exception as exc:
        raise RuntimeError(f"failed to configure M3_Light_LakeHouse2_Switch: {exc}")
    _w3_set_light_contract()
    # Remove the Wave2 slat screen entirely (pierced the dining table run
    # and blocked the interior sightline); mirrors expand_wave3.
    _slats_removed = 0
    for _actor in list(eas.get_all_level_actors()):
        if _actor.get_actor_label().startswith("LakeHouse2_InSlat_"):
            eas.destroy_actor(_actor)
            _slats_removed += 1
    log(f"Wave3 removed interior slat screen: {_slats_removed}")
    log(f"Built Wave 3 LakeHouse2 upgrade floor={floor_z:.1f}")

    # Lakeside loop: NW segment then east-shore segment.
    rng_w3 = random.Random(20261228)
    si = 0
    next_lamp_at = 420.0
    lamp_side = 1.0
    total_along = 0.0
    for pts in (W3_NW_TRAIL_POINTS, W3_EAST_TRAIL_POINTS):
        profile, seg_total = _w3_trail_profile(pts)
        raw_g = fin_g = 0.0
        for a, b in zip(profile, profile[1:]):
            d = max(1.0, math.hypot(b[0] - a[0], b[1] - a[1]))
            raw_g = max(raw_g, abs(b[4] - a[4]) / d * 100.0)
            fin_g = max(fin_g, abs(b[5] - a[5]) / d * 100.0)
        log(
            f"Wave3 trail seg start={pts[0]} samples={len(profile)} length={seg_total:.0f} "
            f"rawGrade={raw_g:.2f}% finishedGrade={fin_g:.2f}% "
            f"minClearance={min(r[4] for r in profile) - WATER_Z:.1f} "
            f"boardSamples={sum(1 for r in profile if r[6])}"
        )
        for x, y, yaw, along, h_raw, h_sm, is_board in profile:
            along_global = total_along + along
            na_x, na_y = -math.sin(math.radians(yaw)), math.cos(math.radians(yaw))
            if is_board:
                box(
                    f"LoopTrail_Board_{si}",
                    x,
                    y,
                    h_sm - 14.0,
                    h_sm,
                    205.0,
                    150.0,
                    m["deck"],
                    yaw=yaw,
                )
                for pi, side in enumerate((-62.0, 62.0)):
                    px, py = x + na_x * side, y + na_y * side
                    pg = island_height(px, py)
                    cyl(
                        f"LoopTrail_BoardPillar_{si}_{pi}",
                        px,
                        py,
                        pg - 90.0,
                        h_sm - 12.0,
                        16.0,
                        m["dark_slat"],
                    )
            else:
                lat = 25.0 if si % 2 == 0 else -25.0
                box(
                    f"LoopTrail_Gravel_{si}",
                    x + na_x * lat,
                    y + na_y * lat,
                    h_sm - 14.0,
                    h_sm - 3.0,
                    135.0,
                    105.0,
                    m["trail"],
                    yaw=yaw + rng_w3.uniform(-4.0, 4.0),
                    collision=False,
                )
                box(
                    f"LoopTrail_Stone_{si}",
                    x + na_x * lat,
                    y + na_y * lat,
                    min(h_raw, h_sm) - 10.0,
                    h_sm + 4.0,
                    98.0,
                    72.0,
                    m["stone"],
                    yaw=yaw + rng_w3.uniform(-4.0, 4.0),
                )
            if along_global >= next_lamp_at:
                lx, ly = x + na_x * 155.0 * lamp_side, y + na_y * 155.0 * lamp_side
                lh = island_height(lx, ly)
                top = max(lh, h_sm)
                cyl(
                    f"LoopTrail_LampPost_{si}",
                    lx,
                    ly,
                    lh - 6.0,
                    top + 78.0,
                    11.0,
                    m["dark_slat"],
                )
                box(
                    f"LoopTrail_LampGlow_{si}",
                    lx,
                    ly,
                    top + 78.0,
                    top + 98.0,
                    18.0,
                    18.0,
                    m["shed_frosted"],
                    collision=False,
                )
                point_light(
                    f"LoopTrail_LampLight_{si}",
                    lx,
                    ly,
                    top + 102.0,
                    4.5,
                    620.0,
                    W3_WARM_2700,
                )
                lamp_side *= -1.0
                next_lamp_at += 850.0
            si += 1
        total_along += seg_total

    # WaterDeck: stilted rest deck with sampled pillars buried 90cm.
    dx, dy = W3_WATERDECK_POS
    corners = [
        (dx - 210, dy - 140),
        (dx + 210, dy - 140),
        (dx - 210, dy + 140),
        (dx + 210, dy + 140),
    ]
    # Natural shore-hugging height: 45cm above the lowest corner ground
    # (and always well above the water plane), not a stilt platform.
    deck_z = max(min(island_height(x, y) for x, y in corners) + 45.0, WATER_Z + 120.0)
    box(
        "WaterDeck_Platform",
        dx,
        dy,
        deck_z - 18.0,
        deck_z,
        500.0,
        360.0,
        m["deck"],
        yaw=W3_WATERDECK_YAW,
    )
    for pi, (px, py) in enumerate(corners + [(dx - 210, dy), (dx + 210, dy)]):
        g = island_height(px, py)
        cyl(
            f"WaterDeck_Pillar_{pi}",
            px,
            py,
            g - 90.0,
            deck_z - 16.0,
            22.0,
            m["dark_slat"],
        )
        log(
            f"Wave3 WaterDeck pillar {pi} ground={g:.1f} buried={deck_z - 18.0 - (g - 90.0):.0f}cm"
        )
    box(
        "WaterDeck_BeamS",
        dx,
        dy - 150.0,
        deck_z - 34.0,
        deck_z - 18.0,
        460.0,
        18.0,
        m["wood_ext"],
        yaw=W3_WATERDECK_YAW,
    )
    box(
        "WaterDeck_BeamN",
        dx,
        dy + 150.0,
        deck_z - 34.0,
        deck_z - 18.0,
        460.0,
        18.0,
        m["wood_ext"],
        yaw=W3_WATERDECK_YAW,
    )
    # East steps down to the shore ground, tying the deck into the loop trail.
    for si, top_off in enumerate((-12.0, -24.0, -36.0)):
        sx_c = dx + 250.0 + 20.0 + 40.0 * si
        sg = island_height(sx_c, dy)
        box(
            f"WaterDeck_Step_{si}",
            sx_c,
            dy,
            sg - 12.0,
            deck_z + top_off,
            40.0,
            140.0,
            m["deck"],
            yaw=W3_WATERDECK_YAW,
        )
        log(f"Wave3 WaterDeck step {si} top={deck_z + top_off:.1f} ground={sg:.1f}")
    box(
        "WaterDeck_Bench",
        dx - 185.0,
        dy,
        deck_z + 38.0,
        deck_z + 52.0,
        42.0,
        240.0,
        m["wood_ext"],
    )
    for bi, by in enumerate((dy - 85.0, dy + 85.0)):
        cyl(
            f"WaterDeck_BenchLeg_{bi}",
            dx - 185.0,
            by,
            deck_z,
            deck_z + 38.0,
            30.0,
            m["dark_slat"],
        )
    for ri, ry in enumerate((dy - 168.0, dy + 168.0)):
        box(
            f"WaterDeck_Rail_{ri}",
            dx,
            ry,
            deck_z + 58.0,
            deck_z + 70.0,
            500.0,
            10.0,
            m["wood_ext"],
        )
        for pi, px in enumerate((dx - 230.0, dx, dx + 230.0)):
            box(
                f"WaterDeck_RailPost_{ri}_{pi}",
                px,
                ry,
                deck_z,
                deck_z + 70.0,
                12.0,
                12.0,
                m["dark_slat"],
            )
    cyl(
        "WaterDeck_LampPost",
        dx - 225.0,
        dy + 150.0,
        deck_z,
        deck_z + 92.0,
        11.0,
        m["dark_slat"],
    )
    box(
        "WaterDeck_LampGlow",
        dx - 225.0,
        dy + 150.0,
        deck_z + 92.0,
        deck_z + 112.0,
        18.0,
        18.0,
        m["shed_frosted"],
        collision=False,
    )
    point_light(
        "WaterDeck_Lamp",
        dx - 225.0,
        dy + 150.0,
        deck_z + 118.0,
        4.0,
        560.0,
        W3_WARM_2700,
    )
    log(f"Built Wave 3 WaterDeck pos=({dx:.0f},{dy:.0f}) deckZ={deck_z:.1f}")

    # Wave3Veg directed ISM on the north and north-west shores.
    rng_veg = random.Random(20261229)
    veg_groups = {
        "Wave3Veg_Reed": (
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/Cat_Tail.Cat_Tail",
            90.0,
            False,
            False,
            150,
        ),
        "Wave3Veg_Grass": (
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/Grass_Patch_1.Grass_Patch_1",
            150.0,
            False,
            False,
            240,
        ),
        "Wave3Veg_MossRock": (
            "/Game/CC0Import/models/moss_rocks/StaticMeshes/rock_moss_set_01_rock01.rock_moss_set_01_rock01",
            130.0,
            False,
            True,
            36,
        ),
        "Wave3Veg_FallenLog": (
            "/Game/CC0Import/models/fallen_log/StaticMeshes/fallen_log.fallen_log",
            420.0,
            True,
            True,
            12,
        ),
        "Wave3Veg_Bush": (
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/Bush_1.Bush_1",
            175.0,
            True,
            False,
            20,
        ),
        "Wave3Veg_Pine": (
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/SM_Pine_Tree_01.SM_Pine_Tree_01",
            620.0,
            True,
            True,
            22,
        ),
    }

    def veg_rejected(x, y, high):
        h = island_height(x, y)
        if h <= WATER_Z + 35.0 or h > 950.0:
            return True
        for pts in (W3_NW_TRAIL_POINTS, W3_EAST_TRAIL_POINTS, W2_NORTH_TRAIL_POINTS):
            if _w3_dist_to_polyline(x, y, pts) < 180.0:
                return True
        if math.hypot(x - dx, y - dy) < 360.0:
            return True
        if hx - 1050.0 < x < hx + 500.0 and hy - 620.0 < y < hy + 620.0:
            return True
        if math.hypot(x - W3_SHED_POS[0], y - W3_SHED_POS[1]) < 500.0:
            return True
        if math.hypot(x - W3_REST_TERRACE_POS[0], y - W3_REST_TERRACE_POS[1]) < 340.0:
            return True
        if high:
            if (
                _w3_dist_to_segment(x, y, dx, dy, W3_LODGE_POS[0], W3_LODGE_POS[1])
                < 300.0
            ):
                return True
            if _w3_dist_to_segment(x, y, dx, dy, hx, hy) < 300.0:
                return True
        return False

    veg_total = 0
    for label, (path, target_w, high, collision, target_n) in veg_groups.items():
        mesh = unreal.load_asset(path)
        if mesh is None:
            raise RuntimeError(f"Required vegetation mesh missing: {path}")
        bb = mesh.get_bounding_box()
        width = max(10.0, bb.max.x - bb.min.x, bb.max.y - bb.min.y)
        transforms = []
        attempts = 0
        while len(transforms) < target_n and attempts < target_n * 60:
            attempts += 1
            if label == "Wave3Veg_Reed":
                # The inland box sits at h >= -18 and never reaches the
                # reed band; the north-west shore band does.
                x = rng_veg.uniform(-4500.0, -800.0)
                y = rng_veg.uniform(4800.0, 8000.0)
            else:
                x = rng_veg.uniform(-2700.0, 1150.0)
                y = rng_veg.uniform(5550.0, 7550.0)
            h = island_height(x, y)
            if label == "Wave3Veg_Reed" and not (
                WATER_Z - 30.0 <= h <= WATER_Z + 110.0
            ):
                continue
            if label == "Wave3Veg_Pine" and h < WATER_Z + 220.0:
                continue
            if veg_rejected(x, y, high):
                continue
            s = max(0.45, min(3.0, target_w / width * rng_veg.uniform(0.75, 1.3)))
            loc = unreal.Vector(x, y, h - bb.min.z * s - 5.0)
            transforms.append(
                unreal.Transform(
                    loc,
                    unreal.Rotator(
                        roll=0.0, pitch=0.0, yaw=rng_veg.uniform(0.0, 360.0)
                    ),
                    unreal.Vector(s, s, s),
                )
            )
        if not transforms:
            raise RuntimeError(f"Vegetation group {label} produced no instances")
        make_ism_group(label, mesh, transforms, cast_shadow=high, collision=collision)
        veg_total += len(transforms)
        log(f"Wave3 veg {label}: {len(transforms)} instances attempts={attempts}")
    log(
        f"Built Wave 3 LakeHouse2 upgrade, loop trail, WaterDeck and Wave3Veg total={veg_total}"
    )


def spawn_verification_cameras():
    sp_x, sp_y, sp_z = META["spawn_pos"]
    px, py, pz = META["plane_pos"]
    p1 = META["trail_points"][1]
    p2 = META["trail_points"][2]
    rv = META["reveal_pos"]

    cams = [
        (
            "Cam_SpawnForest",
            (sp_x, sp_y, sp_z + 168),
            (p1[0], p1[1], p1[2] + 150),
            22.0,
        ),
        (
            "Cam_SpawnOcean",
            (sp_x + 160, sp_y + 110, sp_z + 172),
            (px - 600, py - 80, WATER_Z + 120),
            20.0,
        ),
        (
            "Cam_TrailCanopy",
            (p1[0] + 600, p1[1] - 250, p1[2] + 240),
            (p2[0], p2[1], p2[2] + 180),
            22.0,
        ),
        ("Cam_Reveal", (rv[0], rv[1], rv[2] + 200), (-300, -100, 180), 24.0),
        ("Cam_LodgeHero", (-1320, -780, 240), (-120, -40, 190), 21.0),
        ("Cam_LodgeSteps", (-1060, -80, 168), (-580, -80, 95), 24.0),
        ("Cam_LivingRoom", (-360, -140, 188), (-160, -460, 130), 20.0),
        ("Cam_DiningKitchen", (-350, -35, 195), (-40, 390, 140), 20.0),
        ("Cam_Bedroom", (120, -310, 192), (325, -420, 135), 20.0),
        ("Cam_StudyPC", (110, -20, 192), (350, 45, 138), 20.0),
    ]
    for name, frm, to, fl in cams:
        fv, tv = unreal.Vector(*frm), unreal.Vector(*to)
        ca = eas.spawn_actor_from_class(unreal.CineCameraActor, fv, look_at(fv, tv))
        ca.set_actor_label(name)
        cc = ca.get_cine_camera_component()
        cc.set_editor_property("current_focal_length", fl)
        cc.focus_settings.focus_method = unreal.CameraFocusMethod.DISABLE
    log(f"Spawned {len(cams)} verification cameras")


def build_wave4_content(m: dict):
    """Wave 4: WestStudio painter studio + M3 actors, west-shore spur trail,
    WestOverlook platform and Wave4Veg ISM. Mirrors
    Tools/expand_wave4_content.py exactly (coords, prefixes, anchors) by
    delegating to that module's builders with this script's editor
    subsystem and material dict, keeping one parametric source of truth."""
    import importlib.util as _ilu

    spec = _ilu.spec_from_file_location(
        "expand_wave4_content",
        str(Path(__file__).with_name("expand_wave4_content.py")),
    )
    mod = _ilu.module_from_spec(spec)
    spec.loader.exec_module(mod)
    mod.eas = eas
    mod.island_height = _w1_island_height()
    mod.MATS = {
        "deck": m["deck"],
        "wood_ext": m["wood_ext"],
        "dark_slat": m["dark_slat"],
        "stone": m["stone"],
        "trail": m["trail"],
        "lamp_glow": m["lamp_glow"],
        "fire_glow": m["fire_glow"],
        "glass": m["glass"],
        "frosted": m.get("frosted_warm")
        or unreal.load_asset("/Game/Materials/M_Shed_FrostedWarm.M_Shed_FrostedWarm"),
        "rug": m["rug"],
    }
    if mod.MATS["frosted"] is None:
        raise RuntimeError("Required material missing: M_Shed_FrostedWarm")
    mod.CUBE = unreal.load_asset("/Engine/BasicShapes/Cube.Cube")
    mod.CYLINDER = unreal.load_asset("/Engine/BasicShapes/Cylinder.Cylinder")
    mod.clear_base_forest_clearings()
    mod.build_west_studio()
    mod.build_west_trail()
    mod.build_west_overlook()
    mod.build_wave4_veg()
    mod.wave4_counts()
    log("Wave4 content mirrored from expand_wave4_content.py")


def main():
    mats = build_materials()
    terrain_mesh = import_terrain_mesh()
    clear_level_actors()
    build_lodge(mats)
    build_world_and_forest(mats, terrain_mesh)
    build_wave1_content(mats)
    build_wave2_content(mats)
    build_wave3_content(mats)
    build_wave4_content(mats)
    spawn_verification_cameras()
    les.save_current_level()
    log("=== DONE: Saved upgraded Lakeside_Main.umap! ===")


if __name__ == "__main__":
    main()
