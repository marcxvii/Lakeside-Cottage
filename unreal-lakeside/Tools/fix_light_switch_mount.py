"""Mount both light switches flush on the solid front-door south pillar (2026-12-25).

Switch_Interior and Switch_Porch used to sit back to back at Y=-188 on the
living-room panoramic glass edge (interior X=-396, porch X=-424), each floating
about 2.5 cm off the wall face, so from inside they read through the glass as
two plates hovering side by side. Both now sit on Lodge_DoorPillarS, the solid
20 cm jamb pillar south of the front door: the interior plate is centred on
the pillar at the interior face, the porch plate centred on the same pillar
at the exterior face, each back 0.15 cm off the face (no float, no embed, no
Z-fighting; the +X rocker at local X 1.5..3.1 is untouched). The nearest
plate corner stays beyond the measured door width from the Door_Front hinge,
so the open door can never sweep a plate. build_lodge_and_forest.py carries
the identical parametric position.

All target positions and geometry/door-swing assertions run before anything
moves. The map is saved only when a plate actually has to move (> 0.01 cm),
so an idempotent rerun leaves the .umap byte-identical.

Run headless (no editor open):

    $env:LAKESIDE_INSPECT_COMMANDLET='1'
    & 'D:\\ue5.9\\UE_5.9\\Engine\\Binaries\\Win64\\UnrealEditor-Cmd.exe' `
        unreal-lakeside\\LakesideCottageUE.uproject -run=pythonscript `
        -script=unreal-lakeside\\Tools\\fix_light_switch_mount.py `
        -unattended -nullrhi -nop4 -nosplash -nosound -NoAutoSave

In an open editor on Lakeside_Main it can also run via mcp_py.py.
"""

import os

import unreal

TARGET = "/Game/Maps/Lakeside_Main"
PILLAR_LABEL = "Lodge_DoorPillarS"
PANEL_HALF_X = 1.5  # SwitchMesh cube: 100 cm * scale 0.03 / 2 (LakesideLightActor.cpp)
GAP_CM = 0.15
SWITCH_Z = 152.0
MOVE_EPSILON_CM = 0.01

editor = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem)
if os.environ.get("LAKESIDE_INSPECT_COMMANDLET") == "1":
    if not unreal.get_editor_subsystem(unreal.LevelEditorSubsystem).load_level(TARGET):
        raise RuntimeError("Cannot load " + TARGET)
world = editor.get_editor_world()
if not world or not world.get_path_name().startswith(TARGET + "."):
    raise RuntimeError("Expected Lakeside_Main. Open the correct map first.")

eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)


def find_actor(label):
    matches = [a for a in eas.get_all_level_actors() if a.get_actor_label() == label]
    if len(matches) != 1:
        raise RuntimeError(
            f"Expected exactly one actor labelled {label!r}, found {len(matches)}"
        )
    return matches[0]


def measure_door_width(door, pillar_south, pillar_north):
    """Measured Door_01 leaf width (mesh bounds), falling back to the opening."""
    try:
        mesh = door.get_door_mesh().get_editor_property("static_mesh")
        bb = mesh.get_bounding_box()
        width = bb.max.y - bb.min.y
        if width > 10.0:
            return width, "door_mesh_bounds"
        print(f"LAKESIDE_DOOR_WIDTH_MESH_IMPLAUSIBLE width={width:.2f}")
    except Exception as exc:
        print(f"LAKESIDE_DOOR_WIDTH_MESH_FAILED {exc}")
    _, s_half = pillar_south.get_actor_bounds(False)
    s_center, _ = pillar_south.get_actor_bounds(False)
    n_center, n_half = pillar_north.get_actor_bounds(False)
    return (n_center.y - n_half.y) - (
        s_center.y + s_half.y
    ), "door_opening_between_pillars"


pillar = find_actor(PILLAR_LABEL)
pillar_north = find_actor("Lodge_DoorPillarN")
p_center, p_half = pillar.get_actor_bounds(False)
face_in = p_center.x + p_half.x  # interior (east) face of the solid pillar
face_out = p_center.x - p_half.x  # exterior (west) face
pillar_y = p_center.y
glass_c, glass_h = find_actor("Lodge_Glass_West_Living").get_actor_bounds(False)
mull_c, mull_h = find_actor("Lodge_MullY_West_Living_3").get_actor_bounds(False)
door = find_actor("Door_Front")
door_loc = door.get_actor_location()
door_w, door_w_source = measure_door_width(door, pillar, pillar_north)
print(
    f"LAKESIDE_PILLAR center=({p_center.x:.2f},{p_center.y:.2f},{p_center.z:.2f}) "
    f"half=({p_half.x:.2f},{p_half.y:.2f},{p_half.z:.2f}) face_in={face_in:.2f} face_out={face_out:.2f}"
)
print(
    f"LAKESIDE_GLASS_WEST_LIVING center=({glass_c.x:.2f},{glass_c.y:.2f},{glass_c.z:.2f}) "
    f"half=({glass_h.x:.2f},{glass_h.y:.2f},{glass_h.z:.2f}) "
    f"mullionN3 center=({mull_c.x:.2f},{mull_c.y:.2f},{mull_c.z:.2f}) half=({mull_h.x:.2f},{mull_h.y:.2f},{mull_h.z:.2f})"
)
print(
    f"LAKESIDE_DOOR_FRONT pivot=({door_loc.x:.2f},{door_loc.y:.2f},{door_loc.z:.2f}) "
    f"yaw={door.get_actor_rotation().yaw:.1f} door_w={door_w:.2f} door_w_source={door_w_source}"
)
assert abs(p_half.x * 2.0 - 20.0) < 1.0, (
    f"pillar thickness {p_half.x * 2.0} not 20 cm solid"
)
assert (
    p_center.z - p_half.z < SWITCH_Z - 7.0 and p_center.z + p_half.z > SWITCH_Z + 7.0
), "pillar does not back the switch height"
# The whole 9 cm plate width must land on the pillar, clear of the glass span.
assert abs(p_half.y * 2.0 - 16.0) < 1.0, f"pillar width {p_half.y * 2.0} not 16 cm"

# Plan every target and assert all geometry + door swing before moving anything.
plans = []
for label, yaw, new_x in (
    ("Switch_Interior", 0.0, face_in + GAP_CM + PANEL_HALF_X),
    ("Switch_Porch", 180.0, face_out - GAP_CM - PANEL_HALF_X),
):
    sw = find_actor(label)
    old_loc = sw.get_actor_location()
    old_c, old_h = sw.get_actor_bounds(False)
    target_loc = unreal.Vector(new_x, pillar_y, SWITCH_Z)
    # Yaw is unchanged by the move, so the target AABB is the current one shifted.
    t_center = unreal.Vector(
        old_c.x + (target_loc.x - old_loc.x),
        old_c.y + (target_loc.y - old_loc.y),
        old_c.z + (target_loc.z - old_loc.z),
    )
    back_gap = (
        (t_center.x - old_h.x) - face_in
        if yaw == 0.0
        else face_out - (t_center.x + old_h.x)
    )
    center_dist = (
        (t_center.x - door_loc.x) ** 2 + (t_center.y - door_loc.y) ** 2
    ) ** 0.5
    corners = [
        (t_center.x + sx * old_h.x, t_center.y + sy * old_h.y)
        for sx in (-1.0, 1.0)
        for sy in (-1.0, 1.0)
    ]
    nearest_corner_dist = min(
        ((cx - door_loc.x) ** 2 + (cy - door_loc.y) ** 2) ** 0.5 for cx, cy in corners
    )
    displacement = (
        (target_loc.x - old_loc.x) ** 2
        + (target_loc.y - old_loc.y) ** 2
        + (target_loc.z - old_loc.z) ** 2
    ) ** 0.5
    yaw_delta = abs((sw.get_actor_rotation().yaw - yaw + 180.0) % 360.0 - 180.0)
    print(
        f"LAKESIDE_{label}_BEFORE loc=({old_loc.x:.2f},{old_loc.y:.2f},{old_loc.z:.2f}) "
        f"yaw={sw.get_actor_rotation().yaw:.1f} boundsCenter=({old_c.x:.2f},{old_c.y:.2f},{old_c.z:.2f}) "
        f"half=({old_h.x:.2f},{old_h.y:.2f},{old_h.z:.2f})"
    )
    print(
        f"LAKESIDE_{label}_PLAN target=({target_loc.x:.2f},{target_loc.y:.2f},{target_loc.z:.2f}) "
        f"yaw={yaw:.1f} back_gap={back_gap:.3f} displacement={displacement:.4f} yaw_delta={yaw_delta:.2f} "
        f"hinge_center_dist={center_dist:.2f} hinge_nearest_corner_dist={nearest_corner_dist:.2f} door_w={door_w:.2f}"
    )
    assert abs(back_gap - GAP_CM) < 0.05, (
        f"{label} planned back gap {back_gap} != {GAP_CM}"
    )
    assert (
        t_center.y - old_h.y >= p_center.y - p_half.y - 0.01
        and t_center.y + old_h.y <= p_center.y + p_half.y + 0.01
    ), (
        f"{label} planned plate ({t_center.y - old_h.y:.2f}..{t_center.y + old_h.y:.2f}) "
        f"escapes pillar ({p_center.y - p_half.y:.2f}..{p_center.y + p_half.y:.2f})"
    )
    # The open leaf sweeps every point within door_w of the hinge; the nearest
    # plate corner must sit strictly beyond it.
    assert nearest_corner_dist > door_w, (
        f"{label} nearest corner {nearest_corner_dist:.2f} from hinge is within door width {door_w:.2f}"
    )
    plans.append(
        {
            "label": label,
            "actor": sw,
            "yaw": yaw,
            "target_loc": target_loc,
            "needs_move": displacement > MOVE_EPSILON_CM or yaw_delta > MOVE_EPSILON_CM,
        }
    )

if any(p["needs_move"] for p in plans):
    for p in plans:
        if not p["needs_move"]:
            continue
        sw = p["actor"]
        sw.set_actor_rotation(unreal.Rotator(roll=0.0, pitch=0.0, yaw=p["yaw"]), False)
        sw.set_actor_location(p["target_loc"], False, True)
        c, h = sw.get_actor_bounds(False)
        loc = sw.get_actor_location()
        print(
            f"LAKESIDE_{p['label']}_AFTER loc=({loc.x:.2f},{loc.y:.2f},{loc.z:.2f}) yaw={p['yaw']:.1f} "
            f"boundsCenter=({c.x:.2f},{c.y:.2f},{c.z:.2f}) half=({h.x:.2f},{h.y:.2f},{h.z:.2f})"
        )
    assert unreal.EditorLoadingAndSavingUtils.save_map(world, TARGET), "save_map failed"
    print("LAKESIDE_SWITCHES_MOUNTED saved")
else:
    print("LAKESIDE_SWITCHES_ALREADY_MOUNTED nothing_to_save")
