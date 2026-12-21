#!/usr/bin/env python3
"""HISTORICAL iteration script (merged into Tools/build_lakeside_v1.py).

Transient Fab-cabin assembly test in the Lakeside_Main editor world.
Do NOT use as the build entry point: it destroys CABIN_*/TEST_* actors in
whatever world is open (guarded to Lakeside_Main), retunes Sun/SkyLight,
and does not save. Kept as provenance for the measured module grid.

    exec(open(r"D:/Lakeside-Cottage/unreal-lakeside/Tools/assemble_cabin_test.py", encoding="utf-8").read())

Module grid measured 2026-12-21 (bounds + probe captures):
  Roof_4m is a COMPLETE gable segment (both slopes, ridge along local X,
  span 491 across local Y). Cabin footprint follows the pack grid:
  4m deep (X) x 8m long (Y), ridge along Y, porch to the lake (-X).
  Lower walls: origin z = F+127 (bottom at finished floor F=158).
  Roof segment origin z = eave + 128 (eave tips land on wall top).
Destroys TEST_*/PROBE_*/CABIN_* critique actors and the Mint house actor.
Does NOT save the level.
"""

import unreal

eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
BP = "/Game/Modular_Rural_Cabin/Meshes/Modular/Blueprints/"
F = 158.0
WALL_Z = F + 127.0
EAVE_Z = F + 426.0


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
    unreal.log(f"[CabinTest] {label} {name} at {loc} yaw={yaw}")
    return a


def hide_door_leaf(actor):
    # Probed component inventory: the leaf is exactly "Door_01"; the main
    # wall component ("Wall_Door_Windows_8m") must stay visible. Hide BOTH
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
                unreal.log_warning(f"[CabinTest] door collision off failed: {e}")
    return found


_world = unreal.EditorLevelLibrary.get_editor_world()
if not _world.get_path_name().startswith("/Game/Maps/Lakeside_Main"):
    raise RuntimeError(
        "assemble_cabin_test must run on Lakeside_Main only; "
        f"current world is {_world.get_path_name()}"
    )
for a in list(eas.get_all_level_actors()):
    lb = a.get_actor_label()
    if lb.startswith(("TEST_", "TESTCAM", "PROBE_", "CABIN_")) or lb == "House_MintCC0":
        eas.destroy_actor(a)

# --- walls: 8m long walls front/back (x=+-200), 4m end walls (y=+-400) ---
front = spawn_bp(
    "Wall_Door_Windows_8m", "CABIN_FrontWall", unreal.Vector(-200, 0, WALL_Z), 0
)
back = spawn_bp(
    "Wall_Door_Windows_8m", "CABIN_BackWall", unreal.Vector(200, 0, WALL_Z), 180
)
hide_door_leaf(front)
hide_door_leaf(back)
spawn_bp("Wall_Window_4m", "CABIN_EndS", unreal.Vector(0, -400, WALL_Z), 90)
spawn_bp("Wall_Window_4m", "CABIN_EndN", unreal.Vector(0, 400, WALL_Z), -90)
for i, (px, py) in enumerate(((-200, -400), (-200, 400), (200, -400), (200, 400))):
    spawn_bp("Wall_Pillar", f"CABIN_Pillar_{i}", unreal.Vector(px, py, WALL_Z), 0)

# --- foundation skirt (Bottom_Extender, top at F) + finished floor slab ---
for i, py in enumerate((-200, 200)):
    spawn_bp("Bottom_Extender_4m", f"CABIN_BaseF_{i}", unreal.Vector(-200, py, 30), 0)
    spawn_bp("Bottom_Extender_4m", f"CABIN_BaseB_{i}", unreal.Vector(200, py, 30), 180)
spawn_bp("Bottom_Extender_4m", "CABIN_BaseS", unreal.Vector(0, -400, 30), 90)
spawn_bp("Bottom_Extender_4m", "CABIN_BaseN", unreal.Vector(0, 400, 30), 90)
floor_mesh = unreal.load_asset("/Engine/BasicShapes/Cube")
floor_mat = unreal.load_asset("/Game/Materials/M_WoodDeck")
floor = eas.spawn_actor_from_class(
    unreal.StaticMeshActor, unreal.Vector(0, 0, 150), unreal.Rotator(0, 0, 0)
)
floor.set_actor_label("CABIN_Floor")
floor.static_mesh_component.set_static_mesh(floor_mesh)
floor.set_actor_scale3d(unreal.Vector(6.6, 10.6, 0.16))
if floor_mat:
    floor.static_mesh_component.set_material(0, floor_mat)

# --- roof: two full gable segments along Y (ridge along Y), ends = End pieces ---
# -90 seats eave tips into the wall top (measured hover gap in v12 capture).
roof_z = EAVE_Z + 128.0 - 90.0
spawn_bp("Roof_End_Left_4m", "CABIN_RoofS", unreal.Vector(0, -202, roof_z), 90)
spawn_bp("Roof_End_Right_4m", "CABIN_RoofN", unreal.Vector(0, 202, roof_z), 90)
# Sun from the south-west over the lake lights front + south faces; lift ambient.
for a in eas.get_all_level_actors():
    if a.get_actor_label() == "Sun_Main":
        a.set_actor_rotation(unreal.Rotator(roll=0, pitch=-42, yaw=38), False)
    elif a.get_actor_label() == "SkyLight_Main":
        comp = a.get_component_by_class(unreal.SkyLightComponent)
        if comp:
            comp.set_editor_property("intensity", 2.2)

# --- porch to the lake (-X), against the front wall at x=-328 outer face ---
spawn_bp("Porch_4x4m", "CABIN_Porch", unreal.Vector(-528, 0, 0), 0)
spawn_bp("Porch_Roof_4x4m", "CABIN_PorchRoof", unreal.Vector(-560, 0, 300), 0)

# --- interior warm lights ---
for i, (lx, ly, inten) in enumerate(((0, -250, 50), (0, 250, 50), (0, 0, 35))):
    a = eas.spawn_actor_from_class(
        unreal.PointLight, unreal.Vector(lx, ly, F + 250), unreal.Rotator(0, 0, 0)
    )
    a.set_actor_label(f"CABIN_Light_{i}")
    comp = a.get_component_by_class(unreal.PointLightComponent)
    comp.set_editor_property("intensity", float(inten))
    comp.set_editor_property("attenuation_radius", 1000.0)
    comp.set_editor_property("light_color", unreal.Color(255, 190, 120, 255))
    try:
        comp.set_editor_property("cast_shadows", False)
    except Exception:
        pass

# --- interior furniture props from the Fab pack (table + chairs if present) ---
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
                unreal.log(f"[CabinTest] prop {_key}: {_p}")
            del _prop_wanted[_key]
            break

# --- validation cameras ---
for label, loc, tgt in (
    ("CABIN_CAM_Hero", unreal.Vector(-2600, -2300, 950), unreal.Vector(0, 0, 420)),
    (
        "CABIN_CAM_In",
        unreal.Vector(120, 120, F + 175),
        unreal.Vector(-3000, 0, F + 100),
    ),
):
    rot = unreal.MathLibrary.find_look_at_rotation(loc, tgt)
    c = eas.spawn_actor_from_class(unreal.CineCameraActor, loc, rot)
    c.set_actor_label(label)

les.editor_set_viewport_realtime(True)
unreal.log("[CabinTest] assembly spawned (unsaved)")
