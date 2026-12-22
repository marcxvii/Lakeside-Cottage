#!/usr/bin/env python3
"""Wire M0 C++ interactables and default GameMode into Lakeside_Main.umap.

Run inside UE 5.9 Editor (via MCP execute_python) AFTER compiling
LakesideCottageUEEditor Win64 Development:

    exec(open(r"D:/Lakeside-Cottage/unreal-lakeside/Tools/wire_m0_cpp.py", encoding="utf-8").read())

Idempotent: removes previous M0_ tagged actors before respawning.
"""

import unreal

eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)

proj_dir = unreal.Paths.convert_relative_path_to_full(unreal.Paths.project_dir()).replace("\\", "/")
assert "unreal-lakeside" in proj_dir, f"Wrong project dir: {proj_dir}"

# 1. Remove previous M0 interactables (idempotent rerun)
TARGET_LABELS = {"Door_Front", "Door_Back", "Switch_Interior", "Switch_Porch", "Seat_TerraceBench"}
for actor in list(eas.get_all_level_actors()):
    if actor.get_actor_label() in TARGET_LABELS:
        eas.destroy_actor(actor)

by_label = {a.get_actor_label(): a for a in eas.get_all_level_actors()}


def spawn_cpp(cls_name, label, loc, rot):
    cls = getattr(unreal, cls_name, None)
    if cls is None:
        raise RuntimeError(f"C++ class unreal.{cls_name} not loaded yet. Compile LakesideCottageUEEditor first.")
    actor = eas.spawn_actor_from_class(cls, loc, rot)
    actor.set_actor_label(label)
    return actor


door_mesh = unreal.load_asset("/Game/Modular_Rural_Cabin/Meshes/Modular/Door_01.Door_01")
if not door_mesh:
    raise RuntimeError("Missing Door_01 mesh at /Game/Modular_Rural_Cabin/Meshes/Modular/Door_01.Door_01")

# 2. Front hinged door (starts open so Cam_Interior lakeside framing stays intact)
door_front = spawn_cpp(
    "LakesideDoorActor",
    "Door_Front",
    unreal.Vector(-190.5, 48.4, 278.2),
    unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0),
)
door_front.get_door_mesh().set_static_mesh(door_mesh)
door_front.set_editor_property("closed_yaw", 0.0)
door_front.set_editor_property("open_yaw", 95.0)
door_front.set_editor_property("start_open", True)
door_front.set_open(True, True)

# 3. Back hinged door (starts closed; swings inward into cabin)
door_back = spawn_cpp(
    "LakesideDoorActor",
    "Door_Back",
    unreal.Vector(190.5, -48.4, 278.2),
    unreal.Rotator(roll=0.0, pitch=0.0, yaw=180.0),
)
door_back.get_door_mesh().set_static_mesh(door_mesh)
door_back.set_editor_property("closed_yaw", 0.0)
door_back.set_editor_property("open_yaw", 95.0)
door_back.set_editor_property("start_open", False)
door_back.set_open(False, True)

# 4. Restore authored warm light intensities (in case a previous test left them off)
for lname, inten in (("CABIN_Light_0", 50.0), ("CABIN_Light_1", 50.0), ("CABIN_Light_2", 35.0), ("PorchLight", 35.0)):
    if lname in by_label:
        lc = by_label[lname].get_component_by_class(unreal.PointLightComponent)
        if lc:
            lc.set_editor_property("intensity", inten)
            lc.set_visibility(True, True)

# Create clean matte ivory switch material (no WorldGridMaterial checkerboard)
def get_switch_material():
    mat_path = "/Game/Materials/M_SwitchPlate"
    if unreal.EditorAssetLibrary.does_asset_exist(mat_path):
        return unreal.load_asset(mat_path)
    tools = unreal.AssetToolsHelpers.get_asset_tools()
    mat = tools.create_asset("M_SwitchPlate", "/Game/Materials", unreal.Material, unreal.MaterialFactoryNew())
    mel = unreal.MaterialEditingLibrary
    col = mel.create_material_expression(mat, unreal.MaterialExpressionConstant3Vector, -300, -100)
    col.set_editor_property("constant", unreal.LinearColor(0.86, 0.82, 0.75, 1.0))
    mel.connect_material_property(col, "", unreal.MaterialProperty.MP_BASE_COLOR)
    rgh = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -300, 60)
    rgh.set_editor_property("r", 0.42)
    mel.connect_material_property(rgh, "", unreal.MaterialProperty.MP_ROUGHNESS)
    mel.recompile_material(mat)
    unreal.EditorAssetLibrary.save_asset(mat_path)
    return mat

switch_mat = get_switch_material()

# 5. Interior light switch beside front door (controls CABIN_Light_0..2)
sw_int = spawn_cpp(
    "LakesideLightActor",
    "Switch_Interior",
    unreal.Vector(-182.0, -82.0, 285.0),
    unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0),
)
sw_int.get_component_by_class(unreal.StaticMeshComponent).set_material(0, switch_mat)
int_lights = [by_label[n] for n in ("CABIN_Light_0", "CABIN_Light_1", "CABIN_Light_2") if n in by_label]
sw_int.set_editor_property("controlled_lights", int_lights)
sw_int.set_editor_property("start_on", True)

# 6. Porch light switch just outside front door
sw_porch = spawn_cpp(
    "LakesideLightActor",
    "Switch_Porch",
    unreal.Vector(-212.0, -82.0, 285.0),
    unreal.Rotator(roll=0.0, pitch=0.0, yaw=180.0),
)
sw_porch.get_component_by_class(unreal.StaticMeshComponent).set_material(0, switch_mat)
porch_lights = [by_label["PorchLight"]] if "PorchLight" in by_label else []
sw_porch.set_editor_property("controlled_lights", porch_lights)
sw_porch.set_editor_property("start_on", True)

# 6. Terrace log bench seat facing the lake (-X)
seat_bench = spawn_cpp(
    "LakesideSeatActor",
    "Seat_TerraceBench",
    unreal.Vector(-820.0, -260.0, 55.0),
    unreal.Rotator(roll=0.0, pitch=0.0, yaw=180.0),
)

# 7. Seat PlayerStart cleanly on cabin floor (floor top = 158, capsule half-height = 88 => 246 + 4 buffer)
if "PlayerStart_Main" in by_label:
    ps = by_label["PlayerStart_Main"]
    ps.set_actor_location(unreal.Vector(0.0, 0.0, 250.0), False, False)

# 8. Ensure WorldSettings default GameMode is ALakesideGameMode
world = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem).get_editor_world()
ws = world.get_world_settings()
gm_cls = getattr(unreal, "LakesideGameMode", None)
if gm_cls is not None:
    ws.set_editor_property("default_game_mode", gm_cls)

les.save_current_level()

result = {
    "status": "OK",
    "project": proj_dir,
    "doors": ["Door_Front (open)", "Door_Back (closed)"],
    "interior_lights_linked": len(int_lights),
    "porch_lights_linked": len(porch_lights),
    "seat": "Seat_TerraceBench",
    "game_mode": gm_cls.__name__ if gm_cls else "MISSING",
}
print(result)
