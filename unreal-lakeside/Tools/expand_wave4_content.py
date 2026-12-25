"""Wave 4 Turbo content for Lakeside_Main (2026-12-25, idempotent).

1. WestStudio: a lakeside painter studio on the west-shore terrace at
   (-7000, -2350), yaw 56.6 facing the inner lake. Natural stone plinth
   buried below the lowest sampled corner, dark slat timber walls, narrow
   frame floor-to-ceiling glass with a roofed timber terrace, deep eave
   roof, stone hearth with iron firebox. Three real C++ actors are placed:
   M3_Repair_WestStudio_Hearth (ALakesideRepairSpotActor),
   M3_Dirt_WestStudio_Floor (ALakesideDirtActor) and
   M3_Light_WestStudio_Desk (ALakesideLightActor controlling the new
   WestStudio_LightReading). Layered warm lights follow the Wave 3
   contract: the guard light burns faint before delivery, delivery turns
   the rect wash, pendant, hearth and deck lights fully warm in C++
   (ApplyWestStudioLightingState).
2. WestTrail: west-shore spur. Inbound from the Reveal fork (-5600,-4800)
   to the studio back steps, then outbound north-west along the high west
   shore to the WestOverlook platform. Grade-clamped smoothing of the
   sampled terrain like the Wave 3 loop; low or cut/filled stretches use
   boardwalk decks on buried pillars.
3. WestOverlook: raised timber viewing platform at (-8500,-200) with
   sampled-and-buried pillars, rails with a back entrance gap, bench and
   a low warm lamp. Faces east/north-east over the inner lake.
4. Wave4Veg: directed ISM pines, bushes, grass, moss rocks, fallen logs
   and reeds on the west shore, kept off the spur trail, studio doorway,
   glass sightlines and both overlook view wedges.

Every ground contact samples generate_island_terrain.island_height().
A rerun that finds the full Wave 4 anchor set only re-asserts the light
contract values and leaves the .umap untouched. build_lodge_and_forest.py
carries the identical parametric build (see build_wave4_content there,
which delegates to this module's builders).

The trail constants and the pure profile helpers are importable in plain
Python (no unreal) so the terrain grades can be verified offline.

Run headless (no editor open):
    $env:LAKESIDE_INSPECT_COMMANDLET='1'
    & 'D:\\ue5.9\\UE_5.9\\Engine\\Binaries\\Win64\\UnrealEditor-Cmd.exe' `
        'D:\\Lakeside-Cottage\\unreal-lakeside\\LakesideCottageUE.uproject' `
        -run=pythonscript `
        -script='D:\\Lakeside-Cottage\\unreal-lakeside\\Tools\\expand_wave4_content.py' `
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
LAKE_CENTER = (-4200.0, 1900.0)
LODGE_POS = (0.0, 0.0)
REVEAL_POS = (-5600.0, -4800.0)

STUDIO_POS = (-7000.0, -2350.0)
STUDIO_YAW = 56.6
STUDIO_HALF_X = 350.0
STUDIO_HALF_Y = 450.0

OVERLOOK_POS = (-8500.0, -200.0)
OVERLOOK_YAW = 56.6
OVERLOOK_HALF_X = 230.0
OVERLOOK_HALF_Y = 280.0

# West spur: Reveal fork inbound to the studio back steps (local -X door
# steps base at world (-7378, -2651)), then outbound along the west shore.
WEST_IN_POINTS = [
    (-5600.0, -4800.0),
    (-6200.0, -5200.0),
    (-7000.0, -4800.0),
    (-7800.0, -4200.0),
    (-8200.0, -3400.0),
    (-8000.0, -2800.0),
    (-7378.0, -2651.0),
]
WEST_OUT_POINTS = [
    (-7378.0, -2651.0),
    (-7500.0, -2150.0),
    (-7750.0, -1600.0),
    (-8000.0, -1100.0),
    (-8300.0, -600.0),
    (-8500.0, -200.0),
]
TRAIL_SAMPLE_STEP = 150.0
TREAD_MAX_GRADE = 0.095

WAVE4_OWNED_PREFIXES = (
    "WestStudio_",
    "WestTrail_",
    "WestOverlook_",
    "Wave4Veg_",
)

M3_LABELS = (
    "M3_Repair_WestStudio_Hearth",
    "M3_Dirt_WestStudio_Floor",
    "M3_Light_WestStudio_Desk",
)

VEG_TARGETS = {
    "Wave4Veg_Reed": 64,
    "Wave4Veg_Grass": 216,
    "Wave4Veg_MossRock": 40,
    "Wave4Veg_FallenLog": 12,
    "Wave4Veg_Bush": 56,
    "Wave4Veg_Pine": 28,
}
VEG_TOTAL = sum(VEG_TARGETS.values())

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
    """Grade-clamped finished tread profile from raw sampled heights."""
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
    for pts in (WEST_IN_POINTS, WEST_OUT_POINTS):
        profile, _ = trail_profile(pts)
        for row in profile:
            if not row[6]:
                stones.append(si)
            si += 1
    board = []
    si = 0
    for pts in (WEST_IN_POINTS, WEST_OUT_POINTS):
        profile, _ = trail_profile(pts)
        for row in profile:
            if row[6]:
                board.append(si)
            si += 1
    return stones, board


def expected_lamp_count():
    total = 0.0
    nxt = 420.0
    count = 0
    for pts in (WEST_IN_POINTS, WEST_OUT_POINTS):
        profile, seg_total = trail_profile(pts)
        for row in profile:
            if total + row[3] >= nxt:
                count += 1
                nxt += 850.0
        total += seg_total
    return count


def rot_point(cx, cy, yaw_deg, lx, ly):
    a = math.radians(yaw_deg)
    return (
        cx + lx * math.cos(a) - ly * math.sin(a),
        cy + lx * math.sin(a) + ly * math.cos(a),
    )


def studio_levels():
    """Pure WestStudio geometry: floor levels from rotated footprint samples."""
    sx, sy = STUDIO_POS
    corners = [
        rot_point(sx, sy, STUDIO_YAW, dx, dy)
        for dx, dy in (
            (STUDIO_HALF_X, STUDIO_HALF_Y),
            (STUDIO_HALF_X, -STUDIO_HALF_Y),
            (-STUDIO_HALF_X, STUDIO_HALF_Y),
            (-STUDIO_HALF_X, -STUDIO_HALF_Y),
        )
    ]
    samples = [island_height(x, y) for x, y in corners] + [island_height(sx, sy)]
    floor_z = max(samples) + 24.0
    base_z = min(samples) - 190.0
    return floor_z, base_z, samples


def overlook_levels():
    ox, oy = OVERLOOK_POS
    corners = [
        rot_point(ox, oy, OVERLOOK_YAW, dx, dy)
        for dx, dy in (
            (OVERLOOK_HALF_X, OVERLOOK_HALF_Y),
            (OVERLOOK_HALF_X, -OVERLOOK_HALF_Y),
            (-OVERLOOK_HALF_X, OVERLOOK_HALF_Y),
            (-OVERLOOK_HALF_X, -OVERLOOK_HALF_Y),
        )
    ]
    deck_z = max(island_height(x, y) for x, y in corners) + 45.0
    pillars = []
    for px, py in corners + [
        rot_point(ox, oy, OVERLOOK_YAW, 0.0, OVERLOOK_HALF_Y),
        rot_point(ox, oy, OVERLOOK_YAW, 0.0, -OVERLOOK_HALF_Y),
    ]:
        g = island_height(px, py)
        pillars.append((px, py, g, deck_z - 16.0 - (g - 90.0)))
    return deck_z, pillars


# ------------------------------------------------------------- editor init

editor = eas = world = None
MATS = {}
CUBE = CYLINDER = None
_FOLDER_FAILED = [False]

WARM_2700 = (255, 176, 96)
WARM_3000 = (255, 204, 148)
WARM_2100 = (255, 142, 68)

# Undelivered dim contract for the WestStudio lights (label, intensity, color).
LIGHT_CONTRACT = (
    ("WestStudio_GuardLight", 2.0, WARM_2700),
    ("WestStudio_LightRect", 0.8, WARM_2700),
    ("WestStudio_LightPendant", 0.0, WARM_3000),
    ("WestStudio_LightFire", 1.5, WARM_2100),
    ("WestStudio_DeckLight_0", 0.0, WARM_2700),
    ("WestStudio_DeckLight_1", 0.0, WARM_2700),
    ("WestStudio_LightReading", 8.0, WARM_3000),
)

FURNITURE = {
    "sofa": "/Game/CC0Import/furniture/sofa_03/sofa_03_1k/StaticMeshes/sofa_03_1k.sofa_03_1k",
    "lounge": "/Game/CC0Import/furniture/mid_century_lounge_chair/mid_century_lounge_chair_1k/StaticMeshes/mid_century_lounge_chair_1k.mid_century_lounge_chair_1k",
    "coffee": "/Game/CC0Import/furniture/modern_coffee_table_01/modern_coffee_table_01_1k/StaticMeshes/modern_coffee_table_01_1k.modern_coffee_table_01_1k",
    "logpile": "/Game/Modular_Rural_Cabin/Meshes/Props/Log_Pile_2.Log_Pile_2",
    "crate": "/Game/Modular_Rural_Cabin/Meshes/Props/Wooden_Crate.Wooden_Crate",
}


def log(msg):
    print(f"[Wave4] {msg}")
    if unreal is not None:
        unreal.log(f"[Wave4] {msg}")


def init_editor():
    global editor, eas, world, MATS, CUBE, CYLINDER
    if unreal is None:
        raise RuntimeError(
            "unreal module unavailable; expand_wave4_content must run in UE editor python"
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
        "glass": load_mat_hard("/Game/Materials/M_Lodge_Glass.M_Lodge_Glass"),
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
    if label.startswith("WestTrail_"):
        folder = "Wave4/WestTrail"
    elif label.startswith("WestOverlook_"):
        folder = "Wave4/WestOverlook"
    elif label.startswith("Wave4Veg_"):
        folder = "Wave4/Wave4Veg"
    elif label.startswith(("WestStudio_", "M3_")):
        folder = "Wave4/WestStudio"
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


# ---------------------------------------------------------------- WestStudio


def studio_box(label, lx, ly, z0, z1, sx, sy, mat, yaw=0.0, collision=True):
    wx, wy = rot_point(STUDIO_POS[0], STUDIO_POS[1], STUDIO_YAW, lx, ly)
    return spawn_box(
        label, wx, wy, z0, z1, sx, sy, mat, yaw=STUDIO_YAW + yaw, collision=collision
    )


def studio_cyl(label, lx, ly, z0, z1, diam, mat, collision=True):
    wx, wy = rot_point(STUDIO_POS[0], STUDIO_POS[1], STUDIO_YAW, lx, ly)
    return spawn_cyl(label, wx, wy, z0, z1, diam, mat, collision=collision)


def build_west_studio():
    sx, sy = STUDIO_POS
    floor_z, base_z, samples = studio_levels()
    top = floor_z + 14.0
    log(
        f"studio samples min={min(samples):.1f} max={max(samples):.1f} "
        f"floor={floor_z:.1f} base={base_z:.1f} bury={min(samples) - base_z:.0f}cm"
    )
    wall_h = 330.0

    # Natural stone plinth buried below the lowest corner, timber floor slab.
    studio_box(
        "WestStudio_Plinth", 0.0, 0.0, base_z, floor_z, 760.0, 980.0, MATS["stone"]
    )
    studio_box(
        "WestStudio_FloorSlab", 0.0, 0.0, floor_z, top, 720.0, 940.0, MATS["deck"]
    )

    # Front (+X, lake side): narrow-frame floor-to-ceiling glass.
    for pi, py in enumerate((-450.0, -150.0, 150.0, 450.0)):
        studio_box(
            f"WestStudio_FrontPost_{pi}",
            STUDIO_HALF_X,
            py,
            top,
            top + wall_h,
            16.0,
            16.0,
            MATS["dark_slat"],
        )
    studio_box(
        "WestStudio_FrontSill",
        STUDIO_HALF_X,
        0.0,
        top,
        top + 30.0,
        14.0,
        916.0,
        MATS["wood_ext"],
    )
    studio_box(
        "WestStudio_FrontHeader",
        STUDIO_HALF_X,
        0.0,
        top + 300.0,
        top + wall_h,
        14.0,
        916.0,
        MATS["wood_ext"],
    )
    for pi, py in enumerate((-300.0, 0.0, 300.0)):
        studio_box(
            f"WestStudio_MainGlass_{pi}",
            STUDIO_HALF_X,
            py,
            top + 30.0,
            top + 300.0,
            6.0,
            284.0,
            MATS["glass"],
        )

    # Back (-X): dark slat wall with an open doorway at ly=+150.
    studio_box(
        "WestStudio_BackWall_L",
        -STUDIO_HALF_X,
        -177.5,
        top,
        top + wall_h,
        16.0,
        545.0,
        MATS["dark_slat"],
    )
    studio_box(
        "WestStudio_BackWall_R",
        -STUDIO_HALF_X,
        327.5,
        top,
        top + wall_h,
        16.0,
        245.0,
        MATS["dark_slat"],
    )
    studio_box(
        "WestStudio_BackLintel",
        -STUDIO_HALF_X,
        150.0,
        top + 230.0,
        top + wall_h,
        16.0,
        110.0,
        MATS["dark_slat"],
    )

    # Sides (+-Y): wood walls with a band window each.
    for si, side in enumerate((1.0, -1.0)):
        wy = side * STUDIO_HALF_Y
        tag = "L" if side > 0 else "R"
        studio_box(
            f"WestStudio_SideWall{tag}_Back",
            -210.0,
            wy,
            top,
            top + wall_h,
            280.0,
            16.0,
            MATS["wood_ext"],
        )
        studio_box(
            f"WestStudio_SideWall{tag}_Front",
            270.0,
            wy,
            top,
            top + wall_h,
            160.0,
            16.0,
            MATS["wood_ext"],
        )
        studio_box(
            f"WestStudio_SideSill{tag}",
            60.0,
            wy,
            top,
            top + 80.0,
            260.0,
            16.0,
            MATS["wood_ext"],
        )
        studio_box(
            f"WestStudio_SideHeader{tag}",
            60.0,
            wy,
            top + 260.0,
            top + wall_h,
            260.0,
            16.0,
            MATS["wood_ext"],
        )
        studio_box(
            f"WestStudio_SideGlass_{si}",
            60.0,
            wy,
            top + 80.0,
            top + 260.0,
            260.0,
            6.0,
            MATS["glass"],
        )

    # Deep eave roof slab and interior corner posts.
    studio_box(
        "WestStudio_Roof",
        0.0,
        0.0,
        top + wall_h,
        top + wall_h + 26.0,
        940.0,
        1180.0,
        MATS["dark_slat"],
    )
    studio_box(
        "WestStudio_RoofBeamF",
        430.0,
        0.0,
        top + wall_h - 18.0,
        top + wall_h,
        20.0,
        1080.0,
        MATS["wood_ext"],
    )
    for ci, (cxp, cyp) in enumerate(
        ((320.0, 420.0), (320.0, -420.0), (-320.0, 420.0), (-320.0, -420.0))
    ):
        studio_box(
            f"WestStudio_CornerPost_{ci}",
            cxp,
            cyp,
            top,
            top + wall_h,
            16.0,
            16.0,
            MATS["wood_ext"],
        )

    # Roofed timber terrace on the lake side, on buried pillars.
    studio_box(
        "WestStudio_TerraceDeck",
        525.0,
        0.0,
        top - 20.0,
        top,
        350.0,
        980.0,
        MATS["deck"],
    )
    for pi, py in enumerate((-420.0, 0.0, 420.0)):
        wx, wy = rot_point(sx, sy, STUDIO_YAW, 680.0, py)
        g = island_height(wx, wy)
        spawn_cyl(
            f"WestStudio_TerracePillar_{pi}",
            wx,
            wy,
            g - 90.0,
            top - 18.0,
            22.0,
            MATS["dark_slat"],
        )
        log(f"terrace pillar {pi} at ({wx:.0f},{wy:.0f}) ground={g:.1f}")
    # Front and side rails (front rail keeps the centre steps open).
    studio_box(
        "WestStudio_TerraceRailF_L",
        695.0,
        -330.0,
        top + 95.0,
        top + 107.0,
        12.0,
        320.0,
        MATS["wood_ext"],
    )
    studio_box(
        "WestStudio_TerraceRailF_R",
        695.0,
        330.0,
        top + 95.0,
        top + 107.0,
        12.0,
        320.0,
        MATS["wood_ext"],
    )
    for ri, ry in enumerate((-480.0, 480.0)):
        studio_box(
            f"WestStudio_TerraceRailS_{ri}",
            525.0,
            ry,
            top + 95.0,
            top + 107.0,
            340.0,
            12.0,
            MATS["wood_ext"],
        )
        for pi, px in enumerate((370.0, 525.0, 680.0)):
            studio_box(
                f"WestStudio_TerraceRailPost_{ri}_{pi}",
                px,
                ry,
                top,
                top + 107.0,
                12.0,
                12.0,
                MATS["dark_slat"],
            )
    for si in range(3):
        studio_box(
            f"WestStudio_TerraceStep_{si}",
            720.0 + 40.0 * si,
            0.0,
            top - 60.0 - 18.0 * si,
            top - 18.0 * (si + 1),
            40.0,
            170.0,
            MATS["deck"],
        )
    # Back entrance steps down to the spur trail.
    for si in range(3):
        studio_box(
            f"WestStudio_EntryStep_{si}",
            -380.0 - 40.0 * si,
            150.0,
            top - 70.0 - 18.0 * si,
            top - 18.0 * si - 2.0,
            40.0,
            170.0,
            MATS["stone"],
        )

    # Stone hearth with iron firebox at the back-left interior corner.
    studio_box(
        "WestStudio_HearthStone",
        -250.0,
        260.0,
        top,
        top + wall_h,
        180.0,
        200.0,
        MATS["stone"],
    )
    studio_box(
        "WestStudio_HearthIron",
        -155.0,
        260.0,
        top + 10.0,
        top + 120.0,
        10.0,
        120.0,
        MATS["dark_slat"],
    )
    studio_box(
        "WestStudio_EmberBed",
        -145.0,
        260.0,
        top + 4.0,
        top + 16.0,
        30.0,
        90.0,
        MATS["fire_glow"],
        collision=False,
    )
    studio_box(
        "WestStudio_Mantel",
        -150.0,
        260.0,
        top + 128.0,
        top + 140.0,
        44.0,
        220.0,
        MATS["wood_ext"],
    )

    # Rug, painter desk with reading lamp, canvas corner, supply crate stack.
    studio_box("WestStudio_Rug", -40.0, 40.0, top, top + 3.0, 340.0, 280.0, MATS["rug"])
    studio_box(
        "WestStudio_DeskTop",
        120.0,
        -230.0,
        top + 72.0,
        top + 80.0,
        90.0,
        220.0,
        MATS["wood_ext"],
    )
    for li, (lx, ly) in enumerate(
        ((85.0, -325.0), (155.0, -325.0), (85.0, -135.0), (155.0, -135.0))
    ):
        studio_box(
            f"WestStudio_DeskLeg_{li}",
            lx,
            ly,
            top,
            top + 72.0,
            12.0,
            12.0,
            MATS["dark_slat"],
        )
    studio_cyl(
        "WestStudio_ReadingLampPole",
        150.0,
        -300.0,
        top + 80.0,
        top + 140.0,
        8.0,
        MATS["dark_slat"],
    )
    studio_cyl(
        "WestStudio_ReadingLampShade",
        150.0,
        -300.0,
        top + 132.0,
        top + 152.0,
        30.0,
        MATS["frosted"],
        collision=False,
    )
    studio_box(
        "WestStudio_Canvas",
        230.0,
        300.0,
        top + 60.0,
        top + 190.0,
        12.0,
        130.0,
        MATS["rug"],
    )
    studio_box(
        "WestStudio_CanvasFoot",
        200.0,
        300.0,
        top,
        top + 14.0,
        90.0,
        150.0,
        MATS["dark_slat"],
    )

    def mesh_at(label, key, lx, ly, local_yaw, target_width):
        wx, wy = rot_point(sx, sy, STUDIO_YAW, lx, ly)
        return spawn_mesh_grounded(
            label,
            FURNITURE[key],
            wx,
            wy,
            top + 3.0,
            STUDIO_YAW + local_yaw,
            target_width,
        )

    mesh_at("WestStudio_InSofa", "sofa", 140.0, 250.0, 180.0, 220.0)
    mesh_at("WestStudio_InCoffeeTable", "coffee", 40.0, 250.0, 0.0, 115.0)
    mesh_at("WestStudio_InLounge", "lounge", 180.0, 80.0, 200.0, 88.0)
    mesh_at("WestStudio_InLogPile", "logpile", -90.0, 380.0, 90.0, 120.0)
    mesh_at("WestStudio_InCrate", "crate", -280.0, -320.0, 20.0, 90.0)

    # Pendant rod and shade over the room centre.
    wx0, wy0 = rot_point(sx, sy, STUDIO_YAW, 0.0, 0.0)
    spawn_cyl(
        "WestStudio_PendantRod",
        wx0,
        wy0,
        top + 246.0,
        top + wall_h,
        5.0,
        MATS["dark_slat"],
        collision=False,
    )
    spawn_cyl(
        "WestStudio_PendantShade",
        wx0,
        wy0,
        top + 228.0,
        top + 248.0,
        46.0,
        MATS["frosted"],
        collision=False,
    )

    # Guard lantern on the front-left post (burns either way) and terrace
    # deck lights on the front corners (full warm after delivery).
    studio_box(
        "WestStudio_GuardGlow",
        368.0,
        432.0,
        top + 232.0,
        top + 254.0,
        18.0,
        18.0,
        MATS["frosted"],
        collision=False,
    )
    gx, gy = rot_point(sx, sy, STUDIO_YAW, 395.0, 432.0)
    spawn_point_light(
        "WestStudio_GuardLight", gx, gy, top + 243.0, 2.0, 700.0, WARM_2700
    )
    for di, py in enumerate((-460.0, 460.0)):
        studio_cyl(
            f"WestStudio_DeckPost_{di}",
            685.0,
            py,
            top,
            top + 215.0,
            12.0,
            MATS["dark_slat"],
        )
        studio_box(
            f"WestStudio_DeckGlow_{di}",
            685.0,
            py,
            top + 215.0,
            top + 237.0,
            18.0,
            18.0,
            MATS["frosted"],
            collision=False,
        )
        dx_, dy_ = rot_point(sx, sy, STUDIO_YAW, 700.0, py)
        spawn_point_light(
            f"WestStudio_DeckLight_{di}", dx_, dy_, top + 226.0, 0.0, 900.0, WARM_2700
        )

    # Layered interior lights (contract values; C++ applies delivery state).
    spawn_point_light(
        "WestStudio_LightRect", wx0, wy0, top + 285.0, 0.8, 1100.0, WARM_2700
    )
    spawn_point_light(
        "WestStudio_LightPendant", wx0, wy0, top + 215.0, 0.0, 950.0, WARM_3000
    )
    fx, fy = rot_point(sx, sy, STUDIO_YAW, -115.0, 260.0)
    spawn_point_light("WestStudio_LightFire", fx, fy, top + 70.0, 1.5, 650.0, WARM_2100)
    rx, ry = rot_point(sx, sy, STUDIO_YAW, 150.0, -300.0)
    reading_light = spawn_point_light(
        "WestStudio_LightReading", rx, ry, top + 152.0, 8.0, 650.0, WARM_3000
    )

    # Three real C++ interactables for commission west_studio_warm_lights.
    hx_, hy_ = rot_point(sx, sy, STUDIO_YAW, -105.0, 260.0)
    spawn_cpp_actor(
        "/Script/LakesideCottageUE.LakesideRepairSpotActor",
        "M3_Repair_WestStudio_Hearth",
        unreal.Vector(hx_, hy_, top + 42.0),
        STUDIO_YAW,
        "M3_Repair_WestStudio",
    )
    dx2, dy2 = rot_point(sx, sy, STUDIO_YAW, -40.0, 40.0)
    spawn_cpp_actor(
        "/Script/LakesideCottageUE.LakesideDirtActor",
        "M3_Dirt_WestStudio_Floor",
        unreal.Vector(dx2, dy2, top + 8.0),
        0.0,
        "M3_Dirt_WestStudio",
    )
    sx2, sy2 = rot_point(sx, sy, STUDIO_YAW, 95.0, -140.0)
    switch = spawn_cpp_actor(
        "/Script/LakesideCottageUE.LakesideLightActor",
        "M3_Light_WestStudio_Desk",
        unreal.Vector(sx2, sy2, top + 120.0),
        STUDIO_YAW + 90.0,
        "M3_Light_WestStudio",
    )
    try:
        switch.set_editor_property("start_on", False)
        if switch.get_editor_property("start_on"):
            raise RuntimeError("start_on did not stick")
        switch.set_editor_property("controlled_lights", [reading_light])
    except Exception as exc:
        raise RuntimeError(f"failed to configure M3_Light_WestStudio_Desk: {exc}")
    set_light_contract()
    log(f"WestStudio built floorTop={top:.1f}")
    return top


# ------------------------------------------------------------------ WestTrail


def build_west_trail():
    rng = random.Random(20261230)
    si = 0
    lamp_every = 850.0
    next_lamp_at = 420.0
    lamp_side = 1.0
    total_along = 0.0
    stats = []
    for pts in (WEST_IN_POINTS, WEST_OUT_POINTS):
        profile, seg_total = trail_profile(pts)
        raw_g, fin_g = profile_grades(profile)
        boards = [r for r in profile if r[6]]
        min_raw = min(r[4] for r in profile)
        stats.append((len(profile), seg_total, raw_g, fin_g, min_raw, len(boards)))
        log(
            f"trail seg start={pts[0]} samples={len(profile)} length={seg_total:.0f} "
            f"rawGrade={raw_g:.2f}% finishedGrade={fin_g:.2f}% minRawH={min_raw:.1f} "
            f"boardSamples={len(boards)}"
        )
        for x, y, yaw, along, h_raw, h_sm, is_board in profile:
            along_global = total_along + along
            na_x, na_y = -math.sin(math.radians(yaw)), math.cos(math.radians(yaw))
            if is_board:
                deck_len = 205.0
                spawn_box(
                    f"WestTrail_Board_{si}",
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
                        f"WestTrail_BoardPillar_{si}_{pi}",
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
                    f"WestTrail_Gravel_{si}",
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
                    f"WestTrail_Stone_{si}",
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
                topz = max(lh, h_sm)
                spawn_cyl(
                    f"WestTrail_LampPost_{si}",
                    lx,
                    ly,
                    lh - 6.0,
                    topz + 78.0,
                    11.0,
                    MATS["dark_slat"],
                )
                spawn_box(
                    f"WestTrail_LampGlow_{si}",
                    lx,
                    ly,
                    topz + 78.0,
                    topz + 98.0,
                    18.0,
                    18.0,
                    MATS["frosted"],
                    collision=False,
                )
                spawn_point_light(
                    f"WestTrail_LampLight_{si}",
                    lx,
                    ly,
                    topz + 102.0,
                    4.5,
                    620.0,
                    WARM_2700,
                )
                lamp_side *= -1.0
                next_lamp_at += lamp_every
            si += 1
        total_along += seg_total
    return stats


# ---------------------------------------------------------------- WestOverlook


def overlook_box(label, lx, ly, z0, z1, sx_, sy_, mat, yaw=0.0, collision=True):
    wx, wy = rot_point(OVERLOOK_POS[0], OVERLOOK_POS[1], OVERLOOK_YAW, lx, ly)
    return spawn_box(
        label,
        wx,
        wy,
        z0,
        z1,
        sx_,
        sy_,
        mat,
        yaw=OVERLOOK_YAW + yaw,
        collision=collision,
    )


def build_west_overlook():
    ox, oy = OVERLOOK_POS
    deck_z, pillars = overlook_levels()
    overlook_box(
        "WestOverlook_Platform",
        0.0,
        0.0,
        deck_z - 18.0,
        deck_z,
        460.0,
        560.0,
        MATS["deck"],
    )
    for pi, (px, py, g, depth) in enumerate(pillars):
        spawn_cyl(
            f"WestOverlook_Pillar_{pi}",
            px,
            py,
            g - 90.0,
            deck_z - 16.0,
            22.0,
            MATS["dark_slat"],
        )
        log(
            f"WestOverlook pillar {pi} at ({px:.0f},{py:.0f}) ground={g:.1f} buried={depth:.0f}cm"
        )
    # Front (+X lake side) rail.
    overlook_box(
        "WestOverlook_RailF",
        OVERLOOK_HALF_X,
        0.0,
        deck_z + 58.0,
        deck_z + 70.0,
        12.0,
        560.0,
        MATS["wood_ext"],
    )
    for pi, py in enumerate((-260.0, -90.0, 90.0, 260.0)):
        overlook_box(
            f"WestOverlook_RailPostF_{pi}",
            OVERLOOK_HALF_X,
            py,
            deck_z,
            deck_z + 70.0,
            12.0,
            12.0,
            MATS["dark_slat"],
        )
    # Side rails.
    for ri, ry in enumerate((-OVERLOOK_HALF_Y, OVERLOOK_HALF_Y)):
        overlook_box(
            f"WestOverlook_RailS_{ri}",
            0.0,
            ry,
            deck_z + 58.0,
            deck_z + 70.0,
            460.0,
            12.0,
            MATS["wood_ext"],
        )
        for pi, px in enumerate((-210.0, 0.0, 210.0)):
            overlook_box(
                f"WestOverlook_RailPostS_{ri}_{pi}",
                px,
                ry,
                deck_z,
                deck_z + 70.0,
                12.0,
                12.0,
                MATS["dark_slat"],
            )
    # Back rail with a centre entrance gap facing the spur trail.
    for ri, cy in enumerate((-185.0, 185.0)):
        overlook_box(
            f"WestOverlook_RailB_{ri}",
            -OVERLOOK_HALF_X,
            cy,
            deck_z + 58.0,
            deck_z + 70.0,
            12.0,
            190.0,
            MATS["wood_ext"],
        )
    # Bench facing the lake and a low warm lamp at the front-left corner.
    overlook_box(
        "WestOverlook_Bench",
        140.0,
        0.0,
        deck_z + 38.0,
        deck_z + 52.0,
        42.0,
        240.0,
        MATS["wood_ext"],
    )
    for bi, by in enumerate((-85.0, 85.0)):
        wx, wy = rot_point(ox, oy, OVERLOOK_YAW, 140.0, by)
        spawn_cyl(
            f"WestOverlook_BenchLeg_{bi}",
            wx,
            wy,
            deck_z,
            deck_z + 38.0,
            30.0,
            MATS["dark_slat"],
        )
    lx_, ly_ = rot_point(ox, oy, OVERLOOK_YAW, 190.0, -240.0)
    spawn_cyl(
        "WestOverlook_LampPost",
        lx_,
        ly_,
        deck_z,
        deck_z + 92.0,
        11.0,
        MATS["dark_slat"],
    )
    overlook_box(
        "WestOverlook_LampGlow",
        190.0,
        -240.0,
        deck_z + 92.0,
        deck_z + 112.0,
        18.0,
        18.0,
        MATS["frosted"],
        collision=False,
    )
    gx, gy = rot_point(ox, oy, OVERLOOK_YAW, 200.0, -240.0)
    spawn_point_light(
        "WestOverlook_LampLight", gx, gy, deck_z + 118.0, 4.0, 560.0, WARM_2700
    )
    # Back steps down toward the spur trail end.
    for si in range(3):
        overlook_box(
            f"WestOverlook_Step_{si}",
            -260.0 - 40.0 * si,
            0.0,
            deck_z - 60.0 - 16.0 * si,
            deck_z - 16.0 * (si + 1),
            40.0,
            180.0,
            MATS["stone"],
        )
    log(f"WestOverlook built pos=({ox:.0f},{oy:.0f}) deckZ={deck_z:.1f}")
    return deck_z


# ------------------------------------------------------------------ Wave4Veg


def veg_rejected(x, y, high):
    h = island_height(x, y)
    if h <= WATER_Z + 35.0 or h > 950.0:
        return True
    for pts in (WEST_IN_POINTS, WEST_OUT_POINTS):
        if dist_to_polyline(x, y, pts) < 200.0:
            return True
    if math.hypot(x - STUDIO_POS[0], y - STUDIO_POS[1]) < 780.0:
        return True
    if math.hypot(x - OVERLOOK_POS[0], y - OVERLOOK_POS[1]) < 460.0:
        return True
    if math.hypot(x - REVEAL_POS[0], y - REVEAL_POS[1]) < 300.0:
        return True
    if high:
        if (
            dist_to_segment(
                x, y, STUDIO_POS[0], STUDIO_POS[1], LAKE_CENTER[0], LAKE_CENTER[1]
            )
            < 320.0
        ):
            return True
        if (
            dist_to_segment(
                x, y, OVERLOOK_POS[0], OVERLOOK_POS[1], LAKE_CENTER[0], LAKE_CENTER[1]
            )
            < 320.0
        ):
            return True
        if (
            dist_to_segment(
                x, y, OVERLOOK_POS[0], OVERLOOK_POS[1], LODGE_POS[0], LODGE_POS[1]
            )
            < 320.0
        ):
            return True
    return False


def build_wave4_veg():
    rng = random.Random(20261231)
    groups = {
        "Wave4Veg_Reed": (
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/Cat_Tail.Cat_Tail",
            90.0,
            False,
            False,
            VEG_TARGETS["Wave4Veg_Reed"],
        ),
        "Wave4Veg_Grass": (
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/Grass_Patch_1.Grass_Patch_1",
            150.0,
            False,
            False,
            VEG_TARGETS["Wave4Veg_Grass"],
        ),
        "Wave4Veg_MossRock": (
            "/Game/CC0Import/models/moss_rocks/StaticMeshes/rock_moss_set_01_rock01.rock_moss_set_01_rock01",
            130.0,
            False,
            True,
            VEG_TARGETS["Wave4Veg_MossRock"],
        ),
        "Wave4Veg_FallenLog": (
            "/Game/CC0Import/models/fallen_log/StaticMeshes/fallen_log.fallen_log",
            420.0,
            True,
            True,
            VEG_TARGETS["Wave4Veg_FallenLog"],
        ),
        "Wave4Veg_Bush": (
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/Bush_1.Bush_1",
            175.0,
            True,
            False,
            VEG_TARGETS["Wave4Veg_Bush"],
        ),
        "Wave4Veg_Pine": (
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/SM_Pine_Tree_01.SM_Pine_Tree_01",
            620.0,
            True,
            True,
            VEG_TARGETS["Wave4Veg_Pine"],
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
        while len(transforms) < target_n and attempts < target_n * 80:
            attempts += 1
            x = rng.uniform(-9400.0, -5000.0)
            y = rng.uniform(-5400.0, 1400.0)
            h = island_height(x, y)
            if label == "Wave4Veg_Reed" and not (
                WATER_Z - 30.0 <= h <= WATER_Z + 110.0
            ):
                continue
            if label == "Wave4Veg_Pine" and h < WATER_Z + 220.0:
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


def base_instance_rejected(x, y):
    """Base-forest ISM instances kept off the studio, spur and overlook."""
    if math.hypot(x - STUDIO_POS[0], y - STUDIO_POS[1]) < 1000.0:
        return True
    if math.hypot(x - OVERLOOK_POS[0], y - OVERLOOK_POS[1]) < 550.0:
        return True
    for pts in (WEST_IN_POINTS, WEST_OUT_POINTS):
        if dist_to_polyline(x, y, pts) < 220.0:
            return True
    return False


def clear_base_forest_clearings():
    """Remove pre-existing base-forest ISM instances that fall inside the
    Wave 4 clearings (a base pine stood inside the studio footprint and
    its canopy hung over the terrace glass). Wave4Veg_ groups already
    honour the same rejections and are left untouched."""
    removed = 0
    for actor in list(eas.get_all_level_actors()):
        label = actor.get_actor_label()
        if not label.startswith("ISM_"):
            continue
        for comp in actor.get_components_by_class(unreal.InstancedStaticMeshComponent):
            for idx in range(comp.get_instance_count() - 1, -1, -1):
                loc = comp.get_instance_transform(idx, True).translation
                if base_instance_rejected(float(loc.x), float(loc.y)):
                    comp.remove_instance(idx)
                    removed += 1
    if removed:
        log(f"cleared {removed} base-forest instances from wave4 clearings")
    return removed


# ----------------------------------------------------------------------- main


def wave4_counts():
    labels = [a.get_actor_label() for a in eas.get_all_level_actors()]
    veg_instances = 0
    for actor in eas.get_all_level_actors():
        if actor.get_actor_label().startswith("Wave4Veg_"):
            for comp in actor.get_components_by_class(
                unreal.InstancedStaticMeshComponent
            ):
                veg_instances += comp.get_instance_count()
    counts = {
        "studio": sum(1 for l in labels if l.startswith("WestStudio_")),
        "trailStones": sum(1 for l in labels if l.startswith("WestTrail_Stone_")),
        "trailBoards": sum(
            1
            for l in labels
            if l.startswith("WestTrail_Board_")
            and not l.startswith("WestTrail_BoardPillar_")
        ),
        "trailLamps": sum(1 for l in labels if l.startswith("WestTrail_LampLight_")),
        "overlook": sum(1 for l in labels if l.startswith("WestOverlook_")),
        "vegActors": sum(1 for l in labels if l.startswith("Wave4Veg_")),
        "vegInstances": veg_instances,
        "m3": sum(1 for l in labels if l.startswith("M3_")),
        "total": len(labels),
    }
    log("WAVE4_COUNTS " + " ".join(f"{k}={v}" for k, v in counts.items()))
    return counts


def anchors_present(labels):
    stones, boards = expected_stone_indices()
    required = set(M3_LABELS) | {
        "WestStudio_LightRect",
        "WestStudio_LightPendant",
        "WestStudio_LightFire",
        "WestStudio_LightReading",
        "WestStudio_GuardLight",
        "WestStudio_GuardGlow",
        "WestStudio_PendantShade",
        "WestStudio_DeckGlow_0",
        "WestStudio_DeckGlow_1",
        "WestStudio_DeckLight_0",
        "WestStudio_DeckLight_1",
        "WestStudio_Plinth",
        "WestStudio_Roof",
        "WestStudio_TerraceDeck",
        "WestStudio_MainGlass_0",
        "WestStudio_MainGlass_2",
        "WestOverlook_Platform",
        "WestOverlook_Bench",
        "Wave4Veg_Reed",
        "Wave4Veg_MossRock",
        "Wave4Veg_FallenLog",
        "Wave4Veg_Pine",
        "Wave4Veg_Grass",
        "Wave4Veg_Bush",
    }
    if stones:
        required.add(f"WestTrail_Stone_{stones[0]}")
        required.add(f"WestTrail_Stone_{stones[-1]}")
    if not required.issubset(labels):
        return False
    # The plinth must stay buried below the lowest sampled corner.
    plinth = find_actor("WestStudio_Plinth")
    if plinth is None:
        return False
    _floor_z, base_z, _samples = studio_levels()
    _o, _e = plinth.get_actor_bounds(False)
    if abs((_o.z - _e.z) - base_z) > 2.0:
        return False
    # The overlook deck must sit at the sampled parametric height.
    deck = find_actor("WestOverlook_Platform")
    if deck is None:
        return False
    deck_z, _pillars = overlook_levels()
    _origin, extent = deck.get_actor_bounds(False)
    if abs((_origin.z + extent.z) - deck_z) > 2.0:
        return False
    board_count = sum(
        1
        for l in labels
        if l.startswith("WestTrail_Board_")
        and not l.startswith("WestTrail_BoardPillar_")
    )
    if board_count != len(boards):
        return False
    lamp_count = sum(1 for l in labels if l.startswith("WestTrail_LampLight_"))
    if lamp_count != expected_lamp_count():
        return False
    veg_instances = 0
    for actor in eas.get_all_level_actors():
        if actor.get_actor_label().startswith("Wave4Veg_"):
            for comp in actor.get_components_by_class(
                unreal.InstancedStaticMeshComponent
            ):
                veg_instances += comp.get_instance_count()
    return veg_instances == VEG_TOTAL


def main():
    init_editor()
    labels = {a.get_actor_label() for a in eas.get_all_level_actors()}
    changed = False
    if anchors_present(labels):
        log("wave4 anchor set already present; re-asserting light contract only")
        set_light_contract()
        if clear_base_forest_clearings():
            changed = True
    else:
        removed = 0
        for actor in list(eas.get_all_level_actors()):
            lbl = actor.get_actor_label()
            if lbl.startswith(WAVE4_OWNED_PREFIXES) or lbl in M3_LABELS:
                eas.destroy_actor(actor)
                removed += 1
        log(f"removed {removed} partial wave4 actors before rebuild")
        clear_base_forest_clearings()
        build_west_studio()
        build_west_trail()
        build_west_overlook()
        build_wave4_veg()
        changed = True
    counts = wave4_counts()
    stones, boards = expected_stone_indices()
    log(
        f"expected stones={len(stones)} first={stones[0] if stones else -1} last={stones[-1] if stones else -1} boards={len(boards)}"
    )
    if changed:
        assert unreal.EditorLoadingAndSavingUtils.save_map(world, TARGET), (
            "save_map failed"
        )
        print("WAVE4_EXPANDED saved")
    else:
        print("WAVE4_ALREADY_PRESENT nothing_to_save")


if __name__ == "__main__":
    main()
