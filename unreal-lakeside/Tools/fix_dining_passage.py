"""Move the firewood rack out of the dining pocket mouth (2026-12-24).

The rack used to stand at (-5, 238) between the dining table and the kitchen
island, sealing the pocket: every route from the dining area into the kitchen
was a zero-margin squeeze for the 68 cm player capsule, and the dining dirt
spot could only be scrubbed from the corridor mouth. The rack now stands flat
against the island south face at (20, 285), opening a comfortable walking
route dining -> pocket -> west of the island -> kitchen. See
docs/DINING_PASSAGE_QA.md.

Run headless (no editor open):

    $env:LAKESIDE_INSPECT_COMMANDLET='1'
    & 'D:\\ue5.9\\UE_5.9\\Engine\\Binaries\\Win64\\UnrealEditor-Cmd.exe' `
        unreal-lakeside\\LakesideCottageUE.uproject -run=pythonscript `
        -script=unreal-lakeside\\Tools\\fix_dining_passage.py `
        -unattended -nullrhi -nop4 -nosplash -nosound -NoAutoSave

In an open editor on Lakeside_Main it can also run via mcp_py.py. Idempotent.
populate_m2_renovation.py and refine_arrival.py carry the same position so a
rebuild reproduces it.
"""

import os

import unreal

TARGET = "/Game/Maps/Lakeside_Main"
RACK_LABEL = "M2_Carry_Firewood"
NEW_LOCATION = unreal.Vector(20.0, 285.0, 36.0)
FLOOR_Z = 36.0

editor = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem)
if os.environ.get("LAKESIDE_INSPECT_COMMANDLET") == "1":
    if not unreal.get_editor_subsystem(unreal.LevelEditorSubsystem).load_level(TARGET):
        raise RuntimeError("Cannot load " + TARGET)
world = editor.get_editor_world()
if not world or not world.get_path_name().startswith(TARGET + "."):
    raise RuntimeError("Expected Lakeside_Main. Open the correct map first.")

eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
actors = {a.get_actor_label(): a for a in eas.get_all_level_actors()}
rack = actors[RACK_LABEL]

old_center, old_half = rack.get_actor_bounds(False)
print(
    f"LAKESIDE_RACK_BEFORE center=({old_center.x:.1f},{old_center.y:.1f},{old_center.z:.1f}) "
    f"half=({old_half.x:.1f},{old_half.y:.1f},{old_half.z:.1f})"
)

rack.set_actor_rotation(unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0), False)
rack.set_actor_location(NEW_LOCATION, False, True)

center, half = rack.get_actor_bounds(False)
bottom = center.z - half.z
print(
    f"LAKESIDE_RACK_AFTER center=({center.x:.1f},{center.y:.1f},{center.z:.1f}) "
    f"half=({half.x:.1f},{half.y:.1f},{half.z:.1f}) bottom={bottom:.2f}"
)
assert abs(bottom - FLOOR_Z) < 1.0, f"rack bottom {bottom} not on floor {FLOOR_Z}"
assert abs(center.x - NEW_LOCATION.x) < 1.0 and abs(center.y - NEW_LOCATION.y) < 1.0, (
    f"rack centre ({center.x:.1f},{center.y:.1f}) not at {NEW_LOCATION}"
)


def check_clear(left, right):
    a, r = actors[left].get_actor_bounds(False)
    b, t = actors[right].get_actor_bounds(False)
    overlap = [
        getattr(r, axis) + getattr(t, axis) - abs(getattr(a, axis) - getattr(b, axis))
        for axis in ("x", "y", "z")
    ]
    assert min(overlap) <= 0.5, (left, right, overlap)


for pair in (
    (RACK_LABEL, "Kit_Island_Base"),
    (RACK_LABEL, "Kit_Island_Top"),
    (RACK_LABEL, "Din_Chair_E_1"),
    (RACK_LABEL, "Lodge_Part_SpineN"),
    (RACK_LABEL, "M2_Dirt_Dining"),
):
    check_clear(*pair)

island_base, island_half = actors["Kit_Island_Base"].get_actor_bounds(False)
assert center.y + half.y < island_base.y - island_half.y, (
    "rack north edge reaches island base"
)

assert unreal.EditorLoadingAndSavingUtils.save_map(world, TARGET), "save_map failed"
print("LAKESIDE_RACK_MOVED saved")
