"""Mount both porch sconces flush on the solid front-door jamb pillars (2026-12-25).

Lodge_Sconce_-190 and Lodge_Sconce_-50 used to hang at Y=-190/-50, X=-424,
in front of the West_Living / West_Dining panoramic glass: their backs sat
about 7.9 cm / 4 cm west of the glass or mullion faces with nothing behind
them. Both now sit centred on the solid 20 cm jamb pillars beside the front
door (Lodge_DoorPillarS / Lodge_DoorPillarN), the same pillar pair that backs
the two light switches, each brass back 0.15 cm off the exterior face (no
float, no embed). The glow pane keeps its front flush with the brass front.
Symmetry about the door centre is preserved because the pillar centres are
symmetric. The south sconce shares its pillar with Switch_Porch but stays
26 cm clear of it in Z (sconce 185..212, switch 145..159). Door_Front opens
inward (open_yaw +95 from its north hinge), so its leaf never sweeps west of
the closed plane; both sconce backs sit west of that plane. PorchLight, the
shared porch point light at (-485, -120, 275), is not tied to either sconce
and does not move. build_lodge_and_forest.py carries the identical
parametric position; actor labels keep their historic -190/-50 ids.

All target positions and geometry assertions run before anything moves. The
map is saved only when an actor actually has to move (> 0.01 cm), so an
idempotent rerun leaves the .umap byte-identical.

Run headless (no editor open):

    $env:LAKESIDE_INSPECT_COMMANDLET='1'
    & 'D:\\ue5.9\\UE_5.9\\Engine\\Binaries\\Win64\\UnrealEditor-Cmd.exe' `
        unreal-lakeside\\LakesideCottageUE.uproject -run=pythonscript `
        -script=unreal-lakeside\\Tools\\fix_sconce_mount.py `
        -unattended -nullrhi -nop4 -nosplash -nosound -NoAutoSave

In an open editor on Lakeside_Main it can also run via mcp_py.py.
"""

import os

import unreal

TARGET = "/Game/Maps/Lakeside_Main"
GAP_CM = 0.15
# Z spans built by build_lodge_and_forest.py (brass 185..212, glow 189..208).
EXPECTED_Z_SPAN = {"brass": (185.0, 212.0), "glow": (189.0, 208.0)}
MOVE_EPSILON_CM = 0.01
# (sconce label suffix, pillar label): historic label ids are kept stable.
PAIRS = (
    ("-190", "Lodge_DoorPillarS"),
    ("-50", "Lodge_DoorPillarN"),
)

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


def bounds_of(label):
    center, half = find_actor(label).get_actor_bounds(False)
    return center, half


pillars = {}
for suffix, pillar_label in PAIRS:
    p_center, p_half = bounds_of(pillar_label)
    pillars[pillar_label] = (p_center, p_half)
    print(
        f"LAKESIDE_{pillar_label} center=({p_center.x:.2f},{p_center.y:.2f},{p_center.z:.2f}) "
        f"half=({p_half.x:.2f},{p_half.y:.2f},{p_half.z:.2f}) "
        f"face_out={p_center.x - p_half.x:.2f} "
        f"spanY=({p_center.y - p_half.y:.2f}..{p_center.y + p_half.y:.2f}) "
        f"spanZ=({p_center.z - p_half.z:.2f}..{p_center.z + p_half.z:.2f})"
    )
    assert abs(p_half.x * 2.0 - 20.0) < 1.0, f"{pillar_label} thickness not 20 cm solid"
    assert abs(p_half.y * 2.0 - 16.0) < 1.0, f"{pillar_label} width not 16 cm"

p_south = pillars["Lodge_DoorPillarS"][0]
p_north = pillars["Lodge_DoorPillarN"][0]
face_out = p_south.x - pillars["Lodge_DoorPillarS"][1].x
assert abs(face_out - (p_north.x - pillars["Lodge_DoorPillarN"][1].x)) < 0.01

glass_c, glass_h = bounds_of("Lodge_Glass_West_Living")
door = find_actor("Door_Front")
door_c, door_h = door.get_actor_bounds(False)
door_loc = door.get_actor_location()
header_c, _ = bounds_of("Lodge_DoorHeader")
print(
    f"LAKESIDE_GLASS_WEST_LIVING center=({glass_c.x:.2f},{glass_c.y:.2f},{glass_c.z:.2f}) "
    f"half=({glass_h.x:.2f},{glass_h.y:.2f},{glass_h.z:.2f}) "
    f"spanY=({glass_c.y - glass_h.y:.2f}..{glass_c.y + glass_h.y:.2f})"
)
print(
    f"LAKESIDE_DOOR_FRONT pivot=({door_loc.x:.2f},{door_loc.y:.2f},{door_loc.z:.2f}) "
    f"boundsCenter=({door_c.x:.2f},{door_c.y:.2f},{door_c.z:.2f}) "
    f"half=({door_h.x:.2f},{door_h.y:.2f},{door_h.z:.2f}) headerY={header_c.y:.2f}"
)
assert abs(0.5 * (p_south.y + p_north.y) - header_c.y) < 0.01, (
    "pillar centres are not symmetric about the door centre"
)

porch_light = find_actor("PorchLight")
pl_loc = porch_light.get_actor_location()
print(
    f"LAKESIDE_PORCHLIGHT loc=({pl_loc.x:.2f},{pl_loc.y:.2f},{pl_loc.z:.2f}) unchanged"
)

sw_c, sw_h = bounds_of("Switch_Porch")
sw_z_max = sw_c.z + sw_h.z
print(
    f"LAKESIDE_SWITCH_PORCH boundsC=({sw_c.x:.2f},{sw_c.y:.2f},{sw_c.z:.2f}) "
    f"half=({sw_h.x:.2f},{sw_h.y:.2f},{sw_h.z:.2f}) spanZ=({sw_c.z - sw_h.z:.2f}..{sw_z_max:.2f})"
)

# Plan every target and assert pillar backing, clearance and door sweep
# before moving anything.
plans = []
for suffix, pillar_label in PAIRS:
    p_center, p_half = pillars[pillar_label]
    face = p_center.x - p_half.x
    for kind, label in (
        ("brass", f"Lodge_Sconce_{suffix}"),
        ("glow", f"Lodge_SconceGlow_{suffix}"),
    ):
        actor = find_actor(label)
        old_loc = actor.get_actor_location()
        old_c, old_h = actor.get_actor_bounds(False)
        exp_z0, exp_z1 = EXPECTED_Z_SPAN[kind]
        assert abs((old_c.z - old_h.z) - exp_z0) < 0.01 and abs((old_c.z + old_h.z) - exp_z1) < 0.01, (
            f"{label} Z span ({old_c.z - old_h.z:.2f}..{old_c.z + old_h.z:.2f}) "
            f"!= build_lodge_and_forest.py span ({exp_z0:.2f}..{exp_z1:.2f})"
        )

        if kind == "brass":
            target_x = face - GAP_CM - old_h.x
        else:
            # Glow front stays flush with the brass front face.
            _, brass_h = bounds_of(f"Lodge_Sconce_{suffix}")
            target_x = (face - GAP_CM - brass_h.x) - brass_h.x + old_h.x
        target_loc = unreal.Vector(target_x, p_center.y, old_loc.z)
        t_center = unreal.Vector(
            old_c.x + (target_loc.x - old_loc.x),
            old_c.y + (target_loc.y - old_loc.y),
            old_c.z + (target_loc.z - old_loc.z),
        )
        back_gap = face - (t_center.x + old_h.x) if kind == "brass" else None
        old_back_gap = face - (old_c.x + old_h.x)
        displacement = (
            (target_loc.x - old_loc.x) ** 2
            + (target_loc.y - old_loc.y) ** 2
            + (target_loc.z - old_loc.z) ** 2
        ) ** 0.5
        print(
            f"LAKESIDE_{label}_BEFORE loc=({old_loc.x:.2f},{old_loc.y:.2f},{old_loc.z:.2f}) "
            f"boundsC=({old_c.x:.2f},{old_c.y:.2f},{old_c.z:.2f}) "
            f"half=({old_h.x:.2f},{old_h.y:.2f},{old_h.z:.2f}) back_gap_to_pillar_face={old_back_gap:.2f}"
        )
        print(
            f"LAKESIDE_{label}_PLAN target=({target_loc.x:.2f},{target_loc.y:.2f},{target_loc.z:.2f}) "
            f"back_gap={back_gap if back_gap is None else round(back_gap, 3)} "
            f"displacement={displacement:.4f} "
            f"spanY=({t_center.y - old_h.y:.2f}..{t_center.y + old_h.y:.2f}) "
            f"spanZ=({t_center.z - old_h.z:.2f}..{t_center.z + old_h.z:.2f})"
        )
        if kind == "brass":
            assert abs(back_gap - GAP_CM) < 0.05, (
                f"{label} planned back gap {back_gap} != {GAP_CM}"
            )
            # Door_Front is currently open and swings inward from its north
            # hinge, so this assert does not rely on the leaf's current pose:
            # the sconce east face must stay west of the closed leaf plane
            # (door_c.x - door_h.x), on the exterior side of the pillar and
            # door-axis plane the leaf pivots in.
            assert t_center.x + old_h.x < door_c.x - door_h.x, (
                f"{label} east face {t_center.x + old_h.x:.2f} reaches the door leaf plane"
            )
            assert t_center.z - old_h.z > sw_z_max, (
                f"{label} planned Z span reaches Switch_Porch on the same pillar"
            )
        assert (
            t_center.y - old_h.y >= p_center.y - p_half.y - 0.01
            and t_center.y + old_h.y <= p_center.y + p_half.y + 0.01
        ), (
            f"{label} planned spanY escapes {pillar_label} "
            f"({p_center.y - p_half.y:.2f}..{p_center.y + p_half.y:.2f})"
        )
        assert (
            t_center.z - old_h.z >= p_center.z - p_half.z - 0.01
            and t_center.z + old_h.z <= p_center.z + p_half.z + 0.01
        ), f"{label} planned spanZ escapes {pillar_label}"
        plans.append(
            {
                "label": label,
                "actor": actor,
                "target_loc": target_loc,
                "needs_move": displacement > MOVE_EPSILON_CM,
            }
        )

if any(p["needs_move"] for p in plans):
    for p in plans:
        if not p["needs_move"]:
            continue
        actor = p["actor"]
        actor.set_actor_location(p["target_loc"], False, True)
        c, h = actor.get_actor_bounds(False)
        loc = actor.get_actor_location()
        print(
            f"LAKESIDE_{p['label']}_AFTER loc=({loc.x:.2f},{loc.y:.2f},{loc.z:.2f}) "
            f"boundsC=({c.x:.2f},{c.y:.2f},{c.z:.2f}) half=({h.x:.2f},{h.y:.2f},{h.z:.2f})"
        )
    assert unreal.EditorLoadingAndSavingUtils.save_map(world, TARGET), "save_map failed"
    print("LAKESIDE_SCONCES_MOUNTED saved")
else:
    print("LAKESIDE_SCONCES_ALREADY_MOUNTED nothing_to_save")
