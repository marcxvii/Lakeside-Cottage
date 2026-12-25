"""Wave 1 Turbo content for Lakeside_Main: pier lamps, East Ridge trail and
overlook, far-shore timber pavilion landmark (2026-12-25, idempotent).

Adds, without touching the spawn -> forest trail -> lodge -> shed route:
1. Three wooden pier lamps along Lao Gu's shed pier (segments 1, 3, 5,
   alternating sides). Each lamp carries a LakesideRepairSpotActor tagged
   M3_Repair_PierLamp_N (plus the shared M3_Repair_PierLamp tag) for the
   second commission "pier_lighting". Point lights start dark; the save
   subsystem burns them steady once bPierLit is true.
2. East Ridge footpath from behind the lodge (east of Door_Back) to a raised
   timber overlook platform (EastRidge_Platform_Deck) facing west over the
   lake, the lodge and the lit shed. Stepping stones, knee lamps, a signpost
   and seeded CC0 rocks/stumps/shrubs dress the path; pine instances inside
   the trail corridor, the west view wedge and the house clearing are
   removed so the walk and the view stay open.
3. A realistic timber rest pavilion on the north-east grass terrace
   marking the phase-2 house site (the mint house asset was withdrawn for
   style mismatch; Wave 2 builds the real house from designer references).

Every ground contact samples generate_island_terrain.island_height() or the
real Shed_PierDeck_N actor bounds, so nothing floats. A rerun finds the full
Wave 1 actor set and zero pines to clear, then leaves the .umap untouched.

build_lodge_and_forest.py carries the identical parametric build (see
build_wave1_content there) so a full rebuild keeps this content.

Run headless (no editor open):
    $env:LAKESIDE_INSPECT_COMMANDLET='1'
    & 'D:\\ue5.9\\UE_5.9\\Engine\\Binaries\\Win64\\UnrealEditor-Cmd.exe' `
        'D:\\Lakeside-Cottage\\unreal-lakeside\\LakesideCottageUE.uproject' `
        -run=pythonscript `
        -script='D:\\Lakeside-Cottage\\unreal-lakeside\\Tools\\expand_wave1_content.py' `
        -unattended -nullrhi -nop4 -nosplash -nosound -NoAutoSave

In an open editor on Lakeside_Main it can also run via mcp_py.py.
"""

import importlib.util
import math
import os
import random

import unreal

TARGET = "/Game/Maps/Lakeside_Main"
WATER_Z = -180.0
SHED_POS = (-2600.0, 6200.0)
LAKE_CENTER = (-4200.0, 1900.0)

# Pier lamp segments (Shed_PierDeck_k at sy-320-k*200), alternating sides.
PIER_LAMPS = [(1, -95.0), (3, 95.0), (5, -95.0)]

# East Ridge footpath from the lodge back door (Door_Back near (430, 545)).
TRAIL_POINTS = [
    (700.0, 560.0),
    (1250.0, 760.0),
    (1950.0, 1060.0),
    (2750.0, 1360.0),
    (3550.0, 1510.0),
    (4350.0, 1420.0),
    (4700.0, 1100.0),
    (4850.0, 760.0),
    (4900.0, 690.0),
]

PLATFORM_CENTER = (5900.0, 1300.0)
PLATFORM_SIZE_X = 700.0
PLATFORM_SIZE_Y = 1000.0
PLATFORM_LIFT = 300.0
STAIR_COUNT = 17
STAIR_RISE = 18.0
STAIR_TREAD = 38.0
STAIR_X0 = 4900.0
STAIR_Y = 690.0
STAIR_WIDTH = 220.0

MINT_HOUSE_POS = (4600.0, 3800.0)
MINT_CLEARING_RADIUS = 950.0
VIEW_WEDGE_RANGE = 8200.0
VIEW_WEDGE_HALF_ANGLE_DEG = 26.0
TRAIL_CLEAR_HALF_WIDTH = 175.0

WAVE1_PREFIXES = (
    "PierLamp_",
    "M3_Repair_PierLamp",
    "EastRidge_",
    "MintLakeHouse_Far",
    "MintPavilion_",
)
DRESSING_MESHES = [
    "/Game/CC0Import/models/moss_rocks/StaticMeshes/rock_moss_set_01_rock01.rock_moss_set_01_rock01",
    "/Game/CC0Import/models/boulder_rock_1/StaticMeshes/boulder_rock_1.boulder_rock_1",
    "/Game/CC0Import/models/tree_stump/StaticMeshes/tree_stump.tree_stump",
    "/Game/CC0Import/models/shrub_meadow/StaticMeshes/shrub_03_a.shrub_03_a",
]

editor = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem)
if os.environ.get("LAKESIDE_INSPECT_COMMANDLET") == "1":
    if not unreal.get_editor_subsystem(unreal.LevelEditorSubsystem).load_level(TARGET):
        raise RuntimeError("Cannot load " + TARGET)
world = editor.get_editor_world()
if not world or not world.get_path_name().startswith(TARGET + "."):
    raise RuntimeError("Expected Lakeside_Main. Open the correct map first.")

eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)

_spec = importlib.util.spec_from_file_location(
    "generate_island_terrain",
    os.path.join(
        os.path.dirname(os.path.abspath(__file__)), "generate_island_terrain.py"
    ),
)
_terrain_mod = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_terrain_mod)
island_height = _terrain_mod.island_height


def log(msg):
    print(f"[Wave1] {msg}")
    unreal.log(f"[Wave1] {msg}")


def find_actor(label):
    matches = [a for a in eas.get_all_level_actors() if a.get_actor_label() == label]
    return matches[0] if len(matches) == 1 else None


def load_mat(path):
    mat = unreal.load_asset(path)
    if mat is None:
        mat = unreal.load_asset(
            "/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"
        )
    return mat



def ensure_pier_lamp_off_mat():
    # Null-RHI commandlets cannot compile new materials, so reuse the
    # dedicated smoked-glass asset when a full editor rebuild created it and
    # fall back to the dark slat wood otherwise. At runtime the save
    # subsystem swaps in the proper shaded material either way.
    mat = unreal.load_asset("/Game/Materials/M_PierLampOff")
    if mat is not None:
        return mat
    return load_mat("/Game/Materials/M_Lodge_DarkSlat.M_Lodge_DarkSlat")


MATS = {
    "deck": load_mat("/Game/Materials/M_Lodge_Deck.M_Lodge_Deck"),
    "wood_ext": load_mat("/Game/Materials/M_Lodge_WoodExt.M_Lodge_WoodExt"),
    "dark_slat": load_mat("/Game/Materials/M_Lodge_DarkSlat.M_Lodge_DarkSlat"),
    "stone": load_mat("/Game/Materials/M_Lodge_Stone.M_Lodge_Stone"),
    "lamp_glow": load_mat("/Game/Materials/M_Lodge_LampGlow.M_Lodge_LampGlow"),
    "pier_off": ensure_pier_lamp_off_mat(),
}

CUBE = unreal.load_asset("/Engine/BasicShapes/Cube.Cube")
CYLINDER = unreal.load_asset("/Engine/BasicShapes/Cylinder.Cylinder")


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
        comp.set_collision_profile_name("NoCollision")
        comp.set_collision_enabled(unreal.CollisionEnabled.NO_COLLISION)
        comp.set_collision_response_to_all_channels(
            unreal.CollisionResponseType.ECR_IGNORE
        )
    return actor


def spawn_cyl(label, cx, cy, z0, z1, diam, mat, collision=True):
    actor = eas.spawn_actor_from_class(
        unreal.StaticMeshActor,
        unreal.Vector(cx, cy, 0.5 * (z0 + z1)),
        unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0),
    )
    actor.set_actor_label(label)
    comp = actor.static_mesh_component
    comp.set_static_mesh(CYLINDER)
    comp.set_material(0, mat)
    actor.set_actor_scale3d(
        unreal.Vector(diam / 100.0, diam / 100.0, max(0.002, (z1 - z0) / 100.0))
    )
    if not collision:
        comp.set_collision_profile_name("NoCollision")
        comp.set_collision_enabled(unreal.CollisionEnabled.NO_COLLISION)
        comp.set_collision_response_to_all_channels(
            unreal.CollisionResponseType.ECR_IGNORE
        )
    return actor


def spawn_point_light(label, x, y, z, intensity, radius, color=(255, 182, 102)):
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
    return actor


def spawn_mesh_actor(label, mesh_path, loc, yaw=0.0, scale=1.0, collision=True):
    mesh = unreal.load_asset(mesh_path)
    if mesh is None:
        return None
    actor = eas.spawn_actor_from_class(
        unreal.StaticMeshActor, loc, unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw)
    )
    actor.set_actor_label(label)
    comp = actor.static_mesh_component
    comp.set_static_mesh(mesh)
    if isinstance(scale, (tuple, list)):
        actor.set_actor_scale3d(unreal.Vector(scale[0], scale[1], scale[2]))
    else:
        actor.set_actor_scale3d(unreal.Vector(scale, scale, scale))
    if not collision:
        comp.set_collision_profile_name("NoCollision")
        comp.set_collision_enabled(unreal.CollisionEnabled.NO_COLLISION)
        comp.set_collision_response_to_all_channels(
            unreal.CollisionResponseType.ECR_IGNORE
        )
    return actor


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
        px, py = ax + vx * t, ay + vy * t
        best = min(best, math.hypot(x - px, y - py))
    return best


def polyline_samples(pts, step):
    """Yield (x, y, yaw_deg, dist_along) spaced ~step cm along the polyline."""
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
    return out


def build_pier_lamps():
    sx, sy = SHED_POS
    for i, (seg_k, side) in enumerate(PIER_LAMPS):
        deck = find_actor(f"Shed_PierDeck_{seg_k}")
        seg_y = sy - 320.0 - seg_k * 200.0
        if deck is not None:
            c, h = deck.get_actor_bounds(False)
            top_z = c.z + h.z
        else:
            top_z = WATER_Z + 115.0
        x = sx + side
        y = seg_y
        spawn_box(
            f"PierLamp_Base_{i}", x, y, top_z, top_z + 8.0, 40.0, 40.0, MATS["wood_ext"]
        )
        spawn_box(
            f"PierLamp_Post_{i}",
            x,
            y,
            top_z + 8.0,
            top_z + 196.0,
            14.0,
            14.0,
            MATS["dark_slat"],
        )
        spawn_box(
            f"PierLamp_Collar_{i}",
            x,
            y,
            top_z + 188.0,
            top_z + 202.0,
            21.0,
            21.0,
            MATS["wood_ext"],
        )
        spawn_box(
            f"PierLamp_Glow_{i}",
            x,
            y,
            top_z + 204.0,
            top_z + 230.0,
            20.0,
            20.0,
            MATS["pier_off"],
            collision=False,
        )
        spawn_box(
            f"PierLamp_Cap_{i}",
            x,
            y,
            top_z + 230.0,
            top_z + 242.0,
            34.0,
            34.0,
            MATS["dark_slat"],
        )
        spawn_point_light(f"PierLamp_Light_{i}", x, y, top_z + 217.0, 0.0, 1500.0)
        cls = unreal.load_class(
            None, "/Script/LakesideCottageUE.LakesideRepairSpotActor"
        )
        if cls is None:
            raise RuntimeError(
                "LakesideRepairSpotActor class unavailable; build the C++ module first"
            )
        toward_center = -48.0 if side > 0 else 48.0
        repair_x = x + toward_center
        # Near the shed the flattened terrace (Z=10) sits above the pier deck,
        # so the hammer target rests on whichever surface the player stands on.
        repair_z = max(top_z, island_height(repair_x, y)) + 3.0
        repair = eas.spawn_actor_from_class(
            cls,
            unreal.Vector(repair_x, y, repair_z),
            unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0),
        )
        repair.set_actor_label(f"M3_Repair_PierLamp_{i}")
        repair.set_editor_property(
            "tags",
            [unreal.Name(f"M3_Repair_PierLamp_{i}"), unreal.Name("M3_Repair_PierLamp")],
        )
        repair.set_editor_property("SpotLabel", "栈桥灯座")
        log(f"pier lamp {i}: seg={seg_k} x={x:.0f} y={y:.0f} deckTop={top_z:.1f}")


def build_trail():
    rng = random.Random(20261225)
    dressing = []
    for path in DRESSING_MESHES:
        mesh = unreal.load_asset(path)
        dressing.append((path, mesh.get_bounding_box().min.z if mesh else 0.0))
    samples = polyline_samples(TRAIL_POINTS, 170.0)
    lamp_every = 850.0
    next_lamp_at = 420.0
    lamp_side = 1.0
    for si, (x, y, yaw, along) in enumerate(samples):
        h = island_height(x, y)
        lat = 25.0 if si % 2 == 0 else -25.0
        na_x, na_y = -math.sin(math.radians(yaw)), math.cos(math.radians(yaw))
        spawn_box(
            f"EastRidge_PathStone_{si}",
            x + na_x * lat,
            y + na_y * lat,
            h - 6.0,
            h + 5.0,
            95.0,
            70.0,
            MATS["stone"],
            yaw=yaw + rng.uniform(-4.0, 4.0),
        )
        if along >= next_lamp_at:
            lx, ly = x + na_x * 150.0 * lamp_side, y + na_y * 150.0 * lamp_side
            lh = island_height(lx, ly)
            spawn_cyl(
                f"EastRidge_LampPost_{si}",
                lx,
                ly,
                lh - 6.0,
                lh + 80.0,
                11.0,
                MATS["dark_slat"],
            )
            spawn_box(
                f"EastRidge_LampGlow_{si}",
                lx,
                ly,
                lh + 80.0,
                lh + 100.0,
                18.0,
                18.0,
                MATS["lamp_glow"],
                collision=False,
            )
            spawn_point_light(
                f"EastRidge_LampLight_{si}", lx, ly, lh + 104.0, 7.0, 650.0
            )
            lamp_side *= -1.0
            next_lamp_at += lamp_every
        # Seeded ground dressing, kept at least 210 cm off the walk line.
        side = 1.0 if (si % 2 == 0) else -1.0
        off = rng.uniform(215.0, 330.0) * side
        dx, dy = x + na_x * off, y + na_y * off
        path, min_z = dressing[rng.randrange(len(dressing))]
        if path is None or min_z == 0.0 and unreal.load_asset(path) is None:
            continue
        is_shrub = "shrub" in path
        scale = rng.uniform(2.2, 3.0) if is_shrub else rng.uniform(0.35, 0.8)
        dh = island_height(dx, dy)
        spawn_mesh_actor(
            f"EastRidge_Dressing_{si}",
            path,
            unreal.Vector(dx, dy, dh - min_z * scale - 4.0),
            yaw=rng.uniform(0.0, 360.0),
            scale=scale,
            collision=not is_shrub,
        )


def build_platform():
    cx, cy = PLATFORM_CENTER
    ground_c = island_height(cx, cy)
    deck_top = ground_c + PLATFORM_LIFT
    half_x, half_y = PLATFORM_SIZE_X / 2.0, PLATFORM_SIZE_Y / 2.0
    spawn_box(
        "EastRidge_Platform_Deck",
        cx,
        cy,
        deck_top - 24.0,
        deck_top,
        PLATFORM_SIZE_X,
        PLATFORM_SIZE_Y,
        MATS["deck"],
    )
    for li, lx in enumerate((cx - 250.0, cx, cx + 250.0)):
        for lj, ly in enumerate((cy - 350.0, cy + 350.0)):
            spawn_box(
                f"EastRidge_PlatformLeg_{li}_{lj}",
                lx,
                ly,
                island_height(lx, ly) - 60.0,
                deck_top - 24.0,
                22.0,
                22.0,
                MATS["wood_ext"],
            )
    # South edge beams and the stair flight climbing the south-west corner.
    spawn_box(
        "EastRidge_PlatformBeamS",
        cx,
        cy - half_y + 12.0,
        deck_top - 44.0,
        deck_top - 24.0,
        PLATFORM_SIZE_X,
        18.0,
        MATS["dark_slat"],
    )
    base_top = deck_top - STAIR_COUNT * STAIR_RISE
    for i in range(STAIR_COUNT):
        top = base_top + (i + 1) * STAIR_RISE
        spawn_box(
            f"EastRidge_Step_{i}",
            STAIR_X0 + STAIR_TREAD * (i + 0.5),
            STAIR_Y,
            top - 130.0,
            top,
            STAIR_TREAD,
            STAIR_WIDTH,
            MATS["deck"],
        )
    # Signpost where the path meets the stairs.
    sign_h = island_height(4880.0, 700.0)
    spawn_box(
        "EastRidge_SignPost",
        4880.0,
        700.0,
        sign_h - 8.0,
        sign_h + 150.0,
        12.0,
        12.0,
        MATS["dark_slat"],
    )
    spawn_box(
        "EastRidge_SignBoardA",
        4880.0,
        700.0,
        sign_h + 118.0,
        sign_h + 138.0,
        110.0,
        26.0,
        MATS["wood_ext"],
        yaw=35.0,
    )
    spawn_box(
        "EastRidge_SignBoardB",
        4880.0,
        700.0,
        sign_h + 92.0,
        sign_h + 112.0,
        100.0,
        24.0,
        MATS["wood_ext"],
        yaw=-140.0,
    )

    def railing(label, x0, y0, x1, y1):
        length = math.hypot(x1 - x0, y1 - y0)
        yaw = math.degrees(math.atan2(y1 - y0, x1 - x0))
        mx, my = 0.5 * (x0 + x1), 0.5 * (y0 + y1)
        spawn_box(
            f"{label}Top",
            mx,
            my,
            deck_top + 98.0,
            deck_top + 104.0,
            length,
            8.0,
            MATS["dark_slat"],
            yaw=yaw,
        )
        spawn_box(
            f"{label}Mid",
            mx,
            my,
            deck_top + 52.0,
            deck_top + 56.0,
            length,
            5.0,
            MATS["dark_slat"],
            yaw=yaw,
            collision=False,
        )
        n = max(2, int(length / 170.0) + 1)
        for pi in range(n):
            t = pi / (n - 1)
            spawn_box(
                f"{label}Post_{pi}",
                x0 + (x1 - x0) * t,
                y0 + (y1 - y0) * t,
                deck_top,
                deck_top + 98.0,
                9.0,
                9.0,
                MATS["dark_slat"],
            )

    # North and east rails full; south rail leaves the stair entry gap open;
    # the west edge stays open for the view (bench instead).
    railing(
        "EastRidge_RailN",
        cx - half_x + 8.0,
        cy + half_y - 8.0,
        cx + half_x - 8.0,
        cy + half_y - 8.0,
    )
    railing(
        "EastRidge_RailE",
        cx + half_x - 8.0,
        cy - half_y + 8.0,
        cx + half_x - 8.0,
        cy + half_y - 8.0,
    )
    railing(
        "EastRidge_RailS",
        cx - 120.0,
        cy - half_y + 8.0,
        cx + half_x - 8.0,
        cy - half_y + 8.0,
    )

    # Bench facing west over the lake, plus two log stools.
    bench_x = cx - half_x + 135.0
    spawn_box(
        "EastRidge_BenchSeat",
        bench_x,
        cy,
        deck_top + 42.0,
        deck_top + 50.0,
        55.0,
        480.0,
        MATS["deck"],
    )
    for bi, by in enumerate((cy - 190.0, cy + 190.0)):
        spawn_box(
            f"EastRidge_BenchLeg_{bi}",
            bench_x,
            by,
            deck_top,
            deck_top + 42.0,
            48.0,
            16.0,
            MATS["wood_ext"],
        )
    spawn_box(
        "EastRidge_BenchBack",
        bench_x + 34.0,
        cy,
        deck_top + 78.0,
        deck_top + 128.0,
        10.0,
        480.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "EastRidge_BenchBackRail",
        bench_x + 34.0,
        cy,
        deck_top + 132.0,
        deck_top + 140.0,
        10.0,
        480.0,
        MATS["dark_slat"],
    )
    spawn_cyl(
        "EastRidge_Stool_0",
        cx - 130.0,
        cy - 330.0,
        deck_top,
        deck_top + 46.0,
        56.0,
        MATS["wood_ext"],
    )
    spawn_cyl(
        "EastRidge_Stool_1",
        cx - 130.0,
        cy + 330.0,
        deck_top,
        deck_top + 46.0,
        56.0,
        MATS["wood_ext"],
    )
    # One steady lamp at the south-east corner for the walk home at dusk.
    lamp_x, lamp_y = cx + half_x - 70.0, cy - half_y + 70.0
    spawn_cyl(
        "EastRidge_PlatformLampPost",
        lamp_x,
        lamp_y,
        deck_top,
        deck_top + 120.0,
        12.0,
        MATS["dark_slat"],
    )
    spawn_box(
        "EastRidge_PlatformLampGlow",
        lamp_x,
        lamp_y,
        deck_top + 120.0,
        deck_top + 146.0,
        20.0,
        20.0,
        MATS["lamp_glow"],
        collision=False,
    )
    spawn_point_light(
        "EastRidge_PlatformLampLight", lamp_x, lamp_y, deck_top + 150.0, 10.0, 800.0
    )
    log(
        f"platform center=({cx:.0f},{cy:.0f}) ground={ground_c:.1f} deckTop={deck_top:.1f}"
    )


def build_far_pavilion():
    # Far landmark: realistic timber rest pavilion marking the phase-2 house
    # site. The mint house asset was withdrawn for style mismatch (see the
    # architectural aesthetic guide); Wave 2 builds a proper stone-and-timber
    # glass house here from real designer references.
    hx, hy = MINT_HOUSE_POS
    ground = island_height(hx, hy)
    spawn_box(
        "MintPavilion_Base", hx, hy, ground - 18.0, ground + 10.0, 640.0, 520.0, MATS["stone"]
    )
    for pi, (px, py) in enumerate(
        [
            (hx - 260.0, hy - 220.0),
            (hx + 260.0, hy - 220.0),
            (hx - 260.0, hy + 220.0),
            (hx + 260.0, hy + 220.0),
        ]
    ):
        spawn_box(
            f"MintPavilion_Post_{pi}",
            px,
            py,
            ground - 10.0,
            ground + 280.0,
            16.0,
            16.0,
            MATS["dark_slat"],
        )
    spawn_box(
        "MintPavilion_RoofS",
        hx,
        hy - 130.0,
        ground + 312.0,
        ground + 328.0,
        640.0,
        330.0,
        MATS["wood_ext"],
        roll=-24.0,
    )
    spawn_box(
        "MintPavilion_RoofN",
        hx,
        hy + 130.0,
        ground + 312.0,
        ground + 328.0,
        640.0,
        330.0,
        MATS["wood_ext"],
        roll=24.0,
    )
    spawn_box("MintPavilion_Bench", hx, hy, ground + 10.0, ground + 55.0, 380.0, 55.0, MATS["deck"])
    spawn_box(
        "MintPavilion_BenchBack", hx, hy + 60.0, ground + 85.0, ground + 135.0, 380.0, 10.0, MATS["wood_ext"]
    )
    spawn_box(
        "MintPavilion_SignPost", hx - 330.0, hy - 260.0, ground - 8.0, ground + 165.0, 12.0, 12.0, MATS["dark_slat"]
    )
    spawn_box(
        "MintPavilion_SignBoard",
        hx - 330.0,
        hy - 260.0,
        ground + 128.0,
        ground + 158.0,
        120.0,
        28.0,
        MATS["wood_ext"],
        yaw=205.0,
    )
    log(f"far pavilion placed at ({hx:.0f},{hy:.0f}) ground={ground:.1f}")


def pine_in_clear_zone(x, y):
    if dist_to_polyline(x, y, TRAIL_POINTS) < TRAIL_CLEAR_HALF_WIDTH:
        return True
    cx, cy = PLATFORM_CENTER
    if (
        abs(x - cx) < PLATFORM_SIZE_X / 2.0 + 260.0
        and abs(y - cy) < PLATFORM_SIZE_Y / 2.0 + 260.0
    ):
        return True
    if math.hypot(x - MINT_HOUSE_POS[0], y - MINT_HOUSE_POS[1]) < MINT_CLEARING_RADIUS:
        return True
    dx, dy = x - cx, y - cy
    dist = math.hypot(dx, dy)
    if 0.0 < dist < VIEW_WEDGE_RANGE:
        wx, wy = -4000.0 - cx, 2900.0 - cy
        wlen = math.hypot(wx, wy)
        cosang = (dx * wx + dy * wy) / (dist * wlen)
        if cosang > math.cos(math.radians(VIEW_WEDGE_HALF_ANGLE_DEG)):
            return True
    return False


def clear_pines():
    removed_total = 0
    for actor in eas.get_all_level_actors():
        if not actor.get_actor_label().startswith("ISM_Pine_"):
            continue
        comps = actor.get_components_by_class(unreal.InstancedStaticMeshComponent)
        if not comps:
            continue
        ism = comps[0]
        count = ism.get_instance_count()
        doomed = []
        for idx in range(count):
            try:
                t = ism.get_instance_transform(idx, False)
            except Exception:
                continue
            loc = t.translation
            if pine_in_clear_zone(loc.x, loc.y):
                doomed.append(idx)
        for idx in sorted(doomed, reverse=True):
            ism.remove_instance(idx)
        if doomed:
            log(f"{actor.get_actor_label()}: cleared {len(doomed)} of {count} pines")
            removed_total += len(doomed)
    return removed_total


def main():
    labels = {a.get_actor_label() for a in eas.get_all_level_actors()}
    core_present = (
        all(f"PierLamp_Light_{i}" in labels for i in range(3))
        and "EastRidge_Platform_Deck" in labels
        and ("MintPavilion_Bench" in labels)
    )
    has_any = any(lbl.startswith(WAVE1_PREFIXES) for lbl in labels)
    changed = False
    if core_present:
        log("wave1 actor set already present; verifying clear zones only")
    else:
        if has_any:
            removed = 0
            for actor in list(eas.get_all_level_actors()):
                if actor.get_actor_label().startswith(WAVE1_PREFIXES):
                    eas.destroy_actor(actor)
                    removed += 1
            log(f"removed {removed} partial wave1 actors before rebuild")
            changed = True
        build_pier_lamps()
        build_trail()
        build_platform()
        build_far_pavilion()
        changed = True
    cleared = clear_pines()
    if cleared:
        changed = True
    log(f"pines cleared this run: {cleared}")
    if changed:
        assert unreal.EditorLoadingAndSavingUtils.save_map(world, TARGET), (
            "save_map failed"
        )
        print("WAVE1_EXPANDED saved")
    else:
        print("WAVE1_ALREADY_PRESENT nothing_to_save")


main()
