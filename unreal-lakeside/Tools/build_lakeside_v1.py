#!/usr/bin/env python3
"""Lakeside_Main v1 builder (UE Editor Python, run via MCP execute_python).

    exec(open(r"D:/Lakeside-Cottage/unreal-lakeside/Tools/build_lakeside_v1.py", encoding="utf-8").read())

House = Fab Modular Rural Cabins modules assembled in code (entered cabin,
porch to the lake); primitive meshes only for terrace/ground/lake surfaces.
Primitive meshes are used ONLY for terrace/steps/ground/lake planes (set
dressing surfaces with CC0 PBR materials), never as the house itself.
Prereq: Tools/import_cc0.py has run. Sets `result` with counts + camera data.
Day state is saved; dusk tweaks happen transiently at capture time.
"""

import math
import random

import unreal

MAP_PATH = "/Game/Maps/Lakeside_Main"
# (Mint hero retired 2026-12-21; the Fab cabin assembled below replaces it.)
TERRACE_TOP = 30.0

eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)


def log(msg):
    unreal.log(f"[LakesideV1] {msg}")


def set_prop(obj, names, value):
    for n in names:
        try:
            obj.set_editor_property(n, value)
            return True
        except Exception:
            continue
    unreal.log_warning(
        f"[LakesideV1] set_prop failed for {names} on {obj} (kept default)"
    )
    return False


def spawn(cls_name, label, loc=None, rot=None):
    cls = getattr(unreal, cls_name, None)
    if cls is None:
        raise RuntimeError(f"unreal.{cls_name} unavailable")
    actor = eas.spawn_actor_from_class(
        cls, loc or unreal.Vector(0, 0, 0), rot or unreal.Rotator(0, 0, 0)
    )
    if actor:
        try:
            actor.set_actor_label(label)
        except Exception:
            pass
    return actor


def look_at(frm, to):
    return unreal.MathLibrary.find_look_at_rotation(frm, to)


def mesh_actor(mesh_path, label, loc, rot=None, scale=None, material=None):
    mesh = unreal.load_asset(mesh_path)
    if not mesh:
        raise RuntimeError(f"mesh not found: {mesh_path}")
    actor = spawn("StaticMeshActor", label, loc, rot)
    actor.static_mesh_component.set_static_mesh(mesh)
    if scale:
        actor.set_actor_scale3d(scale)
    if material:
        actor.static_mesh_component.set_material(0, material)
    return actor


def tex_obj(set_name, stem):
    return unreal.load_asset(f"/Game/CC0Import/tex_{set_name}/{stem}.{stem}")


def make_pbr(name, set_name, uv_scale, tint=None):
    path = f"/Game/Materials/{name}"
    if unreal.EditorAssetLibrary.does_asset_exist(path):
        unreal.EditorAssetLibrary.delete_asset(path)
    tools = unreal.AssetToolsHelpers.get_asset_tools()
    mat = tools.create_asset(
        name, "/Game/Materials", unreal.Material, unreal.MaterialFactoryNew()
    )
    if mat is None:
        raise RuntimeError(f"failed to create material {name} in /Game/Materials")
    mel = unreal.MaterialEditingLibrary
    mel.delete_all_material_expressions(mat)
    tc = mel.create_material_expression(
        mat, unreal.MaterialExpressionTextureCoordinate, -800, -200
    )
    if isinstance(uv_scale, tuple):
        # per-axis UV scale for wide planes: Append(R*sx, G*sy) avoids streaks
        mx = mel.create_material_expression(
            mat, unreal.MaterialExpressionComponentMask, -700, -260
        )
        mx.set_editor_property("r", True)
        mx.set_editor_property("g", False)
        mel.connect_material_expressions(tc, "", mx, "")
        my = mel.create_material_expression(
            mat, unreal.MaterialExpressionComponentMask, -700, -140
        )
        my.set_editor_property("r", False)
        my.set_editor_property("g", True)
        mel.connect_material_expressions(tc, "", my, "")
        cx = mel.create_material_expression(
            mat, unreal.MaterialExpressionConstant, -700, -60
        )
        cx.set_editor_property("r", float(uv_scale[0]))
        mulx = mel.create_material_expression(
            mat, unreal.MaterialExpressionMultiply, -560, -220
        )
        mel.connect_material_expressions(mx, "", mulx, "A")
        mel.connect_material_expressions(cx, "", mulx, "B")
        cy = mel.create_material_expression(
            mat, unreal.MaterialExpressionConstant, -700, 20
        )
        cy.set_editor_property("r", float(uv_scale[1]))
        muly = mel.create_material_expression(
            mat, unreal.MaterialExpressionMultiply, -560, -100
        )
        mel.connect_material_expressions(my, "", muly, "A")
        mel.connect_material_expressions(cy, "", muly, "B")
        mul = mel.create_material_expression(
            mat, unreal.MaterialExpressionAppendVector, -440, -160
        )
        mel.connect_material_expressions(mulx, "", mul, "A")
        mel.connect_material_expressions(muly, "", mul, "B")
    else:
        con = mel.create_material_expression(
            mat, unreal.MaterialExpressionConstant, -800, -60
        )
        con.set_editor_property("r", float(uv_scale))
        mul = mel.create_material_expression(
            mat, unreal.MaterialExpressionMultiply, -620, -160
        )
        mel.connect_material_expressions(tc, "", mul, "A")
        mel.connect_material_expressions(con, "", mul, "B")

    def sample(stem, y, normal=False):
        e = mel.create_material_expression(
            mat, unreal.MaterialExpressionTextureSample, -420, y
        )
        tex = tex_obj(set_name, stem)
        if tex:
            e.set_editor_property("texture", tex)
        if normal:
            try:
                e.set_editor_property(
                    "sampler_type", unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL
                )
            except Exception:
                pass
        mel.connect_material_expressions(mul, "", e, "UVs")
        return e

    base = sample("albedo", -160)
    if tint:
        tv = mel.create_material_expression(
            mat, unreal.MaterialExpressionConstant3Vector, -620, 40
        )
        tv.set_editor_property(
            "constant", unreal.LinearColor(tint[0], tint[1], tint[2], 1.0)
        )
        bm = mel.create_material_expression(
            mat, unreal.MaterialExpressionMultiply, -420, 40
        )
        mel.connect_material_expressions(base, "RGB", bm, "A")
        mel.connect_material_expressions(tv, "", bm, "B")
        mel.connect_material_property(bm, "", unreal.MaterialProperty.MP_BASE_COLOR)
    else:
        mel.connect_material_property(
            base, "RGB", unreal.MaterialProperty.MP_BASE_COLOR
        )
    nor = sample("nor_gl", 60, normal=True)
    mel.connect_material_property(nor, "", unreal.MaterialProperty.MP_NORMAL)
    rgh = sample("rough", 260)
    mel.connect_material_property(rgh, "R", unreal.MaterialProperty.MP_ROUGHNESS)
    mel.recompile_material(mat)
    unreal.EditorAssetLibrary.save_asset(path)
    return mat


def make_water():
    name = "M_LakeWater"
    path = f"/Game/Materials/{name}"
    if unreal.EditorAssetLibrary.does_asset_exist(path):
        unreal.EditorAssetLibrary.delete_asset(path)
    tools = unreal.AssetToolsHelpers.get_asset_tools()
    mat = tools.create_asset(
        name, "/Game/Materials", unreal.Material, unreal.MaterialFactoryNew()
    )
    if mat is None:
        raise RuntimeError(f"failed to create material {name} in /Game/Materials")
    mel = unreal.MaterialEditingLibrary
    mel.delete_all_material_expressions(mat)
    col = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant3Vector, -500, -100
    )
    col.set_editor_property("constant", unreal.LinearColor(0.012, 0.045, 0.05, 1.0))
    mel.connect_material_property(col, "", unreal.MaterialProperty.MP_BASE_COLOR)
    rgh = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, -500, 60
    )
    rgh.set_editor_property("r", 0.07)
    mel.connect_material_property(rgh, "", unreal.MaterialProperty.MP_ROUGHNESS)
    # gentle large-scale ripple normals from CC0 grass normal, tiled + softened
    tc = mel.create_material_expression(
        mat, unreal.MaterialExpressionTextureCoordinate, -800, 200
    )
    con = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, -800, 320
    )
    con.set_editor_property("r", 26.0)
    mul = mel.create_material_expression(
        mat, unreal.MaterialExpressionMultiply, -620, 240
    )
    mel.connect_material_expressions(tc, "", mul, "A")
    mel.connect_material_expressions(con, "", mul, "B")
    ns = mel.create_material_expression(
        mat, unreal.MaterialExpressionTextureSample, -420, 220
    )
    ntex = tex_obj("terrain_grass", "nor_gl")
    if ntex:
        ns.set_editor_property("texture", ntex)
    try:
        ns.set_editor_property(
            "sampler_type", unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL
        )
    except Exception:
        pass
    mel.connect_material_expressions(mul, "", ns, "UVs")
    soft = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, -620, 380
    )
    soft.set_editor_property("r", 0.45)
    nmul = mel.create_material_expression(
        mat, unreal.MaterialExpressionMultiply, -300, 260
    )
    mel.connect_material_expressions(ns, "", nmul, "A")
    mel.connect_material_expressions(soft, "", nmul, "B")
    mel.connect_material_property(nmul, "", unreal.MaterialProperty.MP_NORMAL)
    mel.recompile_material(mat)
    unreal.EditorAssetLibrary.save_asset(path)
    return mat


def make_glow(name, color, intensity):
    path = f"/Game/Materials/{name}"
    if unreal.EditorAssetLibrary.does_asset_exist(path):
        unreal.EditorAssetLibrary.delete_asset(path)
    tools = unreal.AssetToolsHelpers.get_asset_tools()
    mat = tools.create_asset(
        name, "/Game/Materials", unreal.Material, unreal.MaterialFactoryNew()
    )
    if mat is None:
        raise RuntimeError(f"failed to create material {name} in /Game/Materials")
    mel = unreal.MaterialEditingLibrary
    mel.delete_all_material_expressions(mat)
    col = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant3Vector, -500, 0
    )
    col.set_editor_property(
        "constant", unreal.LinearColor(color[0], color[1], color[2], 1.0)
    )
    con = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, -500, 120
    )
    con.set_editor_property("r", float(intensity))
    mul = mel.create_material_expression(
        mat, unreal.MaterialExpressionMultiply, -300, 40
    )
    mel.connect_material_expressions(col, "", mul, "A")
    mel.connect_material_expressions(con, "", mul, "B")
    mel.connect_material_property(mul, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)
    mel.recompile_material(mat)
    unreal.EditorAssetLibrary.save_asset(path)
    return mat


def get_light_comp(actor):
    for cls_name in (
        "DirectionalLightComponent",
        "PointLightComponent",
        "SkyLightComponent",
    ):
        cls = getattr(unreal, cls_name, None)
        if cls:
            c = actor.get_component_by_class(cls)
            if c:
                return c
    try:
        return actor.light_component
    except Exception:
        return None


# ---------- preflight: verify every required asset BEFORE touching the level ----------
# Keep MODEL_MESH_EARLY in sync with MODEL_MESH defined near the terrace dressing.
MODEL_MESH_EARLY = {
    "bush_shrub": "fern_02_a",
    "moss_rocks": "rock_moss_set_01_rock01",
    "shrub_meadow": "shrub_03_a",
    "dry_branches": "dry_branches_medium_01_a",
}
FAB_PINES = [
    f"/Game/Modular_Rural_Cabin/Meshes/Foliage/SM_Pine_Tree_0{i}.SM_Pine_Tree_0{i}"
    for i in range(1, 6)
]


def _missing_assets():
    missing = []
    names = (
        "boulder_rock_1",
        "boulder_rock_2",
        "bush_shrub",
        "fallen_log",
        "moss_rocks",
        "tree_stump",
        "shrub_meadow",
        "dry_branches",
    )
    required = []
    for n in names:
        mesh = MODEL_MESH_EARLY.get(n, n)
        required.append(f"/Game/CC0Import/models/{n}/StaticMeshes/{mesh}.{mesh}")
    required += FAB_PINES
    for bp_name in (
        "Wall_Door_Windows_8m",
        "Wall_Window_4m",
        "Wall_Pillar",
        "Bottom_Extender_4m",
        "Roof_End_Left_4m",
        "Roof_End_Right_4m",
        "Porch_4x4m",
        "Porch_Roof_4x4m",
    ):
        p = f"/Game/Modular_Rural_Cabin/Meshes/Modular/Blueprints/{bp_name}.{bp_name}"
        if not unreal.load_asset(p):
            missing.append(p)
    for p in required:
        if not unreal.load_asset(p):
            missing.append(p)
    for s in ("terrain_grass", "wood_planks", "rock", "parquet"):
        for stem in ("albedo", "nor_gl", "rough"):
            if not tex_obj(s, stem):
                missing.append(f"/Game/CC0Import/tex_{s}/{stem}.{stem}")
    return missing


_missing = _missing_assets()
if _missing:
    raise RuntimeError(
        "preflight failed, missing assets (run Tools/import_cc0.py and install "
        "the free Fab pack Modular Rural Cabins first):\n" + "\n".join(_missing)
    )
log("preflight ok: all required meshes/textures present")

# ---------- level (guarded: never clear actors of a different map) ----------
try:
    les.new_level(MAP_PATH)
except Exception:
    unreal.EditorLevelLibrary.load_level(MAP_PATH)
_cur_world = unreal.EditorLevelLibrary.get_editor_world()
_cur_path = _cur_world.get_path_name() if _cur_world else ""
if not _cur_path.startswith(MAP_PATH):
    raise RuntimeError(
        f"refusing to clear wrong level: current path is {_cur_path!r}, "
        f"expected {MAP_PATH}"
    )
for a in list(eas.get_all_level_actors()):
    eas.destroy_actor(a)

# ---------- materials ----------
m_grass = make_pbr("M_Grass", "terrain_grass", (1010, 600), tint=(0.6, 0.9, 0.55))
m_grass_far = make_pbr("M_GrassFar", "terrain_grass", (128, 600), tint=(0.55, 0.8, 0.5))
m_ramp = make_pbr("M_RockRamp", "rock", (5, 650))
m_wood = make_pbr("M_WoodDeck", "wood_planks", 22)
m_rock = make_pbr("M_Rock", "rock", 16)
m_water = make_water()
m_glow = make_glow("M_LanternGlow", (1.0, 0.55, 0.18), 5.0)

PLANE = "/Engine/BasicShapes/Plane"
CUBE = "/Engine/BasicShapes/Cube"
CYL = "/Engine/BasicShapes/Cylinder"

# ---------- terrain / lake (lake toward -X, house faces -X) ----------
mesh_actor(
    PLANE,
    "Land_Main",
    unreal.Vector(98950, 0, 0),
    scale=unreal.Vector(2021, 1200, 1),
    material=m_grass,
)  # x -2100..200000, y +-60000 (far edge fully fogged)
mesh_actor(
    PLANE,
    "FarShoreLow",
    unreal.Vector(-27500, 0, -120),
    scale=unreal.Vector(255, 1200, 1),
    material=m_grass_far,
)  # x -40250..-14750 at lake level (flush shore, no step void)
mesh_actor(
    PLANE,
    "Lake_Main",
    unreal.Vector(-8250, 0, -120),
    scale=unreal.Vector(135, 1200, 1),
    material=m_water,
)  # x -15000..-1500
slope = math.degrees(math.atan2(120.0, 900.0))
mesh_actor(
    PLANE,
    "ShoreRamp",
    unreal.Vector(-2550, 0, -60),
    rot=unreal.Rotator(roll=0, pitch=-slope, yaw=0),
    scale=unreal.Vector(9.2, 1200, 1),
    material=m_ramp,
)

# ---------- terrace + steps (surfaces under the real house mesh) ----------
mesh_actor(
    CUBE,
    "Terrace_Deck",
    unreal.Vector(0, 0, TERRACE_TOP / 2),
    scale=unreal.Vector(18, 20, TERRACE_TOP / 100),
    material=m_wood,
)
mesh_actor(
    CUBE,
    "Terrace_Step1",
    unreal.Vector(-975, 0, 10),
    scale=unreal.Vector(1.5, 8, 0.2),
    material=m_rock,
)
mesh_actor(
    CUBE,
    "Terrace_Skirt",
    unreal.Vector(0, 0, -25),
    scale=unreal.Vector(18.5, 20.5, 0.8),
    material=m_rock,
)

# ---------- house: Fab modular cabin assembled in code (enterable) ----------
# Grid measured 2026-12-21 (bounds + probe captures; see
# Tools/assemble_cabin_test.py iteration history): 4m deep (X) x 8m long (Y),
# ridge along Y, porch to the lake (-X), doors opened for walk-in playtest.
F = 158.0
# Lowered 110 vs bounds-centre math: rendered wall bottoms sat above the
# slab in v12 captures (bounds min comes from trim components). Wall mesh
# bottoms now embed into the foundation skirt zone; eave follows walls.
WALL_Z = F + 17.0
EAVE_Z = F + 316.0
house_z = F
BP = "/Game/Modular_Rural_Cabin/Meshes/Modular/Blueprints/"


def bp_class(name):
    bp = unreal.load_asset(BP + name + "." + name)
    if not bp:
        raise RuntimeError(f"BP not found: {name}")
    gen = None
    try:
        gen = bp.generated_class()
    except Exception:
        pass
    if gen is None:
        try:
            gen = bp.get_editor_property("generated_class")
        except Exception:
            gen = None
    if gen is None:
        raise RuntimeError(f"BP has no generated class: {name}")
    return gen


def spawn_bp(name, label, loc, yaw=0.0):
    a = eas.spawn_actor_from_class(
        bp_class(name), loc, unreal.Rotator(roll=0, pitch=0, yaw=yaw)
    )
    a.set_actor_label(label)
    return a


def hide_door_leaf(actor):
    # Probed inventory: the leaf is exactly "Door_01"; the main wall
    # component ("Wall_Door_Windows_8m") must stay visible. Hide BOTH
    # rendering and collision (SetVisibility alone leaves an invisible
    # blocker in PIE). Returns True if the leaf was found and disabled.
    found = False
    for comp in actor.get_components_by_class(unreal.StaticMeshComponent):
        if comp.get_name() == "Door_01":
            found = True
            try:
                comp.set_visibility(False)
            except Exception:
                pass
            try:
                comp.set_collision_enabled(unreal.CollisionEnabled.NO_COLLISION)
            except Exception as e:
                unreal.log_warning(f"[LakesideV1] door collision off failed: {e}")
    return found


front = spawn_bp(
    "Wall_Door_Windows_8m", "CABIN_FrontWall", unreal.Vector(-200, 0, WALL_Z), 0
)
back = spawn_bp(
    "Wall_Door_Windows_8m", "CABIN_BackWall", unreal.Vector(200, 0, WALL_Z), 180
)
if not hide_door_leaf(front):
    unreal.log_warning(
        "[LakesideV1] front Door_01 leaf not found; doorway may stay closed"
    )
if not hide_door_leaf(back):
    unreal.log_warning(
        "[LakesideV1] back Door_01 leaf not found; doorway may stay closed"
    )
spawn_bp("Wall_Window_4m", "CABIN_EndS", unreal.Vector(0, -400, WALL_Z), 90)
spawn_bp("Wall_Window_4m", "CABIN_EndN", unreal.Vector(0, 400, WALL_Z), -90)
for i, (px, py) in enumerate(((-200, -400), (-200, 400), (200, -400), (200, 400))):
    spawn_bp("Wall_Pillar", f"CABIN_Pillar_{i}", unreal.Vector(px, py, WALL_Z), 0)
for i, py in enumerate((-200, 200)):
    spawn_bp("Bottom_Extender_4m", f"CABIN_BaseF_{i}", unreal.Vector(-200, py, 30), 0)
    spawn_bp("Bottom_Extender_4m", f"CABIN_BaseB_{i}", unreal.Vector(200, py, 30), 180)
spawn_bp("Bottom_Extender_4m", "CABIN_BaseS", unreal.Vector(0, -400, 30), 90)
spawn_bp("Bottom_Extender_4m", "CABIN_BaseN", unreal.Vector(0, 400, 30), 90)
mesh_actor(
    CUBE,
    "CABIN_Floor",
    unreal.Vector(0, 0, 94),
    scale=unreal.Vector(6.6, 10.6, 1.28),
    material=m_wood,
)  # thick slab 30..158: solid foundation block, no floating rim
# -90 seats eave tips into the wall top (measured hover gap in v12 capture).
roof_z = EAVE_Z + 128.0 - 90.0
spawn_bp("Roof_End_Left_4m", "CABIN_RoofS", unreal.Vector(0, -202, roof_z), 90)
spawn_bp("Roof_End_Right_4m", "CABIN_RoofN", unreal.Vector(0, 202, roof_z), 90)
spawn_bp("Porch_4x4m", "CABIN_Porch", unreal.Vector(-528, 0, 0), 0)
spawn_bp("Porch_Roof_4x4m", "CABIN_PorchRoof", unreal.Vector(-560, 0, 300), 0)
for i, (lx, ly, inten) in enumerate(((0, -250, 50), (0, 250, 50), (0, 0, 35))):
    la = eas.spawn_actor_from_class(
        unreal.PointLight, unreal.Vector(lx, ly, F + 250), unreal.Rotator(0, 0, 0)
    )
    la.set_actor_label(f"CABIN_Light_{i}")
    lcomp = la.get_component_by_class(unreal.PointLightComponent)
    lcomp.set_editor_property("intensity", float(inten))
    lcomp.set_editor_property("attenuation_radius", 1000.0)
    lcomp.set_editor_property("light_color", unreal.Color(255, 190, 120, 255))
    try:
        lcomp.set_editor_property("cast_shadows", False)
    except Exception:
        pass
_ar = unreal.AssetRegistryHelpers.get_asset_registry()
_prop_wanted = {
    "table": (0, -260),
    "chair": (-140, -120),
    "sofa": (120, 180),
    "bed": (0, 260),
}
for _asset in _ar.get_assets_by_path("/Game/Modular_Rural_Cabin/Meshes/Props", True):
    if str(_asset.asset_class_path.asset_name) != "StaticMesh":
        continue
    _an = str(_asset.asset_name).lower()
    for _key, (_px, _py) in list(_prop_wanted.items()):
        if _key in _an:
            _p = str(_asset.package_name) + "." + str(_asset.asset_name)
            _m = unreal.load_asset(_p)
            if _m:
                _bb = _m.get_bounding_box()
                _a = eas.spawn_actor_from_class(
                    unreal.StaticMeshActor,
                    unreal.Vector(_px, _py, F - _bb.min.z),
                    unreal.Rotator(roll=0, pitch=0, yaw=0),
                )
                _a.set_actor_label(f"CABIN_Prop_{_key}")
                _a.static_mesh_component.set_static_mesh(_m)
                del _prop_wanted[_key]
            break


if _prop_wanted:
    unreal.log_warning(
        f"[LakesideV1] interior props not found (skipped): {sorted(_prop_wanted)}"
    )

# ---------- terrace dressing: real CC0 meshes only ----------
MODEL_MESH = {
    "bush_shrub": "fern_02_a",
    "moss_rocks": "rock_moss_set_01_rock01",
    "shrub_meadow": "shrub_03_a",
    "dry_branches": "dry_branches_medium_01_a",
}


def model_path(name):
    mesh = MODEL_MESH.get(name, name)
    return f"/Game/CC0Import/models/{name}/StaticMeshes/{mesh}.{mesh}"


mesh_actor(
    model_path("fallen_log"),
    "Terrace_LogBench",
    unreal.Vector(-820, -260, TERRACE_TOP),
    rot=unreal.Rotator(roll=0, pitch=0, yaw=88),
    scale=unreal.Vector(1.4, 1.4, 1.4),
)
mesh_actor(
    model_path("tree_stump"),
    "Terrace_StumpTable",
    unreal.Vector(-800, 340, TERRACE_TOP),
    scale=unreal.Vector(0.8, 0.8, 0.8),
)
for i, (lx, ly) in enumerate(((-880, -620), (-880, 620))):
    mesh_actor(
        CYL,
        f"LanternStand_{i}",
        unreal.Vector(lx, ly, TERRACE_TOP + 55),
        scale=unreal.Vector(0.06, 0.06, 1.1),
        material=m_wood,
    )
    mesh_actor(
        CUBE,
        f"Lantern_{i}",
        unreal.Vector(lx, ly, TERRACE_TOP + 122),
        scale=unreal.Vector(0.22, 0.22, 0.3),
        material=m_glow,
    )

# ---------- deterministic scatter (snap to land plane z=0 / shore) ----------
# Assumption (verified at import): CC0 model origins sit at the mesh base
# (bounds min.z ~ 0..-20cm), so placing at ground z needs no per-model offset.
# Re-check bounds after any re-import with different origin conventions.
rng = random.Random(42)
scatter = [
    ("bush_shrub", 40, 2.2, 4.2),
    ("boulder_rock_1", 10, 0.9, 2.0),
    ("boulder_rock_2", 8, 5.0, 11.0),
    ("moss_rocks", 10, 1.0, 2.2),
    ("shrub_meadow", 20, 2.5, 5.0),
    ("tree_stump", 5, 0.9, 1.4),
    ("dry_branches", 6, 1.0, 1.8),
]
count = 0
for name, n, smin, smax in scatter:
    for k in range(n):
        x = rng.uniform(-2050, 5200)
        y = rng.uniform(-9500, 9500)
        if -1050 < x < 1050 and -1150 < y < 1150:
            continue  # plinth zone
        s = rng.uniform(smin, smax)
        mesh_actor(
            model_path(name),
            f"Scatter_{name}_{k}",
            unreal.Vector(x, y, 0),
            rot=unreal.Rotator(roll=0, pitch=0, yaw=rng.uniform(0, 360)),
            scale=unreal.Vector(s, s, s),
        )
        count += 1
# shoreline logs + rocks along the water edge
for k in range(7):
    mesh_actor(
        model_path("fallen_log"),
        f"ShoreLog_{k}",
        unreal.Vector(rng.uniform(-2500, -2150), rng.uniform(-5200, 5200), -30),
        rot=unreal.Rotator(roll=0, pitch=0, yaw=rng.uniform(0, 360)),
        scale=unreal.Vector(1.3, 1.3, 1.3),
    )
    count += 1
# far-shore treeline + hills silhouettes
for k in range(90):
    s = rng.uniform(7.0, 12.0)
    fx = rng.uniform(-26000, -15500)
    fz = -120
    mesh_actor(
        model_path("bush_shrub"),
        f"FarBush_{k}",
        unreal.Vector(fx, rng.uniform(-16000, 16000), fz),
        rot=unreal.Rotator(roll=0, pitch=0, yaw=rng.uniform(0, 360)),
        scale=unreal.Vector(s, s, s * 1.4),
    )
    count += 1
for i, (hx, hy, hs) in enumerate(
    ((-23800, -9000, 20), (-24600, 3000, 24), (-23500, 11000, 18))
):
    mesh_actor(
        model_path("boulder_rock_1"),
        f"FarHill_{i}",
        unreal.Vector(hx, hy, -1500),
        rot=unreal.Rotator(roll=0, pitch=0, yaw=i * 70),
        scale=unreal.Vector(hs, hs, hs * 0.55),
    )
    count += 1

# back treeline behind the house so the hero horizon is forest, not void
for k in range(36):
    s = rng.uniform(10.0, 16.0)
    mesh_actor(
        model_path("bush_shrub"),
        f"BackBush_{k}",
        unreal.Vector(rng.uniform(8000, 14000), rng.uniform(-22000, 22000), 0),
        rot=unreal.Rotator(roll=0, pitch=0, yaw=rng.uniform(0, 360)),
        scale=unreal.Vector(s, s, s * 1.3),
    )
    count += 1
for i, (hx, hy, hs) in enumerate(((13500, -8000, 26), (14800, 7000, 30))):
    mesh_actor(
        model_path("boulder_rock_1"),
        f"BackHill_{i}",
        unreal.Vector(hx, hy, -1200),
        rot=unreal.Rotator(roll=0, pitch=0, yaw=i * 110),
        scale=unreal.Vector(hs, hs, hs * 0.55),
    )
    count += 1

# ---------- Fab pine forest (Modular Rural Cabins, free pack) ----------
PINES = FAB_PINES  # defined in the preflight section (verified present there)
pine_h = []
for pp in PINES:
    pm = unreal.load_asset(pp)
    pbb = pm.get_bounding_box()
    pine_h.append((pp, pbb.max.z - pbb.min.z, pbb.min.z))


def fab_pine(label, x, y, ground_z, target_h):
    pp, bh, bmin = pine_h[rng.randrange(len(pine_h))]
    s = target_h / bh
    mesh_actor(
        pp,
        label,
        unreal.Vector(x, y, ground_z - bmin * s - 15),
        rot=unreal.Rotator(roll=0, pitch=0, yaw=rng.uniform(0, 360)),
        scale=unreal.Vector(s, s, s),
    )


for k in range(30):  # forest behind the house (+X):
    fab_pine(
        f"FabPine_Back_{k}",
        rng.uniform(1800, 4500),
        rng.uniform(-6500, 6500),
        0,
        rng.uniform(1300, 2000),
    )
    count += 1
for k in range(24):  # side copses framing the clearing:
    side = -1 if k % 2 == 0 else 1
    fab_pine(
        f"FabPine_Side_{k}",
        rng.uniform(-1800, 2500),
        side * rng.uniform(1900, 5200),
        0,
        rng.uniform(1200, 1900),
    )
    count += 1
for k in range(70):  # far-shore forest across the lake:
    fab_pine(
        f"FabPine_Far_{k}",
        rng.uniform(-25000, -16500),
        rng.uniform(-14000, 14000),
        -120,
        rng.uniform(1400, 2200),
    )
    count += 1
for k, fy in enumerate(
    (-5600, -6200, 5400, 6100)
):  # near-shore framing pines (hero corridor kept clear)
    fab_pine(
        f"FabPine_Frame_{k}", -2350 + (k % 2) * 250, fy, -60, rng.uniform(1500, 1900)
    )
    count += 1

# ---------- outdoor lighting rig (components only, per DefaultOutdoorLighting) ----------
sun = spawn(
    "DirectionalLight",
    "Sun_Main",
    unreal.Vector(0, 0, 3000),
    unreal.Rotator(roll=0, pitch=-42, yaw=38),
)
sc = get_light_comp(sun)
sc.set_editor_property("intensity", 5.0)
set_prop(sc, ["atmosphere_sun_light"], True)
set_prop(sc, ["atmosphere_sun_light_index"], 0)

spawn("SkyAtmosphere", "Sky_Main", unreal.Vector(0, 0, 0))

sky = spawn("SkyLight", "SkyLight_Main", unreal.Vector(0, 0, 500))
skc = get_light_comp(sky)
set_prop(skc, ["real_time_capture", "real_time_capture_enabled"], True)
skc.set_editor_property("intensity", 2.2)

fog = spawn("ExponentialHeightFog", "Fog_Main", unreal.Vector(0, 0, 0))
fc = fog.get_component_by_class(unreal.ExponentialHeightFogComponent)
fc.set_editor_property("fog_density", 0.0062)
set_prop(fc, ["volumetric_fog", "enable_volumetric_fog"], False)

ppv = spawn("PostProcessVolume", "PPV_Main", unreal.Vector(0, 0, 300))
set_prop(ppv, ["unbound", "b_unbound"], True)
settings = ppv.get_editor_property("settings")
# NOTE (measured 2026-12-21): AEM_MANUAL + bias rendered the editor/PIE
# viewports near-black while offscreen SceneCapture stayed bright. Keep
# the default auto histogram exposure (no overrides) so every view path
# (editor, PIE, offscreen) exposes correctly; dusk lifts via apply_dusk.py.
ppv.set_editor_property("settings", settings)

porch = spawn("PointLight", "PorchLight", unreal.Vector(-900, 0, TERRACE_TOP + 260))
pc = get_light_comp(porch)
pc.set_editor_property("intensity", 35.0)
set_prop(pc, ["attenuation_radius"], 1600.0)
set_prop(pc, ["cast_shadows"], False)

spawn(
    "PlayerStart",
    "PlayerStart_Main",
    unreal.Vector(0, 0, F + 170),
    look_at(unreal.Vector(0, 0, F + 170), unreal.Vector(-3000, 0, F + 100)),
)

CAMERAS = {
    "Cam_HeroExterior": ((-3000, -2200, 750), (0, 0, 350), 54),
    "Cam_LakeDusk": ((-4800, 800, 220), (0, 0, 380), 55),
    "Cam_TerraceView": ((-1750, 900, 210), (-7500, -300, 40), 66),
    # Real interior: Fab cabin is enterable (doors opened in assembly).
    "Cam_Interior": ((60, 0, F + 175), (-3000, 0, F + 100), 70),
}
actual_fov = {}
for cname, (loc, tgt, hfov_deg) in CAMERAS.items():
    lv = unreal.Vector(*loc)
    cam = spawn("CineCameraActor", cname, lv, look_at(lv, unreal.Vector(*tgt)))
    # Apply the intended horizontal FOV via focal length (36mm sensor width),
    # then read back the effective value for result reporting.
    focal = 18.0 / math.tan(math.radians(hfov_deg / 2.0))
    actual = float(hfov_deg)
    try:
        cc = cam.camera_component
        cc.set_editor_property("current_focal_length", focal)
        fb = cc.get_editor_property("filmback")
        sw = fb.get_editor_property("sensor_width")
        actual = round(2.0 * math.degrees(math.atan(sw / 2.0 / focal)), 1)
    except Exception as e:
        unreal.log_warning(f"[LakesideV1] camera {cname} focal set failed: {e}")
    actual_fov[cname] = actual

les.save_current_level()
log("Lakeside_Main v1 saved (day state)")

result = {
    "map": MAP_PATH,
    "scatter_count": count,
    "house_loc": [0, 0, house_z],
    "cameras": {
        k: {"loc": list(v[0]), "target": list(v[1]), "fov_h": actual_fov.get(k, v[2])}
        for k, v in CAMERAS.items()
    },
    "actors": len(eas.get_all_level_actors()),
}
