"""Wave 3 Turbo content for Lakeside_Main (2026-12-25, idempotent).

1. LakeHouse2 interior upgrade: the Wave 2 block placeholder furniture is
   replaced by real grounded meshes (sofa, lounge chair, coffee table,
   dining chairs, log pile) plus rug, stone hearth surround with iron
   firebox and ember bed, credenza and dining table. Three real C++ actors
   are placed: M3_Repair_LakeHouse2_Hearth (ALakesideRepairSpotActor),
   M3_Dirt_LakeHouse2_Floor (ALakesideDirtActor) and
   M3_Light_LakeHouse2_Switch (ALakesideLightActor controlling the new
   LakeHouse2_LightReading). The three Wave 2 lights are reset to the
   undelivered dim contract values; delivery states are applied in C++.
   Two new terrace deck lights with low emissive shells are added.
2. LoopTrail: lakeside loop closure. North-west segment NorthRest
   (1050,7050) west along the north shore to the shed (-2600,6200), then
   the east-shore segment south to the main lodge (0,0). The finished
   tread profile is a grade-clamped smoothing of the sampled terrain
   (adjacent finished tread slope <= 10%); low shore stretches
   (raw height < WATER_Z+120) and stretches where the raw terrain was cut
   or filled by more than 28cm use stilted boardwalk decks instead.
3. Wave3Veg: directed ISM reeds, moss rocks, fallen logs, pines, grass
   and bush on the north and north-west shores, kept off the trails, the
   WaterDeck and both lake-house view wedges.
4. WaterDeck: a stilted waterfront rest deck on the north shore with
   sampled-and-buried pillars, bench and a low warm lamp.

Every ground contact samples generate_island_terrain.island_height().
A rerun that finds the full Wave 3 anchor set only re-asserts the light
contract values and leaves the .umap untouched. build_lodge_and_forest.py
carries the identical parametric build (see build_wave3_content there).

The trail constants and the pure profile helpers are importable in plain
Python (no unreal) so the terrain grades can be verified offline.

Run headless (no editor open):
    $env:LAKESIDE_INSPECT_COMMANDLET='1'
    & 'D:\\ue5.9\\UE_5.9\\Engine\\Binaries\\Win64\\UnrealEditor-Cmd.exe' `
        'D:\\Lakeside-Cottage\\unreal-lakeside\\LakesideCottageUE.uproject' `
        -run=pythonscript `
        -script='D:\\Lakeside-Cottage\\unreal-lakeside\\Tools\\expand_wave3_content.py' `
        -unattended -nullrhi -nop4 -nosplash -nosound -NoAutoSave
"""

import importlib.util
import math
import os
import random

try:
    import unreal
except ImportError:  # plain-Python offline verification only
    unreal = None

TARGET = "/Game/Maps/Lakeside_Main"
WATER_Z = -180.0
SHED_POS = (-2600.0, 6200.0)
HOUSE_POS = (4600.0, 3800.0)
HOUSE_HALF_X = 290.0
HOUSE_HALF_Y = 400.0
LODGE_POS = (0.0, 0.0)
REST_TERRACE_POS = (1050.0, 7050.0)

NORTH_TRAIL_POINTS = [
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

# Lakeside loop closure polylines (cm). NW: NorthRest west along the north
# shore into the shed north/east entrance. EAST: shed around the east shore
# south to the main lodge terrace at (0, 0).
NW_TRAIL_POINTS = [
    (1050.0, 7050.0),
    (500.0, 7000.0),
    (0.0, 6900.0),
    (-700.0, 6750.0),
    (-1400.0, 6550.0),
    (-2000.0, 6400.0),
    (-2600.0, 6200.0),
]
EAST_TRAIL_POINTS = [
    (-2600.0, 6200.0),
    (-1800.0, 5600.0),
    (-1000.0, 4800.0),
    (-400.0, 3800.0),
    (0.0, 2800.0),
    (-200.0, 1500.0),
    (0.0, 0.0),
]
TRAIL_SAMPLE_STEP = 150.0
# Finished tread grade cap used by the profile smoothing (task limit 10%).
TREAD_MAX_GRADE = 0.095

WATERDECK_POS = (-450.0, 6400.0)
WATERDECK_YAW = 0.0

WAVE3_OWNED_PREFIXES = (
    "LoopTrail_",
    "WaterDeck_",
    "Wave3Veg_",
    "LakeHouse2_InNew",
    "LakeHouse2_Rug",
    "LakeHouse2_HearthStone",
    "LakeHouse2_HearthIron",
    "LakeHouse2_EmberBed",
    "LakeHouse2_CornerPost",
    "LakeHouse2_PendantShade",
    "LakeHouse2_DeckGlow_",
    "LakeHouse2_DeckLight_",
    "LakeHouse2_LightReading",
    "LakeHouse2_ReadingLamp",
)

M3_LABELS = (
    "M3_Repair_LakeHouse2_Hearth",
    "M3_Dirt_LakeHouse2_Floor",
    "M3_Light_LakeHouse2_Switch",
)


def wave3_exact_rebuild_labels():
    """Wave 2 LakeHouse2 block placeholders replaced by Wave 3."""
    labels = {
        "LakeHouse2_InCabinet",
        "LakeHouse2_InCabinetTop",
        "LakeHouse2_InTable",
        "LakeHouse2_InSofaSeat",
        "LakeHouse2_InSofaBack",
        "LakeHouse2_PendantGlow",
        "LakeHouse2_PendantRod",
    }
    for li in range(4):
        labels.add(f"LakeHouse2_InTableLeg_{li}")
        labels.add(f"LakeHouse2_InChair_{li}")
    labels.update(M3_LABELS)
    return labels


_spec = importlib.util.spec_from_file_location(
    "generate_island_terrain",
    os.path.join(
        os.path.dirname(os.path.abspath(__file__)), "generate_island_terrain.py"
    ),
)
_terrain_mod = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_terrain_mod)
island_height = _terrain_mod.island_height


# ------------------------------------------------------------ pure helpers


def dist_to_polyline(x, y, pts):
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


def dist_to_segment(x, y, ax, ay, bx, by):
    vx, vy = bx - ax, by - ay
    len2 = vx * vx + vy * vy
    t = (
        0.0
        if len2 < 1e-6
        else max(0.0, min(1.0, ((x - ax) * vx + (y - ay) * vy) / len2))
    )
    return math.hypot(x - (ax + vx * t), y - (ay + vy * t))


def polyline_samples(pts, step):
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


def smoothed_profile(raw):
    """Grade-clamped finished tread profile from raw sampled heights.

    raw: list of (x, y, yaw, along, h_raw). Returns list of
    (x, y, yaw, along, h_raw, h_smooth, is_board). Adjacent finished
    tread slope is clamped to TREAD_MAX_GRADE by construction.
    """
    n = len(raw)
    sm = [r[4] for r in raw]
    for _ in range(2):
        prev = sm[:]
        for i in range(n):
            lo = prev[max(0, i - 1)]
            hi = prev[min(n - 1, i + 1)]
            sm[i] = 0.25 * lo + 0.5 * prev[i] + 0.25 * hi
    for _ in range(80):
        for i in range(1, n):
            d = max(
                1.0, math.hypot(raw[i][0] - raw[i - 1][0], raw[i][1] - raw[i - 1][1])
            )
            lim = TREAD_MAX_GRADE * d
            dz = sm[i] - sm[i - 1]
            if dz > lim:
                sm[i] = sm[i - 1] + lim
            elif dz < -lim:
                sm[i] = sm[i - 1] - lim
        for i in range(n - 2, -1, -1):
            d = max(
                1.0, math.hypot(raw[i + 1][0] - raw[i][0], raw[i + 1][1] - raw[i][1])
            )
            lim = TREAD_MAX_GRADE * d
            dz = sm[i] - sm[i + 1]
            if dz > lim:
                sm[i] = sm[i + 1] + lim
            elif dz < -lim:
                sm[i] = sm[i + 1] - lim
    out = []
    for i, r in enumerate(raw):
        board = r[4] < WATER_Z + 120.0 or abs(r[4] - sm[i]) > 28.0
        out.append((r[0], r[1], r[2], r[3], r[4], sm[i], board))
    return out


def trail_profile(pts):
    samples, total = polyline_samples(pts, TRAIL_SAMPLE_STEP)
    raw = [(x, y, yaw, along, island_height(x, y)) for x, y, yaw, along in samples]
    return smoothed_profile(raw), total


def profile_grades(profile):
    raw_g = 0.0
    fin_g = 0.0
    for a, b in zip(profile, profile[1:]):
        d = max(1.0, math.hypot(b[0] - a[0], b[1] - a[1]))
        raw_g = max(raw_g, abs(b[4] - a[4]) / d * 100.0)
        fin_g = max(fin_g, abs(b[5] - a[5]) / d * 100.0)
    return raw_g, fin_g


def expected_stone_indices():
    stones = []
    si = 0
    for pts in (NW_TRAIL_POINTS, EAST_TRAIL_POINTS):
        profile, _ = trail_profile(pts)
        for row in profile:
            if not row[6]:
                stones.append(si)
            si += 1
    board = []
    si = 0
    for pts in (NW_TRAIL_POINTS, EAST_TRAIL_POINTS):
        profile, _ = trail_profile(pts)
        for row in profile:
            if row[6]:
                board.append(si)
            si += 1
    return stones, board


def waterdeck_levels():
    """Pure WaterDeck geometry: deck top and per-pillar ground/depth."""
    dx, dy = WATERDECK_POS
    corners = [
        (dx - 210, dy - 140),
        (dx + 210, dy - 140),
        (dx - 210, dy + 140),
        (dx + 210, dy + 140),
    ]
    # Natural shore-hugging height: 45cm above the lowest corner ground
    # (and always well above the water plane), not a stilt platform.
    deck_z = max(min(island_height(x, y) for x, y in corners) + 45.0, WATER_Z + 120.0)
    pillars = []
    for px, py in corners + [(dx - 210, dy), (dx + 210, dy)]:
        g = island_height(px, py)
        pillars.append((px, py, g, deck_z - 18.0 - (g - 90.0)))
    return deck_z, pillars


def los_clearance(a, b, eye_extra=190.0):
    """Min clearance of terrain below the straight sight line a->b."""
    ax, ay = a
    bx, by = b
    dist = math.hypot(bx - ax, by - ay)
    steps = max(2, int(dist / 150.0))
    za = island_height(ax, ay) + eye_extra
    zb = island_height(bx, by) + eye_extra
    worst = 1e18
    for i in range(steps + 1):
        t = i / steps
        z_line = za + (zb - za) * t
        worst = min(
            worst, z_line - island_height(ax + (bx - ax) * t, ay + (by - ay) * t)
        )
    return worst


# ------------------------------------------------------------- editor init

editor = eas = world = None
MATS = {}
CUBE = CYLINDER = None
_FOLDER_FAILED = [False]

WARM_2700 = (255, 176, 96)
WARM_3000 = (255, 204, 148)
WARM_2100 = (255, 142, 68)

# Undelivered dim contract for the Wave 2 LakeHouse2 lights (label, intensity, color).
LIGHT_CONTRACT = (
    ("LakeHouse2_LightRect", 0.8, WARM_2700),
    ("LakeHouse2_LightPendant", 0.0, WARM_3000),
    ("LakeHouse2_LightFire", 1.5, WARM_2100),
    ("LakeHouse2_DeckLight_0", 0.0, WARM_2700),
    ("LakeHouse2_DeckLight_1", 0.0, WARM_2700),
    ("LakeHouse2_LightReading", 8.0, WARM_3000),
)

FURNITURE = {
    "sofa": "/Game/CC0Import/furniture/sofa_03/sofa_03_1k/StaticMeshes/sofa_03_1k.sofa_03_1k",
    "lounge": "/Game/CC0Import/furniture/mid_century_lounge_chair/mid_century_lounge_chair_1k/StaticMeshes/mid_century_lounge_chair_1k.mid_century_lounge_chair_1k",
    "coffee": "/Game/CC0Import/furniture/modern_coffee_table_01/modern_coffee_table_01_1k/StaticMeshes/modern_coffee_table_01_1k.modern_coffee_table_01_1k",
    "dchair": "/Game/CC0Import/furniture/dining_chair_02/dining_chair_02_1k/StaticMeshes/dining_chair_02_1k.dining_chair_02_1k",
    "logpile": "/Game/Modular_Rural_Cabin/Meshes/Props/Log_Pile_2.Log_Pile_2",
}


def log(msg):
    print(f"[Wave3] {msg}")
    if unreal is not None:
        unreal.log(f"[Wave3] {msg}")


def init_editor():
    global editor, eas, world, MATS, CUBE, CYLINDER
    if unreal is None:
        raise RuntimeError(
            "unreal module unavailable; expand_wave3_content must run in UE editor python"
        )
    editor = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem)
    if os.environ.get("LAKESIDE_INSPECT_COMMANDLET") == "1":
        if not unreal.get_editor_subsystem(unreal.LevelEditorSubsystem).load_level(
            TARGET
        ):
            raise RuntimeError("Cannot load " + TARGET)
    world = editor.get_editor_world()
    if not world or not world.get_path_name().startswith(TARGET + "."):
        raise RuntimeError("Expected Lakeside_Main. Open the correct map first.")
    eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    MATS = {
        "deck": load_mat_hard("/Game/Materials/M_Lodge_Deck.M_Lodge_Deck"),
        "wood_ext": load_mat_hard("/Game/Materials/M_Lodge_WoodExt.M_Lodge_WoodExt"),
        "dark_slat": load_mat_hard("/Game/Materials/M_Lodge_DarkSlat.M_Lodge_DarkSlat"),
        "stone": load_mat_hard("/Game/Materials/M_Lodge_Stone.M_Lodge_Stone"),
        "trail": load_mat_hard("/Game/Materials/M_TrailGravel.M_TrailGravel"),
        "lamp_glow": load_mat_hard("/Game/Materials/M_Lodge_LampGlow.M_Lodge_LampGlow"),
        "fire_glow": load_mat_hard("/Game/Materials/M_Lodge_FireGlow.M_Lodge_FireGlow"),
    }
    MATS["frosted"] = ensure_frosted_warm_mat()
    MATS["rug"] = ensure_rug_mat()
    CUBE = unreal.load_asset("/Engine/BasicShapes/Cube.Cube")
    CYLINDER = unreal.load_asset("/Engine/BasicShapes/Cylinder.Cylinder")
    if CUBE is None or CYLINDER is None:
        raise RuntimeError("Engine basic shapes unavailable")


def apply_folder(actor, label):
    if _FOLDER_FAILED[0]:
        return
    folder = None
    if label.startswith("LoopTrail_"):
        folder = "Wave3/LoopTrail"
    elif label.startswith("WaterDeck_"):
        folder = "Wave3/WaterDeck"
    elif label.startswith("Wave3Veg_"):
        folder = "Wave3/Wave3Veg"
    elif label.startswith(("LakeHouse2_", "M3_")):
        folder = "Wave3/LakeHouse2"
    if folder:
        try:
            actor.set_editor_property("folder_path", unreal.Name(folder))
        except Exception:
            _FOLDER_FAILED[0] = True


def find_actor(label):
    matches = [a for a in eas.get_all_level_actors() if a.get_actor_label() == label]
    if len(matches) > 1:
        raise RuntimeError(f"duplicate actors for label {label}: {len(matches)}")
    return matches[0] if matches else None


def load_mat_hard(path):
    mat = unreal.load_asset(path)
    if mat is None:
        raise RuntimeError(
            f"Required material missing: {path}; refusing silent fallback"
        )
    return mat


def _ensure_solid_mat(asset_name, path, color, rough, emissive=None):
    mat = unreal.load_asset(path)
    if mat is not None:
        return mat
    mel = unreal.MaterialEditingLibrary
    tools = unreal.AssetToolsHelpers.get_asset_tools()
    mat = tools.create_asset(
        asset_name, "/Game/Materials", unreal.Material, unreal.MaterialFactoryNew()
    )
    c_col = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant3Vector, -280, -140
    )
    c_col.set_editor_property(
        "constant", unreal.LinearColor(color[0], color[1], color[2], 1.0)
    )
    mel.connect_material_property(c_col, "", unreal.MaterialProperty.MP_BASE_COLOR)
    c_rgh = mel.create_material_expression(
        mat, unreal.MaterialExpressionConstant, -280, 20
    )
    c_rgh.set_editor_property("r", rough)
    mel.connect_material_property(c_rgh, "", unreal.MaterialProperty.MP_ROUGHNESS)
    if emissive is not None:
        c_em = mel.create_material_expression(
            mat, unreal.MaterialExpressionConstant3Vector, -280, 220
        )
        c_em.set_editor_property(
            "constant", unreal.LinearColor(emissive[0], emissive[1], emissive[2], 1.0)
        )
        mel.connect_material_property(
            c_em, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR
        )
    try:
        mel.recompile_material(mat)
    except Exception as exc:
        raise RuntimeError(f"material recompile failed for {path}: {exc}") from exc
    unreal.EditorAssetLibrary.save_asset(path)
    mat = unreal.load_asset(path)
    if mat is None:
        raise RuntimeError(f"Required material unavailable after creation: {path}")
    return mat


def ensure_frosted_warm_mat():
    return _ensure_solid_mat(
        "M_Shed_FrostedWarm",
        "/Game/Materials/M_Shed_FrostedWarm.M_Shed_FrostedWarm",
        (0.74, 0.57, 0.38),
        0.72,
        emissive=(0.20, 0.12, 0.05),
    )


def ensure_rug_mat():
    return _ensure_solid_mat(
        "M_Lodge_Rug",
        "/Game/Materials/M_Lodge_Rug.M_Lodge_Rug",
        (0.72, 0.66, 0.56),
        0.96,
    )


def _no_collision(comp):
    comp.set_collision_profile_name("NoCollision")
    comp.set_collision_enabled(unreal.CollisionEnabled.NO_COLLISION)
    comp.set_collision_response_to_all_channels(unreal.CollisionResponseType.ECR_IGNORE)


def spawn_box(
    label, cx, cy, z0, z1, sx, sy, mat, yaw=0.0, pitch=0.0, roll=0.0, collision=True
):
    actor = eas.spawn_actor_from_class(
        unreal.StaticMeshActor,
        unreal.Vector(cx, cy, 0.5 * (z0 + z1)),
        unreal.Rotator(roll=roll, pitch=pitch, yaw=yaw),
    )
    actor.set_actor_label(label)
    comp = actor.static_mesh_component
    comp.set_static_mesh(CUBE)
    comp.set_material(0, mat)
    actor.set_actor_scale3d(
        unreal.Vector(
            max(0.002, sx / 100.0),
            max(0.002, sy / 100.0),
            max(0.002, (z1 - z0) / 100.0),
        )
    )
    if not collision:
        _no_collision(comp)
    apply_folder(actor, label)
    return actor


def spawn_cyl(label, cx, cy, z0, z1, diam, mat, collision=True, yaw=0.0):
    actor = eas.spawn_actor_from_class(
        unreal.StaticMeshActor,
        unreal.Vector(cx, cy, 0.5 * (z0 + z1)),
        unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw),
    )
    actor.set_actor_label(label)
    comp = actor.static_mesh_component
    comp.set_static_mesh(CYLINDER)
    comp.set_material(0, mat)
    actor.set_actor_scale3d(
        unreal.Vector(diam / 100.0, diam / 100.0, max(0.002, (z1 - z0) / 100.0))
    )
    if not collision:
        _no_collision(comp)
    apply_folder(actor, label)
    return actor


def spawn_point_light(label, x, y, z, intensity, radius, color):
    actor = eas.spawn_actor_from_class(
        unreal.PointLight,
        unreal.Vector(x, y, z),
        unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0),
    )
    actor.set_actor_label(label)
    comp = actor.get_component_by_class(unreal.PointLightComponent)
    comp.set_editor_property("intensity", intensity)
    comp.set_editor_property("attenuation_radius", radius)
    comp.set_editor_property(
        "light_color", unreal.Color(r=color[0], g=color[1], b=color[2], a=255)
    )
    comp.set_editor_property("cast_shadows", False)
    apply_folder(actor, label)
    return actor


def set_light_contract():
    for label, intensity, color in LIGHT_CONTRACT:
        actor = find_actor(label)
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
        log(f"light contract {label} intensity={intensity} color={color}")


def spawn_mesh_grounded(label, mesh_path, x, y, floor_z, yaw, target_width):
    mesh = unreal.load_asset(mesh_path)
    if mesh is None:
        raise RuntimeError(f"Required furniture mesh missing: {mesh_path}")
    bb = mesh.get_bounding_box()
    width = max(10.0, bb.max.x - bb.min.x, bb.max.y - bb.min.y)
    s = target_width / width
    loc = unreal.Vector(x, y, floor_z - bb.min.z * s)
    actor = eas.spawn_actor_from_class(
        unreal.StaticMeshActor,
        loc,
        unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw),
    )
    actor.set_actor_label(label)
    actor.static_mesh_component.set_static_mesh(mesh)
    actor.set_actor_scale3d(unreal.Vector(s, s, s))
    apply_folder(actor, label)
    log(f"placed {label} scale={s:.3f} baseZ={loc.z:.1f} floorZ={floor_z:.1f}")
    return actor


def spawn_cpp_actor(class_path, label, loc, yaw, tag):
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
    apply_folder(actor, label)
    return actor


def make_ism_group(label, mesh_path, transforms, cast_shadow, collision):
    mesh = unreal.load_asset(mesh_path)
    if mesh is None:
        raise RuntimeError(f"Required vegetation mesh missing: {mesh_path}")
    if not transforms:
        raise RuntimeError(f"Vegetation group {label} produced no instances")
    actor = eas.spawn_actor_from_class(
        unreal.Actor,
        unreal.Vector(0.0, 0.0, 0.0),
        unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0),
    )
    actor.set_actor_label(label)
    ism = unreal.ActorToolset.add_component(
        actor, unreal.InstancedStaticMeshComponent, "ISM"
    )
    ism.set_static_mesh(mesh)
    ism.set_editor_property("cast_shadow", cast_shadow)
    ism.set_collision_enabled(
        unreal.CollisionEnabled.QUERY_AND_PHYSICS
        if collision
        else unreal.CollisionEnabled.NO_COLLISION
    )
    for t in transforms:
        ism.add_instance(t, True)
    apply_folder(actor, label)
    return len(transforms)


# ---------------------------------------------------------------- LakeHouse2


def house_levels():
    hx, hy = HOUSE_POS
    samples = [
        island_height(hx + dx, hy + dy)
        for dx, dy in ((-300, -410), (300, -410), (-300, 410), (300, 410), (0, 0))
    ]
    floor_z = max(samples) + 24.0
    log(
        f"house samples min={min(samples):.1f} max={max(samples):.1f} floor={floor_z:.1f}"
    )
    return floor_z


def build_lakehouse2_upgrade():
    hx, hy = HOUSE_POS
    floor_z = house_levels()
    chim_x, chim_y = hx + 180.0, hy + 200.0

    # Corner closures: seal the pocket between chimney, east wall and north
    # wall, plus both jambs of the east window glass (2-4cm slit gaps).
    # The NE block fills the full corner pocket to both outer wall faces
    # and up to the ceiling line (the see-through slit at the junction).
    spawn_box(
        "LakeHouse2_CornerPost_NE",
        hx + 285.5,
        hy + 350.5,
        floor_z,
        floor_z + 358.0,
        35.0,
        125.0,
        MATS["wood_ext"],
    )
    for jamb_y in (hy + 110.0, hy - 88.0):
        spawn_box(
            "LakeHouse2_CornerPost_WinN"
            if jamb_y > hy
            else "LakeHouse2_CornerPost_WinS",
            hx + 290.0,
            jamb_y,
            floor_z + 145.0,
            floor_z + 250.0,
            26.0,
            16.0,
            MATS["wood_ext"],
        )

    # Fill the dead pockets east and north of the chimney stack (trench
    # between chimney east face and east wall, alcove between chimney
    # north face and north wall). The east window glass stays a normal
    # pane between the WinN/WinS jambs; only the pocket behind the
    # chimney is sealed solid.
    spawn_box(
        "LakeHouse2_CornerPost_EastPocket",
        hx + 282.5,
        hy + 200.0,
        floor_z,
        floor_z + 358.0,
        41.0,
        184.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "LakeHouse2_CornerPost_NorthPocket",
        hx + 171.5,
        hy + 350.5,
        floor_z,
        floor_z + 358.0,
        263.0,
        125.0,
        MATS["wood_ext"],
    )

    # Rug, credenza and dining table (new hard dressing).
    spawn_box(
        "LakeHouse2_Rug",
        hx - 70.0,
        hy + 190.0,
        floor_z,
        floor_z + 3.0,
        310.0,
        250.0,
        MATS["rug"],
    )
    spawn_box(
        "LakeHouse2_InNewCredenza",
        hx + 228.0,
        hy - 180.0,
        floor_z,
        floor_z + 58.0,
        84.0,
        320.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "LakeHouse2_InNewCredenzaTop",
        hx + 224.0,
        hy - 180.0,
        floor_z + 58.0,
        floor_z + 66.0,
        98.0,
        338.0,
        MATS["dark_slat"],
    )
    spawn_box(
        "LakeHouse2_InNewDiningTop",
        hx - 20.0,
        hy - 60.0,
        floor_z + 70.0,
        floor_z + 78.0,
        280.0,
        118.0,
        MATS["wood_ext"],
    )
    for li, (lx, ly) in enumerate(
        (
            (hx - 135.0, hy - 105.0),
            (hx + 95.0, hy - 105.0),
            (hx - 135.0, hy - 15.0),
            (hx + 95.0, hy - 15.0),
        )
    ):
        spawn_box(
            f"LakeHouse2_InNewDiningLeg_{li}",
            lx,
            ly,
            floor_z,
            floor_z + 70.0,
            14.0,
            14.0,
            MATS["dark_slat"],
        )

    # Hearth: stone cheeks, iron firebox front, low ember bed.
    for hi, hy_off in enumerate((-80.0, 80.0)):
        spawn_box(
            f"LakeHouse2_HearthStone_{hi}",
            chim_x - 116.0,
            chim_y + hy_off,
            floor_z,
            floor_z + 132.0,
            26.0,
            34.0,
            MATS["stone"],
        )
    spawn_box(
        "LakeHouse2_HearthIron",
        chim_x - 124.0,
        chim_y,
        floor_z + 6.0,
        floor_z + 104.0,
        8.0,
        126.0,
        MATS["dark_slat"],
    )
    spawn_box(
        "LakeHouse2_EmberBed",
        chim_x - 110.0,
        chim_y,
        floor_z + 4.0,
        floor_z + 15.0,
        18.0,
        80.0,
        MATS["fire_glow"],
        collision=False,
    )

    # Real grounded furniture (bounding-box sampled onto floor_z).
    spawn_mesh_grounded(
        "LakeHouse2_InNewSofa",
        FURNITURE["sofa"],
        hx - 140.0,
        hy + 235.0,
        floor_z + 3.0,
        180.0,
        220.0,
    )
    spawn_mesh_grounded(
        "LakeHouse2_InNewLounge",
        FURNITURE["lounge"],
        hx + 60.0,
        hy + 140.0,
        floor_z + 3.0,
        200.0,
        88.0,
    )
    spawn_mesh_grounded(
        "LakeHouse2_InNewCoffeeTable",
        FURNITURE["coffee"],
        hx - 55.0,
        hy + 200.0,
        floor_z + 3.0,
        0.0,
        115.0,
    )
    spawn_mesh_grounded(
        "LakeHouse2_InNewLogPile",
        FURNITURE["logpile"],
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
        spawn_mesh_grounded(
            f"LakeHouse2_InNewDiningChair_{ci}",
            FURNITURE["dchair"],
            cxm,
            cym,
            floor_z,
            cyaw,
            56.0,
        )

    # Pendant shade replaces the old glow block (low emissive frosted shell).
    spawn_cyl(
        "LakeHouse2_InNewPendantRod",
        hx - 20.0,
        hy - 60.0,
        floor_z + 244.0,
        floor_z + 322.0,
        5.0,
        MATS["dark_slat"],
        collision=False,
    )
    spawn_cyl(
        "LakeHouse2_PendantShade",
        hx - 20.0,
        hy - 60.0,
        floor_z + 226.0,
        floor_z + 246.0,
        46.0,
        MATS["frosted"],
        collision=False,
    )

    # Reading corner shell for the switch-controlled light.
    spawn_cyl(
        "LakeHouse2_ReadingLampPole",
        hx + 208.0,
        hy - 288.0,
        floor_z,
        floor_z + 148.0,
        10.0,
        MATS["dark_slat"],
    )
    spawn_cyl(
        "LakeHouse2_ReadingLampShade",
        hx + 208.0,
        hy - 288.0,
        floor_z + 140.0,
        floor_z + 162.0,
        34.0,
        MATS["frosted"],
        collision=False,
    )
    reading_light = spawn_point_light(
        "LakeHouse2_LightReading",
        hx + 192.0,
        hy - 272.0,
        floor_z + 152.0,
        8.0,
        720.0,
        WARM_3000,
    )

    # Terrace deck lights on the west posts plus low emissive shells.
    for di, py in enumerate((hy - 380.0, hy + 380.0)):
        spawn_box(
            f"LakeHouse2_DeckGlow_{di}",
            hx - 556.0,
            py,
            floor_z + 226.0,
            floor_z + 248.0,
            16.0,
            16.0,
            MATS["frosted"],
            collision=False,
        )
        spawn_point_light(
            f"LakeHouse2_DeckLight_{di}",
            hx - 566.0,
            py,
            floor_z + 237.0,
            0.0,
            900.0,
            WARM_2700,
        )

    # Three real C++ interactables for commission lakehouse2_warm_lights.
    spawn_cpp_actor(
        "/Script/LakesideCottageUE.LakesideRepairSpotActor",
        "M3_Repair_LakeHouse2_Hearth",
        unreal.Vector(chim_x - 175.0, chim_y, floor_z + 42.0),
        180.0,
        "M3_Repair_LakeHouse2",
    )
    spawn_cpp_actor(
        "/Script/LakesideCottageUE.LakesideDirtActor",
        "M3_Dirt_LakeHouse2_Floor",
        unreal.Vector(hx - 70.0, hy + 60.0, floor_z + 8.0),
        0.0,
        "M3_Dirt_LakeHouse2",
    )
    switch = spawn_cpp_actor(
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
    set_light_contract()
    log(f"LakeHouse2 upgrade built floor={floor_z:.1f}")
    return floor_z


# ------------------------------------------------------------------ LoopTrail


def build_loop_trail():
    rng = random.Random(20261228)
    si = 0
    lamp_every = 850.0
    next_lamp_at = 420.0
    lamp_side = 1.0
    total_along = 0.0
    stats = []
    for pts in (NW_TRAIL_POINTS, EAST_TRAIL_POINTS):
        profile, seg_total = trail_profile(pts)
        raw_g, fin_g = profile_grades(profile)
        boards = [r for r in profile if r[6]]
        min_raw = min(r[4] for r in profile)
        stats.append((len(profile), seg_total, raw_g, fin_g, min_raw, len(boards)))
        log(
            f"trail seg start={pts[0]} samples={len(profile)} length={seg_total:.0f} "
            f"rawGrade={raw_g:.2f}% finishedGrade={fin_g:.2f}% minRawH={min_raw:.1f} "
            f"minClearance={min_raw - WATER_Z:.1f} boardSamples={len(boards)}"
        )
        for x, y, yaw, along, h_raw, h_sm, is_board in profile:
            along_global = total_along + along
            na_x, na_y = -math.sin(math.radians(yaw)), math.cos(math.radians(yaw))
            if is_board:
                deck_len = 205.0
                spawn_box(
                    f"LoopTrail_Board_{si}",
                    x,
                    y,
                    h_sm - 14.0,
                    h_sm,
                    deck_len,
                    150.0,
                    MATS["deck"],
                    yaw=yaw,
                )
                for pi, side in enumerate((-62.0, 62.0)):
                    px, py = x + na_x * side, y + na_y * side
                    pg = island_height(px, py)
                    spawn_cyl(
                        f"LoopTrail_BoardPillar_{si}_{pi}",
                        px,
                        py,
                        pg - 90.0,
                        h_sm - 12.0,
                        16.0,
                        MATS["dark_slat"],
                    )
            else:
                lat = 25.0 if si % 2 == 0 else -25.0
                spawn_box(
                    f"LoopTrail_Gravel_{si}",
                    x + na_x * lat,
                    y + na_y * lat,
                    h_sm - 14.0,
                    h_sm - 3.0,
                    135.0,
                    105.0,
                    MATS["trail"],
                    yaw=yaw + rng.uniform(-4.0, 4.0),
                    collision=False,
                )
                spawn_box(
                    f"LoopTrail_Stone_{si}",
                    x + na_x * lat,
                    y + na_y * lat,
                    min(h_raw, h_sm) - 10.0,
                    h_sm + 4.0,
                    98.0,
                    72.0,
                    MATS["stone"],
                    yaw=yaw + rng.uniform(-4.0, 4.0),
                )
            if along_global >= next_lamp_at:
                lx, ly = x + na_x * 155.0 * lamp_side, y + na_y * 155.0 * lamp_side
                lh = island_height(lx, ly)
                top = max(lh, h_sm)
                spawn_cyl(
                    f"LoopTrail_LampPost_{si}",
                    lx,
                    ly,
                    lh - 6.0,
                    top + 78.0,
                    11.0,
                    MATS["dark_slat"],
                )
                spawn_box(
                    f"LoopTrail_LampGlow_{si}",
                    lx,
                    ly,
                    top + 78.0,
                    top + 98.0,
                    18.0,
                    18.0,
                    MATS["frosted"],
                    collision=False,
                )
                spawn_point_light(
                    f"LoopTrail_LampLight_{si}",
                    lx,
                    ly,
                    top + 102.0,
                    4.5,
                    620.0,
                    WARM_2700,
                )
                lamp_side *= -1.0
                next_lamp_at += lamp_every
            si += 1
        total_along += seg_total
    return stats


# ------------------------------------------------------------------ WaterDeck


def build_water_deck():
    dx, dy = WATERDECK_POS
    deck_z, pillars = waterdeck_levels()
    spawn_box(
        "WaterDeck_Platform",
        dx,
        dy,
        deck_z - 18.0,
        deck_z,
        500.0,
        360.0,
        MATS["deck"],
        yaw=WATERDECK_YAW,
    )
    for pi, (px, py, g, depth) in enumerate(pillars):
        spawn_cyl(
            f"WaterDeck_Pillar_{pi}",
            px,
            py,
            g - 90.0,
            deck_z - 16.0,
            22.0,
            MATS["dark_slat"],
        )
        log(
            f"WaterDeck pillar {pi} at ({px:.0f},{py:.0f}) ground={g:.1f} buried={depth:.0f}cm"
        )
    # Edge beams under the platform.
    spawn_box(
        "WaterDeck_BeamS",
        dx,
        dy - 150.0,
        deck_z - 34.0,
        deck_z - 18.0,
        460.0,
        18.0,
        MATS["wood_ext"],
        yaw=WATERDECK_YAW,
    )
    spawn_box(
        "WaterDeck_BeamN",
        dx,
        dy + 150.0,
        deck_z - 34.0,
        deck_z - 18.0,
        460.0,
        18.0,
        MATS["wood_ext"],
        yaw=WATERDECK_YAW,
    )
    # East steps down to the shore ground, tying the deck into the loop trail.
    for si, top_off in enumerate((-12.0, -24.0, -36.0)):
        sx_c = dx + 250.0 + 20.0 + 40.0 * si
        sg = island_height(sx_c, dy)
        spawn_box(
            f"WaterDeck_Step_{si}",
            sx_c,
            dy,
            sg - 12.0,
            deck_z + top_off,
            40.0,
            140.0,
            MATS["deck"],
            yaw=WATERDECK_YAW,
        )
        log(f"WaterDeck step {si} top={deck_z + top_off:.1f} ground={sg:.1f}")
    # Log bench facing the lake (west side open, rails on north/south edges).
    spawn_box(
        "WaterDeck_Bench",
        dx - 185.0,
        dy,
        deck_z + 38.0,
        deck_z + 52.0,
        42.0,
        240.0,
        MATS["wood_ext"],
    )
    for bi, by in enumerate((dy - 85.0, dy + 85.0)):
        spawn_cyl(
            f"WaterDeck_BenchLeg_{bi}",
            dx - 185.0,
            by,
            deck_z,
            deck_z + 38.0,
            30.0,
            MATS["dark_slat"],
        )
    for ri, ry in enumerate((dy - 168.0, dy + 168.0)):
        spawn_box(
            f"WaterDeck_Rail_{ri}",
            dx,
            ry,
            deck_z + 58.0,
            deck_z + 70.0,
            500.0,
            10.0,
            MATS["wood_ext"],
        )
        for pi, px in enumerate((dx - 230.0, dx, dx + 230.0)):
            spawn_box(
                f"WaterDeck_RailPost_{ri}_{pi}",
                px,
                ry,
                deck_z,
                deck_z + 70.0,
                12.0,
                12.0,
                MATS["dark_slat"],
            )
    # Low warm lamp at the north-west corner.
    lg = island_height(dx - 225.0, dy + 150.0)
    spawn_cyl(
        "WaterDeck_LampPost",
        dx - 225.0,
        dy + 150.0,
        deck_z,
        deck_z + 92.0,
        11.0,
        MATS["dark_slat"],
    )
    spawn_box(
        "WaterDeck_LampGlow",
        dx - 225.0,
        dy + 150.0,
        deck_z + 92.0,
        deck_z + 112.0,
        18.0,
        18.0,
        MATS["frosted"],
        collision=False,
    )
    spawn_point_light(
        "WaterDeck_Lamp", dx - 225.0, dy + 150.0, deck_z + 118.0, 4.0, 560.0, WARM_2700
    )
    log(
        f"WaterDeck built pos=({dx:.0f},{dy:.0f}) deckZ={deck_z:.1f} lampGroundIgnored={lg:.1f}"
    )
    return deck_z


# ------------------------------------------------------------------ Wave3Veg


def veg_rejected(x, y, high):
    h = island_height(x, y)
    if h <= WATER_Z + 35.0 or h > 950.0:
        return True
    for pts in (NW_TRAIL_POINTS, EAST_TRAIL_POINTS, NORTH_TRAIL_POINTS):
        if dist_to_polyline(x, y, pts) < 180.0:
            return True
    if math.hypot(x - WATERDECK_POS[0], y - WATERDECK_POS[1]) < 360.0:
        return True
    hx, hy = HOUSE_POS
    if hx - 1050.0 < x < hx + 500.0 and hy - 620.0 < y < hy + 620.0:
        return True
    if math.hypot(x - SHED_POS[0], y - SHED_POS[1]) < 500.0:
        return True
    if math.hypot(x - REST_TERRACE_POS[0], y - REST_TERRACE_POS[1]) < 340.0:
        return True
    if high:
        dx, dy = WATERDECK_POS
        if dist_to_segment(x, y, dx, dy, LODGE_POS[0], LODGE_POS[1]) < 300.0:
            return True
        if dist_to_segment(x, y, dx, dy, hx, hy) < 300.0:
            return True
    return False


def build_wave3_veg():
    rng = random.Random(20261229)
    groups = {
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
    total = 0
    for label, (path, target_w, high, collision, target_n) in groups.items():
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
                x = rng.uniform(-4500.0, -800.0)
                y = rng.uniform(4800.0, 8000.0)
            else:
                x = rng.uniform(-2700.0, 1150.0)
                y = rng.uniform(5550.0, 7550.0)
            h = island_height(x, y)
            if label == "Wave3Veg_Reed" and not (
                WATER_Z - 30.0 <= h <= WATER_Z + 110.0
            ):
                continue
            if label == "Wave3Veg_Pine" and h < WATER_Z + 220.0:
                continue
            if veg_rejected(x, y, high):
                continue
            s = max(0.45, min(3.0, target_w / width * rng.uniform(0.75, 1.3)))
            loc = unreal.Vector(x, y, h - bb.min.z * s - 5.0)
            transforms.append(
                unreal.Transform(
                    loc,
                    unreal.Rotator(roll=0.0, pitch=0.0, yaw=rng.uniform(0.0, 360.0)),
                    unreal.Vector(s, s, s),
                )
            )
        n = make_ism_group(
            label, path, transforms, cast_shadow=high, collision=collision
        )
        total += n
        log(f"veg {label}: {n} instances attempts={attempts}")
    log(f"veg total instances={total}")
    return total


# ----------------------------------------------------------------------- main


def wave3_counts():
    labels = [a.get_actor_label() for a in eas.get_all_level_actors()]
    veg_instances = 0
    for actor in eas.get_all_level_actors():
        if actor.get_actor_label().startswith("Wave3Veg_"):
            for comp in actor.get_components_by_class(
                unreal.InstancedStaticMeshComponent
            ):
                veg_instances += comp.get_instance_count()
    counts = {
        "loopStones": sum(1 for l in labels if l.startswith("LoopTrail_Stone_")),
        "loopBoards": sum(1 for l in labels if l.startswith("LoopTrail_Board_")),
        "loopLamps": sum(1 for l in labels if l.startswith("LoopTrail_LampLight_")),
        "waterDeck": sum(1 for l in labels if l.startswith("WaterDeck_")),
        "vegActors": sum(1 for l in labels if l.startswith("Wave3Veg_")),
        "vegInstances": veg_instances,
        "m3": sum(1 for l in labels if l.startswith("M3_")),
        "total": len(labels),
    }
    log("WAVE3_COUNTS " + " ".join(f"{k}={v}" for k, v in counts.items()))
    return counts


def expected_lamp_count():
    """LoopTrail lamp placements implied by the trail profile walk."""
    total = 0.0
    nxt = 420.0
    count = 0
    for pts in (NW_TRAIL_POINTS, EAST_TRAIL_POINTS):
        profile, seg_total = trail_profile(pts)
        for row in profile:
            if total + row[3] >= nxt:
                count += 1
                nxt += 850.0
        total += seg_total
    return count


def anchors_present(labels):
    stones, boards = expected_stone_indices()
    required = set(M3_LABELS) | {
        "LakeHouse2_LightRect",
        "LakeHouse2_LightPendant",
        "LakeHouse2_LightFire",
        "LakeHouse2_DeckLight_0",
        "LakeHouse2_DeckLight_1",
        "LakeHouse2_LightReading",
        "LakeHouse2_PendantShade",
        "LakeHouse2_DeckGlow_0",
        "LakeHouse2_DeckGlow_1",
        "LakeHouse2_CornerPost_NE",
        "LakeHouse2_CornerPost_WinN",
        "LakeHouse2_CornerPost_WinS",
        "LakeHouse2_CornerPost_EastPocket",
        "LakeHouse2_CornerPost_NorthPocket",
        "LakeHouse2_Rug",
        "LakeHouse2_InNewCredenza",
        "LakeHouse2_InNewCredenzaTop",
        "LakeHouse2_InNewDiningTop",
        "LakeHouse2_InNewDiningLeg_0",
        "LakeHouse2_InNewDiningLeg_1",
        "LakeHouse2_InNewDiningLeg_2",
        "LakeHouse2_InNewDiningLeg_3",
        "LakeHouse2_HearthStone_0",
        "LakeHouse2_HearthStone_1",
        "LakeHouse2_HearthIron",
        "LakeHouse2_EmberBed",
        "LakeHouse2_InNewSofa",
        "LakeHouse2_InNewLounge",
        "LakeHouse2_InNewCoffeeTable",
        "LakeHouse2_InNewLogPile",
        "LakeHouse2_InNewDiningChair_0",
        "LakeHouse2_InNewDiningChair_1",
        "LakeHouse2_InNewDiningChair_2",
        "LakeHouse2_InNewDiningChair_3",
        "LakeHouse2_ReadingLampShade",
        "LakeHouse2_ReadingLampPole",
        "WaterDeck_Platform",
        "WaterDeck_Bench",
        "WaterDeck_Lamp",
        "Wave3Veg_Reed",
        "Wave3Veg_MossRock",
        "Wave3Veg_FallenLog",
        "Wave3Veg_Pine",
        "Wave3Veg_Grass",
        "Wave3Veg_Bush",
    }
    if stones:
        required.add(f"LoopTrail_Stone_{stones[0]}")
        required.add(f"LoopTrail_Stone_{stones[-1]}")
    if not required.issubset(labels):
        return False
    # A deck built to an older parametric height/position must rebuild.
    deck = find_actor("WaterDeck_Platform")
    if deck is None:
        return False
    deck_z, _pillars = waterdeck_levels()
    _origin, extent = deck.get_actor_bounds(False)
    if abs((_origin.z + extent.z) - deck_z) > 2.0:
        return False
    # The NE corner block must fill the pocket to both outer wall faces
    # (older smaller posts left see-through slivers at the junction).
    ne_post = find_actor("LakeHouse2_CornerPost_NE")
    if ne_post is None:
        return False
    _o2, _e2 = ne_post.get_actor_bounds(False)
    if abs((_o2.x - _e2.x) - (HOUSE_POS[0] + 268.0)) > 2.0:
        return False
    if abs((_o2.y + _e2.y) - (HOUSE_POS[1] + 413.0)) > 2.0:
        return False
    # Legacy east-window wood panel must be gone: the pane stays glass
    # between the jambs, sealed behind the chimney pocket instead.
    if "LakeHouse2_CornerPost_WinPanel" in labels:
        return False
    # No legacy EastLiner panels may remain (misplaced wider liners were
    # withdrawn; only the precise corner block seals the junction).
    if any(l.startswith("LakeHouse2_CornerPost_EastLiner") for l in labels):
        return False
    # The Wave2 slat screen is gone entirely (it pierced the dining table
    # run and blocked the interior view): no InSlat actors may remain.
    if any(l.startswith("LakeHouse2_InSlat_") for l in labels):
        return False
    # Boardwalk decks, trail lamps and vegetation instance totals.
    board_count = sum(
        1
        for l in labels
        if l.startswith("LoopTrail_Board_")
        and not l.startswith("LoopTrail_BoardPillar_")
    )
    if board_count != len(boards):
        return False
    lamp_count = sum(1 for l in labels if l.startswith("LoopTrail_LampLight_"))
    if lamp_count != expected_lamp_count():
        return False
    veg_instances = 0
    for actor in eas.get_all_level_actors():
        if actor.get_actor_label().startswith("Wave3Veg_"):
            for comp in actor.get_components_by_class(
                unreal.InstancedStaticMeshComponent
            ):
                veg_instances += comp.get_instance_count()
    return veg_instances == 480


def remove_interior_slats():
    """Delete the Wave2 slat screen: it pierced the dining table run and
    blocked the interior sightline. Nothing respawns in its place. Also
    clears any legacy misplaced EastLiner panels from earlier builds."""
    removed = 0
    for actor in list(eas.get_all_level_actors()):
        lbl = actor.get_actor_label()
        if lbl.startswith("LakeHouse2_InSlat_") or lbl.startswith(
            "LakeHouse2_CornerPost_EastLiner"
        ):
            eas.destroy_actor(actor)
            removed += 1
    log(f"removed interior slat screen: removed={removed}")


def main():
    init_editor()
    labels = {a.get_actor_label() for a in eas.get_all_level_actors()}
    changed = False
    if anchors_present(labels):
        log("wave3 anchor set already present; re-asserting light contract only")
        set_light_contract()
    else:
        exact = wave3_exact_rebuild_labels()
        removed = 0
        for actor in list(eas.get_all_level_actors()):
            lbl = actor.get_actor_label()
            if lbl.startswith(WAVE3_OWNED_PREFIXES) or lbl in exact:
                eas.destroy_actor(actor)
                removed += 1
        log(f"removed {removed} partial wave3/placeholder actors before rebuild")
        build_lakehouse2_upgrade()
        build_loop_trail()
        build_water_deck()
        build_wave3_veg()
        remove_interior_slats()
        changed = True
    counts = wave3_counts()
    stones, boards = expected_stone_indices()
    log(
        f"expected stones={len(stones)} first={stones[0] if stones else -1} last={stones[-1] if stones else -1} boards={len(boards)}"
    )
    if changed:
        assert unreal.EditorLoadingAndSavingUtils.save_map(world, TARGET), (
            "save_map failed"
        )
        print("WAVE3_EXPANDED saved")
    else:
        print("WAVE3_ALREADY_PRESENT nothing_to_save")


if __name__ == "__main__":
    main()
