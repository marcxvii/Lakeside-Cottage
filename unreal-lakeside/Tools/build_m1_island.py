#!/usr/bin/env python3
"""M1 Island Arrival, Hiking Reveal Trail, Cabin Roof Fix & Nature Upgrade.

Run inside UE 5.9 Editor (via MCP execute_python):
    exec(open(r"D:/Lakeside-Cottage/unreal-lakeside/Tools/build_m1_island.py", encoding="utf-8").read())

Prerequisite:
    python unreal-lakeside/Tools/generate_island_terrain.py

Idempotent: cleanly replaces previous M1 island/scatter/trail/shed/plane actors
while keeping M0 C++ interactables (Door_*, Switch_*, Seat_*, CABIN_*).
"""

import json
import math
import random
from pathlib import Path

import unreal

PROJ_DIR = unreal.Paths.convert_relative_path_to_full(unreal.Paths.project_dir()).replace("\\", "/")
assert "unreal-lakeside" in PROJ_DIR, f"Wrong project dir: {PROJ_DIR}"

META_PATH = Path(PROJ_DIR) / "Saved" / "M1Island" / "island_meta.json"
OBJ_PATH = Path(PROJ_DIR) / "Saved" / "M1Island" / "SM_IslandTerrain.obj"
if not META_PATH.exists() or not OBJ_PATH.exists():
    raise RuntimeError("Missing M1Island terrain artifacts. Run Tools/generate_island_terrain.py first.")

META = json.loads(META_PATH.read_text(encoding="utf-8"))
WATER_Z = float(META["water_z"])

eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
mel = unreal.MaterialEditingLibrary
eal = unreal.EditorAssetLibrary


def log(msg: str):
    unreal.log(f"[M1Island] {msg}")


def look_at(frm: unreal.Vector, to: unreal.Vector) -> unreal.Rotator:
    return unreal.MathLibrary.find_look_at_rotation(frm, to)


def set_prop(obj, name, value):
    try:
        obj.set_editor_property(name, value)
        return True
    except Exception:
        return False


def ensure_folder(path: str):
    if not eal.does_directory_exist(path):
        eal.make_directory(path)


def new_or_replace_mat(name: str, folder: str = "/Game/Materials"):
    ensure_folder(folder)
    path = f"{folder}/{name}"
    if eal.does_asset_exist(path):
        mat = unreal.load_asset(path)
        mel.delete_all_material_expressions(mat)
        return mat, path
    tools = unreal.AssetToolsHelpers.get_asset_tools()
    mat = tools.create_asset(name, folder, unreal.Material, unreal.MaterialFactoryNew())
    return mat, path


def tex_cc0(set_name: str, stem: str):
    return unreal.load_asset(f"/Game/CC0Import/tex_{set_name}/{stem}.{stem}")


def build_island_terrain_material():
    mat, path = new_or_replace_mat("M_IslandTerrain")
    # World-space XY tiling UVs to avoid stretched cliffs or repetitive flat grass
    wpos = mel.create_material_expression(mat, unreal.MaterialExpressionWorldPosition, -1400, -100)
    mask_xy = mel.create_material_expression(mat, unreal.MaterialExpressionComponentMask, -1200, -100)
    mask_xy.set_editor_property("r", True)
    mask_xy.set_editor_property("g", True)
    mask_xy.set_editor_property("b", False)
    mel.connect_material_expressions(wpos, "", mask_xy, "")

    uv_scale = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -1200, 40)
    uv_scale.set_editor_property("r", 0.0022)  # ~4.5m per PBR tile
    uv = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -1020, -40)
    mel.connect_material_expressions(mask_xy, "", uv, "A")
    mel.connect_material_expressions(uv_scale, "", uv, "B")

    def sample_cc0(set_name, stem, x, y, normal=False):
        s = mel.create_material_expression(mat, unreal.MaterialExpressionTextureSample, x, y)
        t = tex_cc0(set_name, stem)
        if t:
            s.set_editor_property("texture", t)
        if normal:
            s.set_editor_property("sampler_type", unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL)
        mel.connect_material_expressions(uv, "", s, "UVs")
        return s

    g_alb = sample_cc0("terrain_grass", "albedo", -760, -340)
    g_nor = sample_cc0("terrain_grass", "nor_gl", -760, -120, normal=True)
    g_rgh = sample_cc0("terrain_grass", "rough", -760, 100)

    r_alb = sample_cc0("rock", "albedo", -760, 340)
    r_nor = sample_cc0("rock", "nor_gl", -760, 560, normal=True)
    r_rgh = sample_cc0("rock", "rough", -760, 780)

    # Tint grass toward rich Nordic pine-meadow greens
    g_tint = mel.create_material_expression(mat, unreal.MaterialExpressionConstant3Vector, -760, -520)
    g_tint.set_editor_property("constant", unreal.LinearColor(0.55, 0.98, 0.44, 1.0))
    g_col = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -500, -420)
    mel.connect_material_expressions(g_alb, "RGB", g_col, "A")
    mel.connect_material_expressions(g_tint, "", g_col, "B")

    # Warm dry pebble/rock tint for shorelines and cliffs
    r_tint = mel.create_material_expression(mat, unreal.MaterialExpressionConstant3Vector, -760, 980)
    r_tint.set_editor_property("constant", unreal.LinearColor(0.84, 0.78, 0.69, 1.0))
    r_col = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -500, 420)
    mel.connect_material_expressions(r_alb, "RGB", r_col, "A")
    mel.connect_material_expressions(r_tint, "", r_col, "B")

    # Slope mask (abs(N.Z) guards against inverted two-sided normals -> rich green hillsides)
    wnrm = mel.create_material_expression(mat, unreal.MaterialExpressionVertexNormalWS, -1200, 360)
    nz = mel.create_material_expression(mat, unreal.MaterialExpressionComponentMask, -1000, 360)
    nz.set_editor_property("r", False)
    nz.set_editor_property("g", False)
    nz.set_editor_property("b", True)
    mel.connect_material_expressions(wnrm, "", nz, "")

    nz_abs = mel.create_material_expression(mat, unreal.MaterialExpressionAbs, -910, 360)
    mel.connect_material_expressions(nz, "", nz_abs, "")

    sub_s = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -1000, 460)
    sub_s.set_editor_property("r", 0.58)
    slope_d = mel.create_material_expression(mat, unreal.MaterialExpressionSubtract, -820, 420)
    mel.connect_material_expressions(nz_abs, "", slope_d, "A")
    mel.connect_material_expressions(sub_s, "", slope_d, "B")

    mul_s = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -820, 520)
    mul_s.set_editor_property("r", 6.5)
    slope_m = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -680, 420)
    mel.connect_material_expressions(slope_d, "", slope_m, "A")
    mel.connect_material_expressions(mul_s, "", slope_m, "B")
    slope_sat = mel.create_material_expression(mat, unreal.MaterialExpressionSaturate, -560, 420)
    mel.connect_material_expressions(slope_m, "", slope_sat, "")

    # Elevation mask (coastal wet sand/gravel only right at waterline Z < -80)
    pz = mel.create_material_expression(mat, unreal.MaterialExpressionComponentMask, -1200, 620)
    pz.set_editor_property("r", False)
    pz.set_editor_property("g", False)
    pz.set_editor_property("b", True)
    mel.connect_material_expressions(wpos, "", pz, "")

    shore_off = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -1000, 720)
    shore_off.set_editor_property("r", -175.0)
    shore_d = mel.create_material_expression(mat, unreal.MaterialExpressionSubtract, -820, 660)
    mel.connect_material_expressions(pz, "", shore_d, "A")
    mel.connect_material_expressions(shore_off, "", shore_d, "B")

    shore_div = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -820, 760)
    shore_div.set_editor_property("r", 95.0)
    shore_sc = mel.create_material_expression(mat, unreal.MaterialExpressionDivide, -680, 660)
    mel.connect_material_expressions(shore_d, "", shore_sc, "A")
    mel.connect_material_expressions(shore_div, "", shore_sc, "B")
    shore_sat = mel.create_material_expression(mat, unreal.MaterialExpressionSaturate, -560, 660)
    mel.connect_material_expressions(shore_sc, "", shore_sat, "")

    # Combine grass mask = min(slope_sat, shore_sat)
    grass_alpha = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -400, 520)
    mel.connect_material_expressions(slope_sat, "", grass_alpha, "A")
    mel.connect_material_expressions(shore_sat, "", grass_alpha, "B")

    # Lerp rock -> grass by grass_alpha
    lerp_col = mel.create_material_expression(mat, unreal.MaterialExpressionLinearInterpolate, -240, -180)
    mel.connect_material_expressions(r_col, "", lerp_col, "A")
    mel.connect_material_expressions(g_col, "", lerp_col, "B")
    mel.connect_material_expressions(grass_alpha, "", lerp_col, "Alpha")

    # Macro color variation (brighter overall so forests & hills feel sunlit)
    noise = mel.create_material_expression(mat, unreal.MaterialExpressionNoise, -460, -640)
    noise.set_editor_property("scale", 0.00035)
    noise.set_editor_property("levels", 3)
    noise_bias = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -460, -520)
    noise_bias.set_editor_property("r", 0.96)
    noise_amp = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -460, -440)
    noise_amp.set_editor_property("r", 0.24)
    n_mul = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -300, -560)
    mel.connect_material_expressions(noise, "", n_mul, "A")
    mel.connect_material_expressions(noise_amp, "", n_mul, "B")
    n_add = mel.create_material_expression(mat, unreal.MaterialExpressionAdd, -180, -560)
    mel.connect_material_expressions(n_mul, "", n_add, "A")
    mel.connect_material_expressions(noise_bias, "", n_add, "B")

    final_col = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -40, -240)
    mel.connect_material_expressions(lerp_col, "", final_col, "A")
    mel.connect_material_expressions(n_add, "", final_col, "B")
    mel.connect_material_property(final_col, "", unreal.MaterialProperty.MP_BASE_COLOR)

    lerp_nor = mel.create_material_expression(mat, unreal.MaterialExpressionLinearInterpolate, -240, 120)
    mel.connect_material_expressions(r_nor, "", lerp_nor, "A")
    mel.connect_material_expressions(g_nor, "", lerp_nor, "B")
    mel.connect_material_expressions(grass_alpha, "", lerp_nor, "Alpha")
    mel.connect_material_property(lerp_nor, "", unreal.MaterialProperty.MP_NORMAL)

    # Matte outdoor ground roughness (eliminates glassy lamp glare)
    matte_rgh = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -240, 320)
    matte_rgh.set_editor_property("r", 0.94)
    mel.connect_material_property(matte_rgh, "", unreal.MaterialProperty.MP_ROUGHNESS)

    # Single-sided terrain so inverted winding is never masked visually
    mat.set_editor_property("two_sided", False)
    mel.recompile_material(mat)
    eal.save_asset(path)
    return mat


def build_ocean_water_material():
    mat, path = new_or_replace_mat("M_OceanLakeWater")
    col = mel.create_material_expression(mat, unreal.MaterialExpressionConstant3Vector, -520, -140)
    col.set_editor_property("constant", unreal.LinearColor(0.008, 0.042, 0.058, 1.0))
    mel.connect_material_property(col, "", unreal.MaterialProperty.MP_BASE_COLOR)

    rgh = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -520, 40)
    rgh.set_editor_property("r", 0.025)
    mel.connect_material_property(rgh, "", unreal.MaterialProperty.MP_ROUGHNESS)

    spec = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -520, 140)
    spec.set_editor_property("r", 1.0)
    mel.connect_material_property(spec, "", unreal.MaterialProperty.MP_SPECULAR)

    # Low-frequency gentle dual-direction ripples for crisp Lumen sky/mountain reflections
    wpos = mel.create_material_expression(mat, unreal.MaterialExpressionWorldPosition, -1100, 260)
    mxy = mel.create_material_expression(mat, unreal.MaterialExpressionComponentMask, -920, 260)
    mxy.set_editor_property("r", True)
    mxy.set_editor_property("g", True)
    mxy.set_editor_property("b", False)
    mel.connect_material_expressions(wpos, "", mxy, "")

    sc1 = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -920, 380)
    sc1.set_editor_property("r", 0.00055)
    uv1 = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -760, 260)
    mel.connect_material_expressions(mxy, "", uv1, "A")
    mel.connect_material_expressions(sc1, "", uv1, "B")

    pan1 = mel.create_material_expression(mat, unreal.MaterialExpressionPanner, -620, 260)
    pan1.set_editor_property("speed_x", 0.018)
    pan1.set_editor_property("speed_y", 0.012)
    mel.connect_material_expressions(uv1, "", pan1, "Coordinate")

    sc2 = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -920, 500)
    sc2.set_editor_property("r", 0.0012)
    uv2 = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -760, 440)
    mel.connect_material_expressions(mxy, "", uv2, "A")
    mel.connect_material_expressions(sc2, "", uv2, "B")

    pan2 = mel.create_material_expression(mat, unreal.MaterialExpressionPanner, -620, 440)
    pan2.set_editor_property("speed_x", -0.014)
    pan2.set_editor_property("speed_y", 0.019)
    mel.connect_material_expressions(uv2, "", pan2, "Coordinate")

    ntex = tex_cc0("terrain_grass", "nor_gl")
    n1 = mel.create_material_expression(mat, unreal.MaterialExpressionTextureSample, -460, 240)
    if ntex:
        n1.set_editor_property("texture", ntex)
    n1.set_editor_property("sampler_type", unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL)
    mel.connect_material_expressions(pan1, "", n1, "UVs")

    n2 = mel.create_material_expression(mat, unreal.MaterialExpressionTextureSample, -460, 460)
    if ntex:
        n2.set_editor_property("texture", ntex)
    n2.set_editor_property("sampler_type", unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL)
    mel.connect_material_expressions(pan2, "", n2, "UVs")

    add_n = mel.create_material_expression(mat, unreal.MaterialExpressionAdd, -240, 340)
    mel.connect_material_expressions(n1, "", add_n, "A")
    mel.connect_material_expressions(n2, "", add_n, "B")

    flat = mel.create_material_expression(mat, unreal.MaterialExpressionConstant3Vector, -240, 500)
    flat.set_editor_property("constant", unreal.LinearColor(0.0, 0.0, 1.0, 1.0))
    soft_n = mel.create_material_expression(mat, unreal.MaterialExpressionLinearInterpolate, -80, 340)
    mel.connect_material_expressions(flat, "", soft_n, "A")
    mel.connect_material_expressions(add_n, "", soft_n, "B")
    alpha = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -240, 620)
    alpha.set_editor_property("r", 0.065)
    mel.connect_material_expressions(alpha, "", soft_n, "Alpha")
    mel.connect_material_property(soft_n, "", unreal.MaterialProperty.MP_NORMAL)

    # Single-sided terrain so inverted winding is never masked visually
    mat.set_editor_property("two_sided", False)
    mel.recompile_material(mat)
    eal.save_asset(path)
    return mat


def build_trail_material():
    mat, path = new_or_replace_mat("M_TrailGravel")
    wpos = mel.create_material_expression(mat, unreal.MaterialExpressionWorldPosition, -900, 0)
    mxy = mel.create_material_expression(mat, unreal.MaterialExpressionComponentMask, -720, 0)
    mxy.set_editor_property("r", True)
    mxy.set_editor_property("g", True)
    mxy.set_editor_property("b", False)
    mel.connect_material_expressions(wpos, "", mxy, "")
    sc = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -720, 120)
    sc.set_editor_property("r", 0.0045)
    uv = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -560, 40)
    mel.connect_material_expressions(mxy, "", uv, "A")
    mel.connect_material_expressions(sc, "", uv, "B")

    alb = mel.create_material_expression(mat, unreal.MaterialExpressionTextureSample, -380, -140)
    if tex_cc0("rock", "albedo"):
        alb.set_editor_property("texture", tex_cc0("rock", "albedo"))
    mel.connect_material_expressions(uv, "", alb, "UVs")
    tint = mel.create_material_expression(mat, unreal.MaterialExpressionConstant3Vector, -380, 40)
    tint.set_editor_property("constant", unreal.LinearColor(0.84, 0.78, 0.68, 1.0))
    mul = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -160, -80)
    mel.connect_material_expressions(alb, "RGB", mul, "A")
    mel.connect_material_expressions(tint, "", mul, "B")
    mel.connect_material_property(mul, "", unreal.MaterialProperty.MP_BASE_COLOR)

    nor = mel.create_material_expression(mat, unreal.MaterialExpressionTextureSample, -380, 180)
    if tex_cc0("rock", "nor_gl"):
        nor.set_editor_property("texture", tex_cc0("rock", "nor_gl"))
    nor.set_editor_property("sampler_type", unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL)
    mel.connect_material_expressions(uv, "", nor, "UVs")
    mel.connect_material_property(nor, "", unreal.MaterialProperty.MP_NORMAL)

    rgh = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -180, 340)
    rgh.set_editor_property("r", 0.95)
    mel.connect_material_property(rgh, "", unreal.MaterialProperty.MP_ROUGHNESS)

    # Single-sided terrain so inverted winding is never masked visually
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
        raise RuntimeError(f"Failed to import {OBJ_PATH} -> {asset_path}")
    # Disable Nanite on the 54k-tri terrain mesh so CTF_USE_COMPLEX_AS_SIMPLE uses
    # the exact full-resolution terrain triangles (not a 453-vert fallback mesh!).
    ses = unreal.get_editor_subsystem(unreal.StaticMeshEditorSubsystem)
    try:
        ns = mesh.get_editor_property("nanite_settings")
        ns.enabled = False
        ns.fallback_target = unreal.NaniteFallbackTarget.PERCENT_TRIANGLES
        ns.fallback_percent_triangles = 1.0
        ns.fallback_relative_error = 0.0
        ses.set_nanite_settings(mesh, ns, True)
    except Exception as e:
        log(f"WARN: could not update nanite_settings on SM_IslandTerrain: {e}")
    bs = mesh.get_editor_property("body_setup")
    if bs:
        bs.set_editor_property("collision_trace_flag", unreal.CollisionTraceFlag.CTF_USE_COMPLEX_AS_SIMPLE)
        try:
            bs.set_editor_property("double_sided_geometry", False)
        except Exception:
            pass
    try:
        mesh.post_edit_change()
    except Exception:
        pass
    eal.save_asset(asset_path)
    log(f"Imported SM_IslandTerrain bounds={mesh.get_bounding_box()} verts={mesh.get_num_vertices(0)} tris={mesh.get_num_triangles(0)} nanite={mesh.get_editor_property('nanite_settings').enabled}")
    return mesh


def clean_previous_actors():
    by_keep_prefixes = ("CABIN_", "Door_", "Switch_", "Seat_", "PorchLight", "PlayerStart_Main",
                        "Sun_Main", "Sky_Main", "SkyLight_Main", "Fog_Main", "PPV_Main",
                        "Terrace_Deck", "Terrace_Step1", "Terrace_Skirt",
                        "Terrace_LogBench", "Terrace_StumpTable")
    remove_exact = {"Land_Main", "FarShoreLow", "Lake_Main", "ShoreRamp",
                    "Lantern_0", "Lantern_1", "LanternStand_0", "LanternStand_1"}
    removed = 0
    for a in list(eas.get_all_level_actors()):
        lbl = a.get_actor_label()
        if lbl.startswith("CABIN_Gable") or lbl.startswith("CABIN_PorchFix"):
            eas.destroy_actor(a)
            removed += 1
            continue
        if lbl in remove_exact or lbl.startswith(("Scatter_", "ShoreLog_", "FarBush_", "FarHill_",
                                                  "BackBush_", "BackHill_", "FabPine_",
                                                  "M1_", "Trail_", "TrailLamp_", "Boardwalk_",
                                                  "Shed_", "ShedLight_", "Plane_", "ISM_", "Cam_")):
            eas.destroy_actor(a)
            removed += 1
            continue
        if not lbl.startswith(by_keep_prefixes):
            # leave unknown actors untouched unless explicitly ours
            pass
    log(f"Cleaned {removed} previous terrain/scatter/camera actors")


def fix_cabin_geometry():
    """Fix the two visual defects flagged in M0 screenshots:
    1. Porch roof was shifted -Y and disconnected from front wall.
    2. Gable triangles above EndS/EndN walls were open to the sky.
    """
    by_label = {a.get_actor_label(): a for a in eas.get_all_level_actors()}
    BP = "/Game/Modular_Rural_Cabin/Meshes/Modular/Blueprints/"

    def spawn_bp(name, label, loc, yaw=0.0):
        bp = unreal.load_asset(f"{BP}{name}.{name}")
        if not bp:
            log(f"WARN: missing cabin BP {name}")
            return None
        cls = bp.generated_class()
        a = eas.spawn_actor_from_class(cls, loc, unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw))
        a.set_actor_label(label)
        return a

    # 1. Re-seat roof modules slightly tighter to wall tops (Z=474.9)
    for lbl, y_pos in (("CABIN_RoofS", -202.0), ("CABIN_RoofN", 202.0)):
        if lbl in by_label:
            by_label[lbl].set_actor_location(unreal.Vector(0.0, y_pos, 470.0), False, False)

    # 2. Close gable triangle gaps at both ends (Wall_Top_4m origin is wall base, max.z=466.9 -> Z=175 hits 641.9 inside roof ridge)
    if unreal.load_asset(f"{BP}Wall_Top_4m.Wall_Top_4m"):
        spawn_bp("Wall_Top_4m", "CABIN_GableS", unreal.Vector(0.0, -400.0, 175.0), 90.0)
        spawn_bp("Wall_Top_4m", "CABIN_GableN", unreal.Vector(0.0, 400.0, 175.0), -90.0)
        log("Added CABIN_GableS/N at Z=175 to seal roof gable triangles")

    # 3. Realign CABIN_Porch & CABIN_PorchRoof flush against the front wall (-200)
    if "CABIN_Porch" in by_label:
        by_label["CABIN_Porch"].set_actor_location(unreal.Vector(-402.0, 0.0, 12.0), False, False)
    if "CABIN_PorchRoof" in by_label:
        eas.destroy_actor(by_label["CABIN_PorchRoof"])
    # Spawn clean aligned Porch_Roof_4x4m raised above door sightline
    pr = spawn_bp("Porch_Roof_4x4m", "CABIN_PorchFix_Roof", unreal.Vector(-385.0, 143.0, 466.0), 0.0)
    if pr:
        o, e = pr.get_actor_bounds(False)
        dy = -o.y
        dx = -195.0 - (o.x + e.x)
        pr.set_actor_location(pr.get_actor_location() + unreal.Vector(dx, dy, 0.0), False, False)
        o2, e2 = pr.get_actor_bounds(False)
        log(f"Porch roof aligned bounds X=[{o2.x-e2.x:.1f},{o2.x+e2.x:.1f}] Y=[{o2.y-e2.y:.1f},{o2.y+e2.y:.1f}] Z=[{o2.z-e2.z:.1f},{o2.z+e2.z:.1f}]")
        # Support post neatly tucked under the right front beam corner
        m_wood_post = unreal.load_asset("/Game/Materials/M_WoodDeck")
        spawn_mesh("/Engine/BasicShapes/Cylinder", "CABIN_PorchFix_PostR",
                   unreal.Vector(-596.0, 148.0, 232.0),
                   scale=unreal.Vector(0.14, 0.14, 4.02), mat=m_wood_post)


def spawn_mesh(mesh_path_or_obj, label, loc, rot=None, scale=None, mat=None, no_collision=False):
    mesh = unreal.load_asset(mesh_path_or_obj) if isinstance(mesh_path_or_obj, str) else mesh_path_or_obj
    if not mesh:
        return None
    a = eas.spawn_actor_from_class(
        unreal.StaticMeshActor, loc, rot or unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0)
    )
    a.set_actor_label(label)
    smc = a.static_mesh_component
    smc.set_static_mesh(mesh)
    if scale:
        a.set_actor_scale3d(scale)
    if mat:
        smc.set_material(0, mat)
    if no_collision:
        smc.set_collision_profile_name("NoCollision")
        smc.set_collision_enabled(unreal.CollisionEnabled.NO_COLLISION)
        smc.set_collision_response_to_all_channels(unreal.CollisionResponseType.ECR_IGNORE)
    return a


def make_ism_group(label: str, mesh_obj, transforms: list, cast_shadow: bool = True, collision: bool = True):
    if not mesh_obj or not transforms:
        return None
    a = eas.spawn_actor_from_class(
        unreal.Actor, unreal.Vector(0.0, 0.0, 0.0), unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0)
    )
    a.set_actor_label(label)
    ism = unreal.ActorToolset.add_component(a, unreal.InstancedStaticMeshComponent, "ISM")
    ism.set_static_mesh(mesh_obj)
    ism.set_editor_property("cast_shadow", cast_shadow)
    ism.set_collision_enabled(
        unreal.CollisionEnabled.QUERY_AND_PHYSICS if collision else unreal.CollisionEnabled.NO_COLLISION
    )
    for t in transforms:
        ism.add_instance(t, True)
    return a


def find_first_asset(candidates: list[str]):
    for p in candidates:
        obj = unreal.load_asset(p)
        if obj:
            return obj
    return None


def main():
    m_terrain = build_island_terrain_material()
    m_water = build_ocean_water_material()
    m_trail = build_trail_material()
    m_wood = unreal.load_asset("/Game/Materials/M_WoodDeck") or m_trail
    m_glow = unreal.load_asset("/Game/Materials/M_LanternGlow")

    terrain_mesh = import_terrain_mesh()
    clean_previous_actors()
    fix_cabin_geometry()

    # 1. Island Terrain & Water
    t_actor = spawn_mesh(terrain_mesh, "M1_IslandTerrain", unreal.Vector(0.0, 0.0, 0.0), mat=m_terrain)
    if t_actor:
        o, e = t_actor.get_actor_bounds(False)
        log(f"Terrain actor bounds X=[{o.x-e.x:.0f},{o.x+e.x:.0f}] Y=[{o.y-e.y:.0f},{o.y+e.y:.0f}] Z=[{o.z-e.z:.0f},{o.z+e.z:.0f}]")

    # Broad ocean + inland lake plane at WATER_Z (no collision so player can wade shallow shore)
    spawn_mesh(
        "/Engine/BasicShapes/Plane",
        "M1_OceanAndLakeWater",
        unreal.Vector(-18000.0, 0.0, WATER_Z),
        scale=unreal.Vector(1400.0, 1400.0, 1.0),
        mat=m_water,
        no_collision=True,
    )

    # 2. Coastal Plane Arrival Landmark (Cessna 172)
    # Measured local bounds: X extent=135 (height), Y extent=546 (wingspan), Z extent=407 (fuselage length)
    # So pitch=-90 lays fuselage horizontal & wheels downward onto the coastal gravel pad.
    px, py, pz = META["plane_pos"]
    cessna_skm = unreal.load_asset("/Game/Fab/Cessna_172_Aircraft/cessna/SkeletalMeshes/cessna.cessna")
    if cessna_skm:
        pa = eas.spawn_actor_from_class(
            unreal.SkeletalMeshActor,
            unreal.Vector(px, py, pz + 200.0),
            unreal.Rotator(roll=0.0, pitch=-90.0, yaw=138.0),
        )
        pa.set_actor_label("Plane_Cessna172")
        skc = pa.skeletal_mesh_component
        skc.set_skeletal_mesh(cessna_skm)
        skc.set_collision_enabled(unreal.CollisionEnabled.QUERY_AND_PHYSICS)
        o, e = pa.get_actor_bounds(False)
        delta_z = pz - (o.z - e.z)
        pa.set_actor_location(unreal.Vector(px, py, pz + 200.0 + delta_z - 256.0), False, False)
        o2, e2 = pa.get_actor_bounds(False)
        log(f"Placed Cessna 172 at ({px:.0f},{py:.0f},{pa.get_actor_location().z:.1f}), world_ext={e2.x:.0f}x{e2.y:.0f}x{e2.z:.0f}, min_z={o2.z-e2.z:.1f}")
    else:
        log("WARN: Cessna 172 asset not found")

    # 3. Gravel trail ribbons along hiked path (trail_samples already includes +3cm over island_height)
    for i, (tx, ty, tz, pitch, yaw) in enumerate(META["trail_samples"]):
        spawn_mesh(
            "/Engine/BasicShapes/Plane",
            f"Trail_Seg_{i}",
            unreal.Vector(tx, ty, tz - 1.0),
            rot=unreal.Rotator(roll=0.0, pitch=pitch, yaw=yaw),
            scale=unreal.Vector(5.4, 3.2, 1.0),
            mat=m_trail,
            no_collision=True,
        )

    # 4. TidewatchLite Boardwalk across the pine ravine (segment 3: P3 -> P4)
    p3 = META["trail_points"][3]
    p4 = META["trail_points"][4]
    bw_deck = unreal.load_asset("/Game/TidewatchLite/Meshes/SM_TW_BW_Deck_2m_Spline.SM_TW_BW_Deck_2m_Spline")
    bw_pile = unreal.load_asset("/Game/TidewatchLite/Meshes/SM_TW_BW_Pile_Bent_2m.SM_TW_BW_Pile_Bent_2m")
    bw_rail = unreal.load_asset("/Game/TidewatchLite/Meshes/SM_TW_BW_Rail_2m_Spline.SM_TW_BW_Rail_2m_Spline")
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
            spawn_mesh(bw_deck, f"Boardwalk_Deck_{k}", unreal.Vector(bx, by, bz),
                       rot=unreal.Rotator(roll=0.0, pitch=bw_pitch, yaw=bw_yaw),
                       scale=unreal.Vector(1.05, 1.35, 1.0))
            if bw_pile and k % 2 == 0:
                spawn_mesh(bw_pile, f"Boardwalk_Pile_{k}", unreal.Vector(bx, by, bz - 180.0),
                           rot=unreal.Rotator(roll=0.0, pitch=0.0, yaw=bw_yaw),
                           scale=unreal.Vector(1.0, 1.3, 1.1))
            if bw_rail:
                nx = -(p4[1] - p3[1]) / bw_len
                ny = (p4[0] - p3[0]) / bw_len
                for s_idx, side in enumerate((-125.0, 125.0)):
                    spawn_mesh(bw_rail, f"Boardwalk_Rail_{k}_{s_idx}",
                               unreal.Vector(bx + nx * side, by + ny * side, bz + 8.0),
                               rot=unreal.Rotator(roll=0.0, pitch=bw_pitch, yaw=bw_yaw))
        log(f"Built TidewatchLite ravine boardwalk ({n_seg} segments)")

    # 5. Subtle warm trail marker lamps (low knee-height wood posts)
    for i, (lx, ly, lz, seg_i) in enumerate(META["lamps"]):
        spawn_mesh("/Engine/BasicShapes/Cylinder", f"TrailLamp_Post_{i}",
                   unreal.Vector(lx, ly, lz + 48.0), scale=unreal.Vector(0.11, 0.11, 0.96), mat=m_wood)
        spawn_mesh("/Engine/BasicShapes/Cube", f"TrailLamp_Cap_{i}",
                   unreal.Vector(lx, ly, lz + 102.0), scale=unreal.Vector(0.18, 0.18, 0.22),
                   mat=m_glow, no_collision=True)
        pl = eas.spawn_actor_from_class(unreal.PointLight, unreal.Vector(lx, ly, lz + 115.0),
                                        unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0))
        pl.set_actor_label(f"TrailLamp_Light_{i}")
        plc = pl.get_component_by_class(unreal.PointLightComponent)
        plc.set_editor_property("intensity", 24.0)
        plc.set_editor_property("attenuation_radius", 850.0)
        plc.set_editor_property("light_color", unreal.Color(r=255, g=172, b=92, a=255))
        plc.set_editor_property("cast_shadows", False)

    # 6. Lao Gu's Pier Shed (across the inland lake, future Horizon Beacon landmark)
    sx, sy, sz = META["shed_pos"]
    BP = "/Game/Modular_Rural_Cabin/Meshes/Modular/Blueprints/"
    def sbp(name, lbl, ox, oy, oz, yaw=0.0):
        bp = unreal.load_asset(f"{BP}{name}.{name}")
        if not bp:
            return
        a = eas.spawn_actor_from_class(bp.generated_class(),
                                       unreal.Vector(sx + ox, sy + oy, sz + oz),
                                       unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw))
        a.set_actor_label(lbl)

    spawn_mesh("/Engine/BasicShapes/Cube", "Shed_Base", unreal.Vector(sx, sy, sz + 20.0),
               scale=unreal.Vector(5.2, 5.2, 0.45), mat=m_wood)
    sbp("Wall_Door_Window_A_4m", "Shed_Front", 0.0, -200.0, 42.0, 90.0)
    sbp("Wall_4m", "Shed_Back", 0.0, 200.0, 42.0, -90.0)
    sbp("Wall_Window_4m", "Shed_SideW", -200.0, 0.0, 42.0, 0.0)
    sbp("Wall_Window_4m", "Shed_SideE", 200.0, 0.0, 42.0, 180.0)
    sbp("Roof_Both_Ends_4m", "Shed_Roof", 0.0, 0.0, 345.0, 0.0)
    sl = eas.spawn_actor_from_class(unreal.PointLight, unreal.Vector(sx, sy - 260.0, sz + 215.0),
                                    unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0))
    sl.set_actor_label("ShedLight_Main")
    slc = sl.get_component_by_class(unreal.PointLightComponent)
    slc.set_editor_property("intensity", 48.0)
    slc.set_editor_property("attenuation_radius", 1400.0)
    slc.set_editor_property("light_color", unreal.Color(r=255, g=178, b=102, a=255))
    slc.set_editor_property("cast_shadows", False)

    # Lao Gu wooden pier extending South (-Y) into the inland lake
    if bw_deck:
        for k in range(8):
            py_p = sy - 320.0 - k * 200.0
            spawn_mesh(bw_deck, f"Shed_PierDeck_{k}", unreal.Vector(sx, py_p, WATER_Z + 115.0),
                       rot=unreal.Rotator(roll=0.0, pitch=0.0, yaw=-90.0),
                       scale=unreal.Vector(1.05, 1.35, 1.0))
            if bw_pile and k % 2 == 1:
                spawn_mesh(bw_pile, f"Shed_PierPile_{k}", unreal.Vector(sx, py_p, WATER_Z - 65.0),
                           rot=unreal.Rotator(roll=0.0, pitch=0.0, yaw=-90.0),
                           scale=unreal.Vector(1.0, 1.3, 1.0))

    # 7. Batched ISM Vegetation & Rocks (prefers Megaplants/Megascans if downloaded, clean fallback otherwise)
    pine_assets = [
        p for p in [
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/SM_Pine_Tree_01.SM_Pine_Tree_01",
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/SM_Pine_Tree_02.SM_Pine_Tree_02",
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/SM_Pine_Tree_03.SM_Pine_Tree_03",
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/SM_Pine_Tree_04.SM_Pine_Tree_04",
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/SM_Pine_Tree_05.SM_Pine_Tree_05",
        ] if unreal.load_asset(p)
    ]
    # Include any imported Megaplant Baltic Pine static mesh if present
    mp_all = eal.list_assets("/Game/Megaplant_Library", recursive=True, include_folder=False)
    mp_pines = [p for p in mp_all if "Pine" in str(p) and ("Tree" in str(p) or "SM_" in str(p)) and "Branch" not in str(p)]
    if mp_pines:
        log(f"Found {len(mp_pines)} Megaplant pine assets")

    rng = random.Random(101)
    pine_buckets = [[] for _ in pine_assets]
    pine_mins = []
    pine_heights = []
    for pp in pine_assets:
        m = unreal.load_asset(pp)
        bb = m.get_bounding_box()
        pine_mins.append(bb.min.z)
        pine_heights.append(max(10.0, bb.max.z - bb.min.z))

    for x, y, z, sc, yaw in META["trees"]:
        idx = rng.randrange(len(pine_assets))
        target_h = 1350.0 * sc
        s = target_h / pine_heights[idx]
        loc = unreal.Vector(x, y, z - pine_mins[idx] * s - 22.0)
        pine_buckets[idx].append(unreal.Transform(loc, unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw), unreal.Vector(s, s, s)))

    for idx, pp in enumerate(pine_assets):
        make_ism_group(f"ISM_Pine_{idx}", unreal.load_asset(pp), pine_buckets[idx], cast_shadow=True, collision=True)

    # Ferns (CC0 fern_02_a fallback; Bracken_Fern Megaplant dynamic wind pilot placed separately)
    fern_mesh = find_first_asset(["/Game/CC0Import/models/bush_shrub/StaticMeshes/fern_02_a.fern_02_a"])
    fern_t = [unreal.Transform(unreal.Vector(x, y, z - 6.0), unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw),
                               unreal.Vector(sc * 2.4, sc * 2.4, sc * 2.4)) for x, y, z, sc, yaw in META["ferns"]]
    make_ism_group("ISM_Ferns", fern_mesh, fern_t, cast_shadow=False, collision=False)

    # Shrubs
    shrub_mesh = find_first_asset(["/Game/CC0Import/models/shrub_meadow/StaticMeshes/shrub_03_a.shrub_03_a"])
    shrub_t = [unreal.Transform(unreal.Vector(x, y, z - 10.0), unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw),
                                unreal.Vector(sc * 2.6, sc * 2.6, sc * 2.6)) for x, y, z, sc, yaw in META["shrubs"]]
    make_ism_group("ISM_Shrubs", shrub_mesh, shrub_t, cast_shadow=True, collision=False)

    # Rocks & Mossy Boulders
    rock1 = find_first_asset(["/Game/CC0Import/models/moss_rocks/StaticMeshes/rock_moss_set_01_rock01.rock_moss_set_01_rock01",
                              "/Game/CC0Import/models/boulder_rock_1/StaticMeshes/boulder_rock_1.boulder_rock_1"])
    rock2 = find_first_asset(["/Game/CC0Import/models/boulder_rock_2/StaticMeshes/boulder_rock_2.boulder_rock_2"])
    r1_t, r2_t = [], []
    for k, (x, y, z, sc, yaw) in enumerate(META["rocks"]):
        t = unreal.Transform(unreal.Vector(x, y, z - 25.0), unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw),
                             unreal.Vector(sc * 1.8, sc * 1.8, sc * 1.5))
        (r1_t if k % 2 == 0 else r2_t).append(t)
    make_ism_group("ISM_Rocks_A", rock1, r1_t, cast_shadow=True, collision=True)
    make_ism_group("ISM_Rocks_B", rock2, r2_t, cast_shadow=True, collision=True)

    # Lakeshore Reeds / Cat_Tail
    reed_mesh = find_first_asset(["/Game/Modular_Rural_Cabin/Meshes/Foliage/Cat_Tail.Cat_Tail",
                                  "/Game/Modular_Rural_Cabin/Meshes/Foliage/Cat_Tail_2.Cat_Tail_2"])
    reed_t = [unreal.Transform(unreal.Vector(x, y, z - 12.0), unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw),
                               unreal.Vector(sc * 1.4, sc * 1.4, sc * 1.4)) for x, y, z, sc, yaw in META["reeds"]]
    make_ism_group("ISM_Reeds", reed_mesh, reed_t, cast_shadow=False, collision=False)

    # 7.5 DynamicWind / Megaplants Pilot (real SkeletalMesh Nanite Foliage ferns & reeds along trail/shore)
    mp_fern_paths = [
        "/Game/Megaplant_Library/Plant_Bracken_Fern/Plant_Bracken_Fern_01_A.Plant_Bracken_Fern_01_A",
        "/Game/Megaplant_Library/Plant_Bracken_Fern/Plant_Bracken_Fern_01_B.Plant_Bracken_Fern_01_B",
        "/Game/Megaplant_Library/Plant_Bracken_Fern/Plant_Bracken_Fern_01_C.Plant_Bracken_Fern_01_C",
    ]
    mp_ferns = [unreal.load_asset(p) for p in mp_fern_paths if unreal.load_asset(p)]
    if mp_ferns:
        placed_dw = 0
        for idx, (x, y, z, sc, yaw) in enumerate(META["ferns"][:24]):
            skm = mp_ferns[idx % len(mp_ferns)]
            fa = eas.spawn_actor_from_class(
                unreal.SkeletalMeshActor,
                unreal.Vector(x, y, z - 4.0),
                unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw),
            )
            fa.set_actor_label(f"M1_MegaplantFern_{idx}")
            fsc = fa.skeletal_mesh_component
            fsc.set_skeletal_mesh(skm)
            fa.set_actor_scale3d(unreal.Vector(sc * 1.15, sc * 1.15, sc * 1.15))
            fsc.set_collision_enabled(unreal.CollisionEnabled.NO_COLLISION)
            placed_dw += 1
        log(f"Placed {placed_dw} Quixel Megaplants Bracken Fern SkeletalMeshes (DynamicWind pilot)")

    mp_bulrush_paths = [
        "/Game/Megaplant_Library/Plant_Bulrush/Plant_Common_Bulrush_01_A.Plant_Common_Bulrush_01_A",
        "/Game/Megaplant_Library/Plant_Bulrush/Plant_Common_Bulrush_01_B.Plant_Common_Bulrush_01_B",
        "/Game/Megaplant_Library/Plant_Bulrush/Plant_Common_Bulrush_01_C.Plant_Common_Bulrush_01_C",
    ]
    mp_reeds = [unreal.load_asset(p) for p in mp_bulrush_paths if unreal.load_asset(p)]
    if mp_reeds:
        for idx, (x, y, z, sc, yaw) in enumerate(META["reeds"][:24]):
            skm = mp_reeds[idx % len(mp_reeds)]
            ra = eas.spawn_actor_from_class(
                unreal.SkeletalMeshActor,
                unreal.Vector(x, y, z - 8.0),
                unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw),
            )
            ra.set_actor_label(f"M1_MegaplantReed_{idx}")
            rsc = ra.skeletal_mesh_component
            rsc.set_skeletal_mesh(skm)
            ra.set_actor_scale3d(unreal.Vector(sc * 1.1, sc * 1.1, sc * 1.1))
            rsc.set_collision_enabled(unreal.CollisionEnabled.NO_COLLISION)
        log(f"Placed 24 Quixel Megaplants Bulrush SkeletalMeshes on lakeshore")

    # 8. Move PlayerStart to Coastal Arrival Spawn (facing trail, plane behind player)
    # Snap strictly using a downward line trace against M1_IslandTerrain so capsule lands flush!
    sp_x, sp_y, sp_z = META["spawn_pos"]
    p1_x, p1_y, p1_z = META["trail_points"][1]
    ues = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem)
    ew = ues.get_editor_world()
    if ew:
        h_sp = unreal.SystemLibrary.line_trace_single(
            ew, unreal.Vector(sp_x, sp_y, sp_z + 2000.0), unreal.Vector(sp_x, sp_y, sp_z - 2000.0),
            unreal.TraceTypeQuery.ECC_VISIBILITY, True, [],
            unreal.DrawDebugTrace.NONE, True
        )
        if h_sp:
            sp_z = h_sp.to_tuple()[5].z
            log(f"PlayerStart ground trace hit Z={sp_z:.2f} actor={h_sp.to_tuple()[9].get_actor_label()}")
    by_label = {a.get_actor_label(): a for a in eas.get_all_level_actors()}
    if "PlayerStart_Main" in by_label:
        ps = by_label["PlayerStart_Main"]
        ps.set_actor_location(unreal.Vector(sp_x, sp_y, sp_z + 92.0), False, False)
        # Keep pitch & roll strictly 0 so the first-person camera starts level!
        spawn_yaw = look_at(unreal.Vector(sp_x, sp_y, sp_z), unreal.Vector(p1_x, p1_y, sp_z)).yaw
        ps.set_actor_rotation(unreal.Rotator(roll=0.0, pitch=0.0, yaw=spawn_yaw), False)

    # 9. Balanced daytime lighting (NO AEM_MANUAL exposure lock! Use Color keyword args!)
    if "Sun_Main" in by_label:
        s = by_label["Sun_Main"]
        s.set_actor_rotation(unreal.Rotator(roll=0.0, pitch=-34.0, yaw=44.0), False)
        sc_c = s.get_component_by_class(unreal.DirectionalLightComponent)
        sc_c.set_editor_property("intensity", 5.4)
        sc_c.set_editor_property("light_color", unreal.Color(r=255, g=242, b=224, a=255))
    if "SkyLight_Main" in by_label:
        sk = by_label["SkyLight_Main"].get_component_by_class(unreal.SkyLightComponent)
        sk.set_editor_property("intensity", 2.0)
        sk.set_editor_property("light_color", unreal.Color(r=218, g=232, b=255, a=255))
        sk.recapture_sky()
    for lname in ("CABIN_Light_0", "CABIN_Light_1", "CABIN_Light_2", "PorchLight"):
        if lname in by_label:
            lc = by_label[lname].get_component_by_class(unreal.PointLightComponent)
            if lc:
                lc.set_editor_property("light_color", unreal.Color(r=255, g=186, b=112, a=255))
    if "Fog_Main" in by_label:
        fc = by_label["Fog_Main"].get_component_by_class(unreal.ExponentialHeightFogComponent)
        fc.set_editor_property("fog_density", 0.0022)
        if not set_prop(fc, "fog_inscattering_luminance", unreal.LinearColor(0.52, 0.65, 0.80, 1.0)):
            set_prop(fc, "fog_inscattering_color", unreal.LinearColor(0.52, 0.65, 0.80, 1.0))

    # 10. Verification CineCameraActors (16:9, natural focal lengths)
    rx, ry, rz = META["reveal_pos"]
    bw_mid_x = (p3[0] + p4[0]) * 0.5
    bw_mid_y = (p3[1] + p4[1]) * 0.5
    bw_mid_z = (p3[2] + p4[2]) * 0.5
    CAMS = {
        "Cam_CoastSpawn": ((sp_x, sp_y, sp_z + 175.0), (p1_x, p1_y, p1_z + 135.0), 68),
        "Cam_CoastPlane": ((sp_x + 560.0, sp_y + 1150.0, sp_z + 215.0), (px, py, pz + 65.0), 58),
        "Cam_Boardwalk": ((p3[0] + 150.0, p3[1] - 40.0, p3[2] + 190.0), (bw_mid_x + 600.0, bw_mid_y + 100.0, bw_mid_z + 110.0), 64),
        "Cam_RevealOverlook": ((rx, ry, rz + 220.0), (-800.0, 650.0, 180.0), 58),
        "Cam_HeroExterior": ((-2950.0, -2100.0, 680.0), (0.0, 0.0, 320.0), 54),
        "Cam_LakeDusk": ((-5200.0, 1600.0, 220.0), (-800.0, 900.0, 260.0), 60),
        "Cam_Interior": ((60.0, 0.0, 333.0), (-3800.0, 200.0, 200.0), 72),
    }
    for cname, (loc, tgt, hfov_deg) in CAMS.items():
        lv = unreal.Vector(*loc)
        cam = eas.spawn_actor_from_class(unreal.CineCameraActor, lv, look_at(lv, unreal.Vector(*tgt)))
        cam.set_actor_label(cname)
        focal = 18.0 / math.tan(math.radians(hfov_deg / 2.0))
        cam.camera_component.set_editor_property("current_focal_length", focal)

    # 11. Save reusable PCG asset skeleton (/Game/PCG/PCG_IslandScatter)
    ensure_folder("/Game/PCG")
    pcg_path = "/Game/PCG/PCG_IslandScatter"
    if not eal.does_asset_exist(pcg_path):
        unreal.AssetToolsHelpers.get_asset_tools().create_asset(
            "PCG_IslandScatter", "/Game/PCG", unreal.PCGGraph, unreal.PCGGraphFactory()
        )
        eal.save_asset(pcg_path)

    les.save_current_level()
    summary = {
        "status": "OK",
        "water_z": WATER_Z,
        "trees": len(META["trees"]),
        "ferns": len(META["ferns"]),
        "shrubs": len(META["shrubs"]),
        "rocks": len(META["rocks"]),
        "reeds": len(META["reeds"]),
        "lamps": len(META["lamps"]),
        "cameras": list(CAMS.keys()),
        "total_actors": len(eas.get_all_level_actors()),
    }
    with open(Path(PROJ_DIR) / "Saved" / "m1_build_summary.json", "w", encoding="utf-8") as f:
        json.dump(summary, f, indent=2)
    log(f"DONE: {summary}")


main()
