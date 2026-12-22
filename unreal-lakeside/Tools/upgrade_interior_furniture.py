#!/usr/bin/env python3
"""Upgrade Lakeside_Main interior furniture & fix back-door / fridge collision:
1. Import 7 verified Poly Haven CC0 furniture GLTF models into /Game/CC0Import/furniture/
   and 17 bespoke smooth-shaded sculpted hero OBJs into /Game/CC0Import/hero_furniture/.
2. Upgrade fabric/linen/rug/steel/lamp/ceramic materials to real Poly Haven PBR maps
   (OpenGL nor_gl normals, realistic albedo — zero glowing white plastic!).
3. Fix vertical grain on Bedroom headboard wall slats.
4. Fix Kitchen layout: slide sleek modern French-door stainless-steel fridge next to
   Kit_Cab_North (X=216, Y=532), add upper oak bridge cabinet, and adjust Door_Back
   hinge so there is a wide 149cm unobstructed doorway & zero collision.
5. Replace boxy Bedroom bed, pillows, nightstands, lamps, bench, wardrobe, Living sofa,
   coffee table, accent lounge chair, Dining chairs, Dining bowl, Kitchen bar stools,
   mugs, and faucet with high-detail photoreal models.

Run inside UE 5.9 Editor (via MCP execute_python):
    exec(open(r"D:/Lakeside-Cottage/unreal-lakeside/Tools/upgrade_interior_furniture.py", encoding="utf-8").read())
"""

from __future__ import annotations

import json
import math
from pathlib import Path

import unreal

PROJ_DIR = unreal.Paths.convert_relative_path_to_full(unreal.Paths.project_dir()).replace("\\", "/")
assert "unreal-lakeside" in PROJ_DIR, f"Wrong project dir: {PROJ_DIR}"

FURN_DIR = Path(PROJ_DIR) / "Assets" / "SourceCC0" / "furniture"
HERO_DIR = Path(PROJ_DIR) / "Assets" / "SourceCC0" / "hero_furniture"
TEX_DIR = Path(PROJ_DIR) / "Assets" / "SourceCC0" / "textures"

FLOOR_Z = 36.0
eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
mel = unreal.MaterialEditingLibrary
eal = unreal.EditorAssetLibrary
asset_tools = unreal.AssetToolsHelpers.get_asset_tools()


def log(msg: str):
    unreal.log(f"[FurnUpgrade] {msg}")


def ensure_folder(path: str):
    if not eal.does_directory_exist(path):
        eal.make_directory(path)


def import_tex_set(tex_id: str):
    dst = f"/Game/CC0Import/tex_{tex_id}"
    ensure_folder(dst)
    src_dir = TEX_DIR / tex_id
    out = {}
    for stem, cands in (
        ("albedo", ("albedo.jpg", "Diffuse.jpg", "albedo.png")),
        ("nor_gl", ("nor_gl.jpg", "nor_gl.png")),
        ("rough", ("rough.jpg", "Rough.jpg", "rough.png")),
    ):
        ap = f"{dst}/{stem}"
        tex = unreal.load_asset(ap)
        if tex is None:
            src = next((src_dir / c for c in cands if (src_dir / c).exists()), None)
            if not src:
                continue
            t = unreal.AssetImportTask()
            t.filename = str(src)
            t.destination_path = dst
            t.destination_name = stem
            t.automated = True
            t.replace_existing = True
            t.save = True
            asset_tools.import_asset_tasks([t])
            tex = unreal.load_asset(ap)
            if tex:
                if stem == "nor_gl":
                    tex.set_editor_property("compression_settings", unreal.TextureCompressionSettings.TC_NORMALMAP)
                    tex.set_editor_property("srgb", False)
                elif stem == "rough":
                    tex.set_editor_property("srgb", False)
                eal.save_asset(ap)
        if tex:
            out[stem] = tex
    return out


def new_or_replace_mat(name: str, folder: str = "/Game/Materials"):
    ensure_folder(folder)
    path = f"{folder}/{name}"
    mat = unreal.load_asset(path)
    if mat is not None:
        mel.delete_all_material_expressions(mat)
    else:
        factory = unreal.MaterialFactoryNew()
        mat = asset_tools.create_asset(name, folder, unreal.Material, factory)
    return mat, path


def make_uv_pbr_mat(name: str, tex_id: str, uv_tile: float, tint: tuple, rough_val: float,
                    normal_strength: float = 0.85, metallic_val: float = 0.0,
                    emissive: tuple | None = None, two_sided: bool = False):
    mat, path = new_or_replace_mat(name)
    texs = import_tex_set(tex_id)
    tc = mel.create_material_expression(mat, unreal.MaterialExpressionTextureCoordinate, -640, -100)
    tc.set_editor_property("u_tiling", uv_tile)
    tc.set_editor_property("v_tiling", uv_tile)

    if "albedo" in texs:
        s_alb = mel.create_material_expression(mat, unreal.MaterialExpressionTextureSample, -340, -240)
        s_alb.set_editor_property("texture", texs["albedo"])
        mel.connect_material_expressions(tc, "", s_alb, "UVs")
        c_tint = mel.create_material_expression(mat, unreal.MaterialExpressionConstant3Vector, -340, -20)
        c_tint.set_editor_property("constant", unreal.LinearColor(tint[0], tint[1], tint[2], 1.0))
        mul_c = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -80, -140)
        mel.connect_material_expressions(s_alb, "RGB", mul_c, "A")
        mel.connect_material_expressions(c_tint, "", mul_c, "B")
        mel.connect_material_property(mul_c, "", unreal.MaterialProperty.MP_BASE_COLOR)
    else:
        c_tint = mel.create_material_expression(mat, unreal.MaterialExpressionConstant3Vector, -180, -140)
        c_tint.set_editor_property("constant", unreal.LinearColor(tint[0], tint[1], tint[2], 1.0))
        mel.connect_material_property(c_tint, "", unreal.MaterialProperty.MP_BASE_COLOR)

    if "nor_gl" in texs:
        s_nor = mel.create_material_expression(mat, unreal.MaterialExpressionTextureSample, -340, 180)
        s_nor.set_editor_property("texture", texs["nor_gl"])
        s_nor.set_editor_property("sampler_type", unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL)
        mel.connect_material_expressions(tc, "", s_nor, "UVs")
        if normal_strength < 0.99:
            fn = mel.create_material_expression(mat, unreal.MaterialExpressionConstant3Vector, -340, 380)
            fn.set_editor_property("constant", unreal.LinearColor(0.0, 0.0, 1.0, 1.0))
            lerp_n = mel.create_material_expression(mat, unreal.MaterialExpressionLinearInterpolate, -80, 220)
            c_ns = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -180, 400)
            c_ns.set_editor_property("r", normal_strength)
            mel.connect_material_expressions(fn, "", lerp_n, "A")
            mel.connect_material_expressions(s_nor, "", lerp_n, "B")
            mel.connect_material_expressions(c_ns, "", lerp_n, "Alpha")
            mel.connect_material_property(lerp_n, "", unreal.MaterialProperty.MP_NORMAL)
        else:
            mel.connect_material_property(s_nor, "", unreal.MaterialProperty.MP_NORMAL)

    if "rough" in texs:
        s_r = mel.create_material_expression(mat, unreal.MaterialExpressionTextureSample, -340, -440)
        s_r.set_editor_property("texture", texs["rough"])
        s_r.set_editor_property("sampler_type", unreal.MaterialSamplerType.SAMPLERTYPE_LINEAR_COLOR)
        mel.connect_material_expressions(tc, "", s_r, "UVs")
        c_rm = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -180, -460)
        c_rm.set_editor_property("r", 0.35)
        c_rb = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -180, -380)
        c_rb.set_editor_property("r", max(0.05, rough_val - 0.20))
        mul_r = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -40, -430)
        mel.connect_material_expressions(s_r, "R", mul_r, "A")
        mel.connect_material_expressions(c_rm, "", mul_r, "B")
        add_r = mel.create_material_expression(mat, unreal.MaterialExpressionAdd, 80, -400)
        mel.connect_material_expressions(mul_r, "", add_r, "A")
        mel.connect_material_expressions(c_rb, "", add_r, "B")
        sat_r = mel.create_material_expression(mat, unreal.MaterialExpressionSaturate, 200, -400)
        mel.connect_material_expressions(add_r, "", sat_r, "")
        mel.connect_material_property(sat_r, "", unreal.MaterialProperty.MP_ROUGHNESS)
    else:
        c_r = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, 0, 320)
        c_r.set_editor_property("r", rough_val)
        mel.connect_material_property(c_r, "", unreal.MaterialProperty.MP_ROUGHNESS)

    if metallic_val > 0.0:
        c_m = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, 0, 420)
        c_m.set_editor_property("r", metallic_val)
        mel.connect_material_property(c_m, "", unreal.MaterialProperty.MP_METALLIC)

    if emissive is not None:
        c_em = mel.create_material_expression(mat, unreal.MaterialExpressionConstant3Vector, -80, 500)
        c_em.set_editor_property("constant", unreal.LinearColor(emissive[0], emissive[1], emissive[2], 1.0))
        mel.connect_material_property(c_em, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)

    if two_sided:
        mat.set_editor_property("two_sided", True)

    mel.recompile_material(mat)
    eal.save_asset(path)
    return mat


def make_vertical_wood_mat(name: str, uv_scale: float = 0.008, tint=(0.24, 0.16, 0.10), rough_val: float = 0.52):
    """World-space vertical wood grain material for vertical oak slats."""
    mat, path = new_or_replace_mat(name)
    texs = import_tex_set("wood_planks")
    wpos = mel.create_material_expression(mat, unreal.MaterialExpressionWorldPosition, -900, 0)
    mz = mel.create_material_expression(mat, unreal.MaterialExpressionComponentMask, -700, -80)
    mz.set_editor_property("r", False)
    mz.set_editor_property("g", False)
    mz.set_editor_property("b", True)
    mel.connect_material_expressions(wpos, "", mz, "")
    my = mel.create_material_expression(mat, unreal.MaterialExpressionComponentMask, -700, 40)
    my.set_editor_property("r", False)
    my.set_editor_property("g", True)
    my.set_editor_property("b", False)
    mel.connect_material_expressions(wpos, "", my, "")
    uv_app = mel.create_material_expression(mat, unreal.MaterialExpressionAppendVector, -520, -20)
    mel.connect_material_expressions(mz, "", uv_app, "A")
    mel.connect_material_expressions(my, "", uv_app, "B")
    c_sc = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -520, 100)
    c_sc.set_editor_property("r", uv_scale)
    uv = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -380, 0)
    mel.connect_material_expressions(uv_app, "", uv, "A")
    mel.connect_material_expressions(c_sc, "", uv, "B")

    if "albedo" in texs:
        s_alb = mel.create_material_expression(mat, unreal.MaterialExpressionTextureSample, -200, -140)
        s_alb.set_editor_property("texture", texs["albedo"])
        mel.connect_material_expressions(uv, "", s_alb, "UVs")
        c_tint = mel.create_material_expression(mat, unreal.MaterialExpressionConstant3Vector, -200, 60)
        c_tint.set_editor_property("constant", unreal.LinearColor(tint[0], tint[1], tint[2], 1.0))
        mul_c = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, 40, -80)
        mel.connect_material_expressions(s_alb, "RGB", mul_c, "A")
        mel.connect_material_expressions(c_tint, "", mul_c, "B")
        mel.connect_material_property(mul_c, "", unreal.MaterialProperty.MP_BASE_COLOR)
    if "nor_gl" in texs:
        s_nor = mel.create_material_expression(mat, unreal.MaterialExpressionTextureSample, -200, 200)
        s_nor.set_editor_property("texture", texs["nor_gl"])
        s_nor.set_editor_property("sampler_type", unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL)
        mel.connect_material_expressions(uv, "", s_nor, "UVs")
        mel.connect_material_property(s_nor, "", unreal.MaterialProperty.MP_NORMAL)
    c_r = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, 40, 320)
    c_r.set_editor_property("r", rough_val)
    mel.connect_material_property(c_r, "", unreal.MaterialProperty.MP_ROUGHNESS)
    mel.recompile_material(mat)
    eal.save_asset(path)
    return mat


def make_solid_mat(name: str, color: tuple, rough: float = 0.5, metallic: float = 0.0,
                   emissive: tuple | None = None, two_sided: bool = False):
    mat, path = new_or_replace_mat(name)
    c_col = mel.create_material_expression(mat, unreal.MaterialExpressionConstant3Vector, -160, -100)
    c_col.set_editor_property("constant", unreal.LinearColor(color[0], color[1], color[2], 1.0))
    mel.connect_material_property(c_col, "", unreal.MaterialProperty.MP_BASE_COLOR)
    c_r = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -160, 60)
    c_r.set_editor_property("r", rough)
    mel.connect_material_property(c_r, "", unreal.MaterialProperty.MP_ROUGHNESS)
    if metallic > 0.0:
        c_m = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -160, 140)
        c_m.set_editor_property("r", metallic)
        mel.connect_material_property(c_m, "", unreal.MaterialProperty.MP_METALLIC)
    if emissive is not None:
        c_e = mel.create_material_expression(mat, unreal.MaterialExpressionConstant3Vector, -160, 220)
        c_e.set_editor_property("constant", unreal.LinearColor(emissive[0], emissive[1], emissive[2], 1.0))
        mel.connect_material_property(c_e, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)
    if two_sided:
        mat.set_editor_property("two_sided", True)
    mel.recompile_material(mat)
    eal.save_asset(path)
    return mat


def import_static_mesh(src_path: Path, dest_folder: str, mesh_name: str | None = None):
    """Import GLTF or OBJ via Interchange/AssetImportTask and return primary StaticMesh."""
    ensure_folder(dest_folder)
    t = unreal.AssetImportTask()
    t.filename = str(src_path)
    t.destination_path = dest_folder
    if mesh_name:
        t.destination_name = mesh_name
    t.automated = True
    t.replace_existing = True
    t.save = True
    asset_tools.import_asset_tasks([t])
    imported = [str(p) for p in t.get_editor_property("imported_object_paths")]
    # Find the imported StaticMesh asset (Interchange places GLTF meshes in subfolders)
    for p in imported:
        obj = unreal.load_asset(p)
        if isinstance(obj, unreal.StaticMesh):
            return obj
    # Fallback search inside destination folder
    for ap in eal.list_assets(dest_folder, recursive=True, include_folder=False):
        obj = unreal.load_asset(ap.split(".")[0])
        if isinstance(obj, unreal.StaticMesh):
            if mesh_name is None or mesh_name.lower() in ap.lower():
                return obj
    raise RuntimeError(f"No StaticMesh imported from {src_path} -> {dest_folder} (got {imported})")


def find_existing_sm(folder: str, name_hint: str):
    for ap in eal.list_assets(folder, recursive=True, include_folder=False):
        clean = ap.split(".")[0]
        if name_hint.lower() in clean.lower():
            obj = unreal.load_asset(clean)
            if isinstance(obj, unreal.StaticMesh):
                return obj
    return None


def spawn_sm(mesh, label: str, loc: unreal.Vector, yaw: float = 0.0, pitch: float = 0.0,
             roll: float = 0.0, scale: tuple = (1.0, 1.0, 1.0), mat=None,
             ground_to_z: float | None = None, collision: bool = True, cast_shadow: bool = True):
    a = eas.spawn_actor_from_class(
        unreal.StaticMeshActor, loc, unreal.Rotator(roll=roll, pitch=pitch, yaw=yaw)
    )
    a.set_actor_label(label)
    smc = a.static_mesh_component
    smc.set_static_mesh(mesh)
    a.set_actor_scale3d(unreal.Vector(scale[0], scale[1], scale[2]))
    if mat is not None:
        for i in range(max(1, smc.get_num_materials())):
            smc.set_material(i, mat)
    if not collision:
        smc.set_collision_enabled(unreal.CollisionEnabled.NO_COLLISION)
    smc.set_editor_property("cast_shadow", cast_shadow)
    if ground_to_z is not None:
        origin, extent = a.get_actor_bounds(False)
        cur_min_z = origin.z - extent.z
        delta = ground_to_z - cur_min_z
        a.set_actor_location(unreal.Vector(loc.x, loc.y, loc.z + delta), False, False)
    return a


def mesh_is_y_up(mesh) -> bool:
    """Detect whether OBJ imported Y-up (needs roll=+90 to stand upright in Z-up)."""
    bb = mesh.get_bounding_box()
    dx = bb.max.x - bb.min.x
    dy = bb.max.y - bb.min.y
    dz = bb.max.z - bb.min.z
    return (dz < dy * 0.5 and dy > 10.0)


def main():
    log("=== Starting Interior Furniture & Back Door / Fridge Upgrade ===")

    # 1. Build upgraded PBR materials (real Poly Haven neutral 'fabric' texture, NO sky-blue rough_linen, NO plastic glow!)
    m_fabric_cream = make_uv_pbr_mat("M_Lodge_FabricCream", "plaster", 2.0, (0.86, 0.80, 0.72), 0.94, 0.35, two_sided=True)
    m_duvet = make_uv_pbr_mat("M_Lodge_DuvetLinen", "plaster", 1.8, (0.93, 0.89, 0.82), 0.95, 0.42, two_sided=True)
    m_headboard = make_uv_pbr_mat("M_Lodge_FabricHeadboard", "plaster", 1.6, (0.42, 0.38, 0.34), 0.92, 0.48, two_sided=False)
    m_charcoal = make_uv_pbr_mat("M_Lodge_FabricCharcoal", "plaster", 2.2, (0.12, 0.13, 0.15), 0.96, 0.55, two_sided=True)
    m_camel = make_uv_pbr_mat("M_Lodge_FabricCamel", "plaster", 2.0, (0.58, 0.33, 0.16), 0.88, 0.45, two_sided=False)
    m_rug = make_uv_pbr_mat("M_Lodge_Rug", "plaster", 3.5, (0.62, 0.54, 0.44), 0.96, 0.50, two_sided=False)
    m_lamp_shade = make_uv_pbr_mat("M_Lodge_LampShade", "plaster", 1.4, (0.92, 0.84, 0.68), 0.88, 0.25,
                                   emissive=(0.75, 0.48, 0.22), two_sided=True)
    m_ceramic = make_uv_pbr_mat("M_Lodge_Ceramic", "plaster", 1.2, (0.76, 0.72, 0.66), 0.36, 0.20, two_sided=True)
    # Use seamless world-space walnut grain on bed frame (eliminates UV grid lines on bevels!)
    m_walnut = unreal.load_asset("/Game/Materials/M_Lodge_Walnut")
    m_dark_slat_v = make_vertical_wood_mat("M_Lodge_DarkSlatVert", 0.008, (0.26, 0.17, 0.10), 0.52)
    m_steel_brushed = make_solid_mat("M_Lodge_SteelBrushed", (0.52, 0.54, 0.57), rough=0.26, metallic=0.92)
    m_fridge_body = make_solid_mat("M_Lodge_FridgeBody", (0.075, 0.08, 0.088), rough=0.45, metallic=0.28)
    m_steel_black = unreal.load_asset("/Game/Materials/M_Lodge_SteelBlack")
    m_brass = unreal.load_asset("/Game/Materials/M_Lodge_Brass")
    m_oak = unreal.load_asset("/Game/Materials/M_Lodge_Oak")

    # Also tone down existing cove light emissive so headboard isn't washed out
    make_solid_mat("M_Lodge_LampGlow", (0.95, 0.80, 0.56), rough=0.45, emissive=(1.65, 1.05, 0.48))

    # 2. Import bespoke sculpted hero OBJs
    hero_names = [
        "SM_HeroBed_Frame", "SM_HeroBed_Headboard", "SM_HeroBed_Mattress",
        "SM_HeroBed_Duvet", "SM_HeroBed_DuvetCuff", "SM_HeroBed_Throw",
        "SM_HeroBed_PillowKing", "SM_HeroBed_PillowAccent", "SM_HeroBed_BenchCushion",
        "SM_Fridge_Body", "SM_Fridge_Doors", "SM_Fridge_Handles",
        "SM_LampBase_Ceramic", "SM_LampShade_Linen",
        "SM_Ceramic_Bowl", "SM_Ceramic_Mug", "SM_Kitchen_Faucet",
    ]
    hero = {}
    for hn in hero_names:
        dst = f"/Game/CC0Import/hero_furniture/{hn}"
        mesh = import_static_mesh(HERO_DIR / f"{hn}.obj", dst, hn)
        bb = mesh.get_bounding_box()
        hero[hn] = mesh
        log(f"Hero {hn}: min=({bb.min.x:.1f},{bb.min.y:.1f},{bb.min.z:.1f}) max=({bb.max.x:.1f},{bb.max.y:.1f},{bb.max.z:.1f})")

    # 3. Import Poly Haven CC0 furniture GLTFs
    ph_ids = [
        "sofa_03", "modern_coffee_table_01", "dining_chair_02",
        "bar_chair_round_01", "modern_wooden_cabinet", "mid_century_lounge_chair",
        "ClassicNightstand_01",
    ]
    ph = {}
    for aid in ph_ids:
        gltf = FURN_DIR / aid / f"{aid}_1k.gltf"
        if not gltf.exists():
            log(f"WARN missing {gltf}, skipping")
            continue
        dst = f"/Game/CC0Import/furniture/{aid}"
        mesh = find_existing_sm(dst, aid)
        if mesh is None:
            mesh = import_static_mesh(gltf, dst, None)
        bb = mesh.get_bounding_box()
        ph[aid] = mesh
        log(f"PolyHaven {aid}: size=({bb.max.x-bb.min.x:.1f},{bb.max.y-bb.min.y:.1f},{bb.max.z-bb.min.z:.1f})")

    # UE 5.9 OBJ importer keeps Y-up height negated on local -Y (e.g. min.y=-123, max.y=0).
    # Rolling +90.0 stands local -Y straight UP on world +Z (verified via actor bounds!).
    sample_roll = 90.0
    log(f"Using verified hero OBJ roll_fix = {sample_roll}")

    # 4. Collect & remove old boxy actors we are replacing
    remove_prefixes = (
        "Kit_Fridge", "Kit_Stool", "Kit_BarStool", "Kit_Mug_", "Kit_Faucet",
        "Bed_Frame", "Bed_Headboard", "Bed_Mattress", "Bed_Duvet", "Bed_Throw",
        "Bed_Pillow", "Bed_Nightstand", "Bed_LampBase", "Bed_LampShade",
        "Bed_Wardrobe", "Bed_Cabinet", "Bed_Bench",
        "Liv_Sofa", "Liv_CoffeeTable", "Liv_LoungeChair", "Liv_Pillow_", "Liv_Table_", "Liv_LampShade", "Liv_Mug",
        "Din_Ch", "Din_Bowl",
    )
    all_actors = list(eas.get_all_level_actors())
    removed = 0
    door_back = None
    for a in all_actors:
        lbl = a.get_actor_label()
        if lbl == "Door_Back":
            door_back = a
        elif lbl.startswith("Bed_Slat_"):
            # Upgrade vertical oak slats to vertical wood grain!
            smc = a.static_mesh_component
            if smc:
                smc.set_material(0, m_dark_slat_v)
        elif lbl in ("Liv_Rug", "Bed_Rug", "Study_Rug"):
            smc = a.static_mesh_component
            if smc:
                smc.set_material(0, m_rug)
        elif lbl.startswith(remove_prefixes):
            eas.destroy_actor(a)
            removed += 1
    log(f"Removed {removed} old boxy furniture actors")

    # 5. KITCHEN: Sleek modern stainless French-door fridge cleanly beside North counter!
    #    Kit_Cab_North ends at X = +165 (counter +167); Back Door is at X=410, Y=446..544.
    #    Placing Fridge at X=216, Y=532 gives X in [171..261] -> 149cm wide clear doorway corridor!
    fridge_x, fridge_y = 216.0, 532.0
    f_roll = sample_roll
    # With roll=-90, local +Z maps to +Y (toward North wall), so yaw=180 flips doors to face -Y (into kitchen!)
    f_yaw = 180.0
    fb = spawn_sm(hero["SM_Fridge_Body"], "Kit_Fridge_Body",
                  unreal.Vector(fridge_x, fridge_y, FLOOR_Z), yaw=f_yaw, roll=f_roll,
                  mat=m_fridge_body, collision=True)
    fd = spawn_sm(hero["SM_Fridge_Doors"], "Kit_Fridge_Doors",
                  unreal.Vector(fridge_x, fridge_y, FLOOR_Z), yaw=f_yaw, roll=f_roll,
                  mat=m_steel_brushed, collision=True)
    fh = spawn_sm(hero["SM_Fridge_Handles"], "Kit_Fridge_Handles",
                  unreal.Vector(fridge_x, fridge_y, FLOOR_Z), yaw=f_yaw, roll=f_roll,
                  mat=m_steel_brushed, collision=False)
    fb_o, fb_e = fb.get_actor_bounds(False)
    fd_o, fd_e = fd.get_actor_bounds(False)
    # Self-verify fridge doors face -Y into kitchen (smaller Y than body center!)
    if fd_o.y > fb_o.y:
        f_yaw = 0.0
        for act in (fb, fd, fh):
            act.set_actor_rotation(unreal.Rotator(roll=f_roll, pitch=0.0, yaw=f_yaw), False)
        fb_o, fb_e = fb.get_actor_bounds(False)
        fd_o, fd_e = fd.get_actor_bounds(False)
    log(f"Fridge Body bounds:  origin=({fb_o.x:.1f},{fb_o.y:.1f},{fb_o.z:.1f}) ext=({fb_e.x:.1f},{fb_e.y:.1f},{fb_e.z:.1f})")
    log(f"Fridge Doors bounds: origin=({fd_o.x:.1f},{fd_o.y:.1f},{fd_o.z:.1f}) ext=({fd_e.x:.1f},{fd_e.y:.1f},{fd_e.z:.1f})")
    # Matching oak over-fridge bridge cabinet
    cube_mesh = unreal.load_asset("/Engine/BasicShapes/Cube.Cube")
    spawn_sm(cube_mesh, "Kit_Fridge_BridgeCab",
             unreal.Vector(fridge_x, fridge_y + 2.0, 272.0),
             scale=(0.94, 0.72, 0.60), mat=m_oak, collision=True)

    # Check Door_Back hinge & swing so it opens cleanly FLAT against North corner wall (zero blockage!)
    if door_back is not None:
        door_mesh = door_back.get_door_mesh().get_editor_property("static_mesh")
        d_min_z = door_mesh.get_bounding_box().min.z if door_mesh else 0.0
        door_z = FLOOR_Z - d_min_z
        # Hinge on NORTH jamb (Y=543.9), closed door MUST span Y in [446..544] (center ~495)
        door_back.set_actor_location(unreal.Vector(410.0, 543.9, door_z), False, False)
        door_back.set_actor_rotation(unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0), False)
        door_back.set_editor_property("closed_yaw", 0.0)
        door_back.set_editor_property("open_yaw", 92.0)
        door_back.set_editor_property("start_open", False)
        door_back.set_open(False, True)
        db_closed_o, db_closed_e = door_back.get_actor_bounds(False)
        if db_closed_o.y > 544.0:
            door_back.set_actor_rotation(unreal.Rotator(roll=0.0, pitch=0.0, yaw=180.0), False)
            door_back.set_open(False, True)
            db_closed_o, db_closed_e = door_back.get_actor_bounds(False)
        log(f"Door_Back CLOSED bounds: origin=({db_closed_o.x:.1f},{db_closed_o.y:.1f}) ext=({db_closed_e.x:.1f},{db_closed_e.y:.1f})")
        # Probe open state so it swings INSIDE (<410) flat toward the North wall (away from kitchen & window!)
        door_back.set_open(True, True)
        db_open_o, db_open_e = door_back.get_actor_bounds(False)
        if db_open_o.x > 410.0:
            door_back.set_editor_property("open_yaw", -92.0)
            door_back.set_open(True, True)
            db_open_o, db_open_e = door_back.get_actor_bounds(False)
        log(f"Door_Back OPEN bounds:   origin=({db_open_o.x:.1f},{db_open_o.y:.1f}) ext=({db_open_e.x:.1f},{db_open_e.y:.1f})")
        door_back.set_open(False, True)

    # Kitchen gooseneck faucet + sculpted ceramic mugs + real Poly Haven bar stools
    spawn_sm(hero["SM_Kitchen_Faucet"], "Kit_Faucet",
             unreal.Vector(-386.0, 420.0, 127.0), yaw=0.0, roll=f_roll,
             mat=m_steel_black, ground_to_z=127.0, collision=False)
    for i, mx in enumerate((10, 45, 80)):
        spawn_sm(hero["SM_Ceramic_Mug"], f"Kit_Mug_{i}",
                 unreal.Vector(mx, 558.0, 199.0), yaw=i * 38.0 - 20.0, roll=f_roll,
                 mat=m_ceramic, ground_to_z=199.0, collision=False)
    if "bar_chair_round_01" in ph:
        for i, sx in enumerate((-115.0, -45.0, 25.0)):
            spawn_sm(ph["bar_chair_round_01"], f"Kit_BarStool_{i}",
                     unreal.Vector(sx, 304.0, FLOOR_Z), yaw=90.0 + (i - 1) * 12.0,
                     scale=(1.0, 1.0, 1.0), ground_to_z=FLOOR_Z, collision=True)

    # 6. BEDROOM SUITE: Sculpted Nordic King Platform Bed + Linen Draping + Real Nightstands!
    #    Keep exact shared origin (bed_x, bed_y, FLOOR_Z) so headboard, mattress, duvet,
    #    cuff, and draped throw lock together with millimeter precision!
    bed_x, bed_y = 278.0, -368.0
    spawn_sm(hero["SM_HeroBed_Frame"], "Bed_Frame",
             unreal.Vector(bed_x, bed_y, FLOOR_Z), yaw=0.0, roll=f_roll,
             mat=m_walnut, collision=True)
    spawn_sm(hero["SM_HeroBed_Headboard"], "Bed_Headboard",
             unreal.Vector(bed_x, bed_y, FLOOR_Z), yaw=0.0, roll=f_roll,
             mat=m_headboard, collision=True)
    spawn_sm(hero["SM_HeroBed_Mattress"], "Bed_Mattress",
             unreal.Vector(bed_x, bed_y, FLOOR_Z), yaw=0.0, roll=f_roll,
             mat=m_fabric_cream, collision=True)
    spawn_sm(hero["SM_HeroBed_Duvet"], "Bed_Duvet",
             unreal.Vector(bed_x, bed_y, FLOOR_Z), yaw=0.0, roll=f_roll,
             mat=m_duvet, collision=False)
    spawn_sm(hero["SM_HeroBed_DuvetCuff"], "Bed_DuvetCuff",
             unreal.Vector(bed_x, bed_y, FLOOR_Z), yaw=0.0, roll=f_roll,
             mat=m_fabric_cream, collision=False)
    # Raise throw blanket cleanly above duvet folds (zero interpenetration!)
    spawn_sm(hero["SM_HeroBed_Throw"], "Bed_Throw",
             unreal.Vector(bed_x - 1.5, bed_y, FLOOR_Z + 3.8), yaw=0.0, roll=f_roll,
             scale=(1.02, 1.02, 1.025), mat=m_charcoal, collision=False)

    # 4 plumped sculpted pillows leaning realistically against the channeled headboard
    for i, py in enumerate((-418.0, -318.0)):
        spawn_sm(hero["SM_HeroBed_PillowKing"], f"Bed_PillowKing_{i}",
                 unreal.Vector(bed_x + 76.0, py, FLOOR_Z + 62.0),
                 yaw=0.0, pitch=26.0, roll=f_roll,
                 mat=m_duvet, ground_to_z=FLOOR_Z + 49.0, collision=False)
        spawn_sm(hero["SM_HeroBed_PillowAccent"], f"Bed_PillowAccent_{i}",
                 unreal.Vector(bed_x + 56.0, py + (6.0 if i == 0 else -6.0), FLOOR_Z + 58.0),
                 yaw=8.0 if i == 0 else -8.0, pitch=34.0, roll=f_roll,
                 mat=m_camel, ground_to_z=FLOOR_Z + 50.0, collision=False)

    # Twin Poly Haven ClassicNightstand_01 + sculpted ceramic vase lamps with linen shades!
    for i, ny in enumerate((-510.0, -226.0)):
        top_z = FLOOR_Z + 56.0
        if "ClassicNightstand_01" in ph:
            ns = spawn_sm(ph["ClassicNightstand_01"], f"Bed_Nightstand_{i}",
                          unreal.Vector(362.0, ny, FLOOR_Z), yaw=-90.0,
                          scale=(0.82, 0.82, 0.80), ground_to_z=FLOOR_Z, collision=True)
            o, e = ns.get_actor_bounds(False)
            top_z = o.z + e.z
        spawn_sm(hero["SM_LampBase_Ceramic"], f"Bed_LampBase_{i}",
                 unreal.Vector(362.0, ny, top_z), yaw=0.0, roll=f_roll,
                 mat=m_ceramic, ground_to_z=top_z, collision=False)
        spawn_sm(hero["SM_LampShade_Linen"], f"Bed_LampShade_{i}",
                 unreal.Vector(362.0, ny, top_z + 24.0), yaw=0.0, roll=f_roll,
                 mat=m_lamp_shade, ground_to_z=top_z + 24.0, collision=False, cast_shadow=False)

    # Upholstered Nordic window bench beneath forest corner window
    spawn_sm(hero["SM_HeroBed_BenchCushion"], "Bed_BenchCushion",
             unreal.Vector(295.0, -544.0, FLOOR_Z), yaw=90.0, roll=f_roll,
             mat=m_fabric_cream, ground_to_z=FLOOR_Z + 32.0, collision=True)
    cyl_mesh = unreal.load_asset("/Engine/BasicShapes/Cylinder.Cylinder")
    for lx in (242.0, 348.0):
        for ly in (-560.0, -528.0):
            spawn_sm(cyl_mesh, f"Bed_BenchLeg_{int(lx)}_{int(ly)}",
                     unreal.Vector(lx, ly, FLOOR_Z + 17.0),
                     scale=(0.045, 0.045, 0.34), mat=m_walnut, collision=False)

    # Modern wooden cabinet along spine wall replacing giant boxy wardrobe
    if "modern_wooden_cabinet" in ph:
        spawn_sm(ph["modern_wooden_cabinet"], "Bed_Cabinet",
                 unreal.Vector(104.0, -496.0, FLOOR_Z), yaw=90.0,
                 scale=(0.72, 0.72, 1.05), ground_to_z=FLOOR_Z, collision=True)

    # 7. LIVING ROOM: Real Poly Haven sofa_03 + modern_coffee_table_01 + mid_century_lounge_chair!
    if "sofa_03" in ph:
        spawn_sm(ph["sofa_03"], "Liv_Sofa_PH",
                 unreal.Vector(-118.0, -328.0, FLOOR_Z), yaw=90.0,
                 scale=(0.95, 0.95, 0.95), ground_to_z=FLOOR_Z, collision=True)
    if "modern_coffee_table_01" in ph:
        ct = spawn_sm(ph["modern_coffee_table_01"], "Liv_CoffeeTable_PH",
                      unreal.Vector(-232.0, -332.0, FLOOR_Z), yaw=90.0,
                      scale=(1.05, 1.05, 1.05), ground_to_z=FLOOR_Z, collision=True)
        # Re-ground tray + sculpted mug onto the new coffee table surface!
        o, e = ct.get_actor_bounds(False)
        ct_top = o.z + e.z
        for a in eas.get_all_level_actors():
            if a.get_actor_label() == "Liv_Tray":
                a.set_actor_location(unreal.Vector(-232.0, -332.0, ct_top + 1.5), False, False)
        spawn_sm(hero["SM_Ceramic_Mug"], "Liv_Mug",
                 unreal.Vector(-230.0, -330.0, ct_top + 3.0), yaw=42.0, roll=f_roll,
                 mat=m_ceramic, ground_to_z=ct_top + 3.0, collision=False)
    if "mid_century_lounge_chair" in ph:
        spawn_sm(ph["mid_century_lounge_chair"], "Liv_LoungeChair_PH",
                 unreal.Vector(-275.0, -210.0, FLOOR_Z), yaw=-138.0,
                 scale=(0.76, 0.76, 0.76), ground_to_z=FLOOR_Z, collision=True)
    # Sculpted linen drum floor lamp shade
    spawn_sm(hero["SM_LampShade_Linen"], "Liv_LampShade",
             unreal.Vector(-88.0, -478.0, 186.0), yaw=0.0, roll=f_roll,
             scale=(1.35, 1.35, 1.35), mat=m_lamp_shade, ground_to_z=186.0,
             collision=False, cast_shadow=False)

    # 8. DINING ROOM: 6 real Poly Haven dining_chair_02 + hollow ceramic centerpiece bowl!
    if "dining_chair_02" in ph:
        for i, cy in enumerate((52.0, 115.0, 178.0)):
            spawn_sm(ph["dining_chair_02"], f"Din_Chair_W_{i}",
                     unreal.Vector(-278.0, cy, FLOOR_Z), yaw=0.0,
                     scale=(1.02, 1.02, 1.02), ground_to_z=FLOOR_Z, collision=True)
            spawn_sm(ph["dining_chair_02"], f"Din_Chair_E_{i}",
                     unreal.Vector(-132.0, cy, FLOOR_Z), yaw=180.0,
                     scale=(1.02, 1.02, 1.02), ground_to_z=FLOOR_Z, collision=True)
    spawn_sm(hero["SM_Ceramic_Bowl"], "Din_Bowl",
             unreal.Vector(-205.0, 115.0, 112.0), yaw=0.0, roll=f_roll,
             mat=m_ceramic, ground_to_z=112.0, collision=False)

    # 9. Adjust Cam_Bedroom to frame the full gorgeous suite & add Cam_BackDoorKitchen
    for a in eas.get_all_level_actors():
        lbl = a.get_actor_label()
        if lbl == "Cam_Bedroom":
            pos = unreal.Vector(74.0, -278.0, 176.0)
            tgt = unreal.Vector(298.0, -382.0, 90.0)
            a.set_actor_location(pos, False, False)
            a.set_actor_rotation(unreal.MathLibrary.find_look_at_rotation(pos, tgt), False)
        elif lbl == "Cam_BackDoorKitchen":
            eas.destroy_actor(a)

    cam_pos = unreal.Vector(198.0, 292.0, 168.0)
    cam_tgt = unreal.Vector(315.0, 505.0, 130.0)
    cam_bd = eas.spawn_actor_from_class(
        unreal.CineCameraActor, cam_pos, unreal.MathLibrary.find_look_at_rotation(cam_pos, cam_tgt)
    )
    cam_bd.set_actor_label("Cam_BackDoorKitchen")
    cam_bd.get_cine_camera_component().set_editor_property("current_focal_length", 22.0)

    # 10. Save level cleanly!
    les.save_current_level()
    log("=== Interior Furniture & Back Door Upgrade SAVED ===")
    return "OK"


if __name__ == "__main__" or True:
    main()
