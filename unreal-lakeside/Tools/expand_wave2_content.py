"""Wave 2 Turbo content for Lakeside_Main (2026-12-25, idempotent).

1. LakeHouse2: a real stone and timber glass lake house replaces the
   temporary MintPavilion_* rest pavilion on the north east terrace at
   (4600, 3800). Solid wall segments, stone plinth and chimney core, west
   floor to ceiling glass facing the lake, a roofed west terrace, warm
   2700K to 3000K interior lights visible through the glass, and a stone
   entry path tying into the north trail.
2. Shed rear window: the solid Shed_WallBack is rebuilt as a segmented
   wall with a framed frosted warm window (M_Shed_FrostedWarm), a 2700K
   Rect Light just inside spilling out, and the front Shed_WindowGlow
   softened to the same warm frosted material.
3. EastRidgeVeg: directed ISM grass, bush and moss rock groups along the
   East Ridge trail, around the overlook, around LakeHouse2 and along the
   north trail. Trail, platform, house and water clearances are enforced.
4. NorthTrail: stepping stone footpath from the overlook north edge (with
   a gap opened in EastRidge_RailN) past the LakeHouse2 entry and on to a
   stone rest terrace at (1050, 7050), with knee lamps every 850cm.

Every ground contact samples generate_island_terrain.island_height().
A rerun finds the full Wave 2 actor set and zero pines to clear, then
leaves the .umap untouched. build_lodge_and_forest.py carries the
identical parametric build (see build_wave2_content there).

Run headless (no editor open):
    $env:LAKESIDE_INSPECT_COMMANDLET='1'
    & 'D:\\ue5.9\\UE_5.9\\Engine\\Binaries\\Win64\\UnrealEditor-Cmd.exe' `
        'D:\\Lakeside-Cottage\\unreal-lakeside\\LakesideCottageUE.uproject' `
        -run=pythonscript `
        -script='D:\\Lakeside-Cottage\\unreal-lakeside\\Tools\\expand_wave2_content.py' `
        -unattended -nullrhi -nop4 -nosplash -nosound -NoAutoSave
"""

import importlib.util
import math
import os
import random

import unreal

TARGET = "/Game/Maps/Lakeside_Main"
WATER_Z = -180.0
SHED_POS = (-2600.0, 6200.0)

HOUSE_POS = (4600.0, 3800.0)
HOUSE_HALF_X = 290.0
HOUSE_HALF_Y = 400.0
ROOF_PITCH_DEG = 2.0

W1_TRAIL_POINTS = [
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
VIEW_WEDGE_RANGE = 8200.0
VIEW_WEDGE_HALF_ANGLE_DEG = 26.0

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
REST_TERRACE_POS = (1050.0, 7050.0)

WAVE2_OWNED_PREFIXES = (
    "LakeHouse2_",
    "NorthTrail_",
    "NorthRest_",
    "EastRidgeVeg_",
    "Shed_BackWin_",
    "Shed_FrontWin_",
    "ShedRear_",
)


def wave2_exact_rebuild_labels():
    labels = {
        "Shed_WallBack",
        "Shed_WallBackL",
        "Shed_WallBackR",
        "Shed_WallBackSill",
        "Shed_WallBackLintel",
    }
    for base in ("EastRidge_RailN", "EastRidge_RailNW", "EastRidge_RailNE"):
        labels.add(f"{base}Top")
        labels.add(f"{base}Mid")
        for pi in range(8):
            labels.add(f"{base}Post_{pi}")
    return labels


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

_FOLDER_FAILED = [False]


def log(msg):
    print(f"[Wave2] {msg}")
    unreal.log(f"[Wave2] {msg}")


def apply_folder(actor, label):
    if _FOLDER_FAILED[0]:
        return
    folder = None
    if label.startswith("LakeHouse2_"):
        folder = "Wave2/LakeHouse2"
    elif label.startswith(("NorthTrail_", "NorthRest_")):
        folder = "Wave2/NorthTrail"
    elif label.startswith("EastRidgeVeg_"):
        folder = "Wave2/EastRidgeVeg"
    elif label.startswith(
        ("Shed_BackWin_", "Shed_FrontWin_", "ShedRear_", "Shed_WallBack")
    ):
        folder = "Wave2/ShedRear"
    if folder:
        try:
            actor.set_editor_property("folder_path", unreal.Name(folder))
        except Exception:
            _FOLDER_FAILED[0] = True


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


def ensure_frosted_warm_mat():
    path = "/Game/Materials/M_Shed_FrostedWarm.M_Shed_FrostedWarm"
    mat = unreal.load_asset(path)
    if mat is not None:
        return mat
    try:
        mel = unreal.MaterialEditingLibrary
        tools = unreal.AssetToolsHelpers.get_asset_tools()
        mat = tools.create_asset(
            "M_Shed_FrostedWarm",
            "/Game/Materials",
            unreal.Material,
            unreal.MaterialFactoryNew(),
        )
        c_col = mel.create_material_expression(
            mat, unreal.MaterialExpressionConstant3Vector, -280, -140
        )
        c_col.set_editor_property("constant", unreal.LinearColor(0.74, 0.57, 0.38, 1.0))
        mel.connect_material_property(c_col, "", unreal.MaterialProperty.MP_BASE_COLOR)
        c_rgh = mel.create_material_expression(
            mat, unreal.MaterialExpressionConstant, -280, 20
        )
        c_rgh.set_editor_property("r", 0.72)
        mel.connect_material_property(c_rgh, "", unreal.MaterialProperty.MP_ROUGHNESS)
        c_em = mel.create_material_expression(
            mat, unreal.MaterialExpressionConstant3Vector, -280, 220
        )
        c_em.set_editor_property("constant", unreal.LinearColor(0.20, 0.12, 0.05, 1.0))
        mel.connect_material_property(
            c_em, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR
        )
        try:
            mel.recompile_material(mat)
        except Exception:
            # Null-RHI commandlets cannot compile shaders; the saved asset
            # compiles on the first GPU launch instead.
            pass
        unreal.EditorAssetLibrary.save_asset("/Game/Materials/M_Shed_FrostedWarm")
        mat = unreal.load_asset(path)
        log("created M_Shed_FrostedWarm")
    except Exception as exc:
        log(f"WARN frosted warm material creation failed: {exc}")
        mat = None
    if mat is None:
        raise RuntimeError(
            "M_Shed_FrostedWarm unavailable; refusing to fall back to the "
            "bright M_Lodge_LampGlow for the shed windows"
        )
    return mat


MATS = {
    "deck": load_mat("/Game/Materials/M_Lodge_Deck.M_Lodge_Deck"),
    "wood_ext": load_mat("/Game/Materials/M_Lodge_WoodExt.M_Lodge_WoodExt"),
    "wood_ceil": load_mat("/Game/Materials/M_Lodge_WoodCeil.M_Lodge_WoodCeil"),
    "dark_slat": load_mat("/Game/Materials/M_Lodge_DarkSlat.M_Lodge_DarkSlat"),
    "stone": load_mat("/Game/Materials/M_Lodge_Stone.M_Lodge_Stone"),
    "roof": load_mat("/Game/Materials/M_Lodge_Roof.M_Lodge_Roof"),
    "glass": load_mat("/Game/Materials/M_Lodge_Glass.M_Lodge_Glass"),
    "parquet": load_mat("/Game/Materials/M_Lodge_Parquet.M_Lodge_Parquet"),
    "lamp_glow": load_mat("/Game/Materials/M_Lodge_LampGlow.M_Lodge_LampGlow"),
    "fire_glow": load_mat("/Game/Materials/M_Lodge_FireGlow.M_Lodge_FireGlow"),
    "trail": load_mat("/Game/Materials/M_TrailGravel.M_TrailGravel"),
}
MATS["frosted"] = ensure_frosted_warm_mat()

CUBE = unreal.load_asset("/Engine/BasicShapes/Cube.Cube")
CYLINDER = unreal.load_asset("/Engine/BasicShapes/Cylinder.Cylinder")
WARM_2700 = (255, 176, 96)
WARM_3000 = (255, 190, 118)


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
    apply_folder(actor, label)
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
    apply_folder(actor, label)
    return actor


def spawn_point_light(label, x, y, z, intensity, radius, color=WARM_2700):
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


def spawn_rect_light(label, x, y, z, yaw, width, height, intensity, color=WARM_2700):
    actor = eas.spawn_actor_from_class(
        unreal.RectLight,
        unreal.Vector(x, y, z),
        unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw),
    )
    actor.set_actor_label(label)
    comp = actor.get_component_by_class(unreal.RectLightComponent)
    for prop, val in (
        ("intensity", intensity),
        ("source_width", width),
        ("source_height", height),
        ("cast_shadows", False),
    ):
        try:
            comp.set_editor_property(prop, val)
        except Exception:
            pass
    try:
        comp.set_editor_property(
            "light_color", unreal.Color(r=color[0], g=color[1], b=color[2], a=255)
        )
    except Exception:
        pass
    apply_folder(actor, label)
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
        best = min(best, math.hypot(x - (ax + vx * t), y - (ay + vy * t)))
    return best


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


def in_view_wedge(x, y):
    cx, cy = PLATFORM_CENTER
    dx, dy = x - cx, y - cy
    dist = math.hypot(dx, dy)
    if dist <= 0.0 or dist >= VIEW_WEDGE_RANGE:
        return False
    wx, wy = -4000.0 - cx, 2900.0 - cy
    cosang = (dx * wx + dy * wy) / (dist * math.hypot(wx, wy))
    return cosang > math.cos(math.radians(VIEW_WEDGE_HALF_ANGLE_DEG))


# ---------------------------------------------------------------- LakeHouse2


def house_levels():
    hx, hy = HOUSE_POS
    samples = [
        island_height(hx + dx, hy + dy)
        for dx, dy in ((-300, -410), (300, -410), (-300, 410), (300, 410), (0, 0))
    ]
    floor_z = max(samples) + 24.0
    plinth_bottom = min(samples) - 140.0
    log(
        f"house samples min={min(samples):.1f} max={max(samples):.1f} "
        f"floor={floor_z:.1f} plinthBottom={plinth_bottom:.1f} plinthH={floor_z - plinth_bottom:.1f}"
    )
    return floor_z, plinth_bottom


def build_house():
    hx, hy = HOUSE_POS
    floor_z, plinth_bottom = house_levels()
    tanp = math.tan(math.radians(ROOF_PITCH_DEG))

    def roof_bottom(x):
        return floor_z + 338.0 + (x - hx) * tanp

    def seg_top(x):
        return roof_bottom(x) + 10.0

    west_x = hx - HOUSE_HALF_X
    east_x = hx + HOUSE_HALF_X
    # Stone plinth and interior parquet floor.
    spawn_box(
        "LakeHouse2_Base",
        hx,
        hy,
        plinth_bottom,
        floor_z - 24.0,
        600.0,
        820.0,
        MATS["stone"],
    )
    spawn_box(
        "LakeHouse2_Floor",
        hx,
        hy,
        floor_z - 24.0,
        floor_z,
        580.0,
        800.0,
        MATS["parquet"],
    )
    # West roofed terrace: stone sub base, deck, posts, beam and railing.
    terr_g = [
        island_height(hx - 570, hy - 420),
        island_height(hx - 570, hy + 420),
        island_height(hx - 290, hy - 420),
        island_height(hx - 290, hy + 420),
    ]
    terr_bottom = min(terr_g) - 120.0
    deck_top = floor_z - 6.0
    spawn_box(
        "LakeHouse2_TerrSub",
        hx - 430,
        hy,
        terr_bottom,
        deck_top - 22.0,
        280.0,
        840.0,
        MATS["stone"],
    )
    spawn_box(
        "LakeHouse2_DeckWest",
        hx - 430,
        hy,
        deck_top - 22.0,
        deck_top,
        284.0,
        844.0,
        MATS["deck"],
    )
    for pi, py in enumerate((hy - 380.0, hy + 380.0)):
        spawn_box(
            f"LakeHouse2_TerrPost_{pi}",
            hx - 545,
            py,
            deck_top,
            floor_z + 292.0,
            20.0,
            20.0,
            MATS["dark_slat"],
        )
    spawn_box(
        "LakeHouse2_TerrBeam",
        hx - 545,
        hy,
        floor_z + 276.0,
        floor_z + 296.0,
        18.0,
        800.0,
        MATS["dark_slat"],
    )
    for ri, (ry0, ry1) in enumerate(
        ((hy - 420.0, hy - 120.0), (hy + 150.0, hy + 420.0))
    ):
        rlen = ry1 - ry0
        rcy = 0.5 * (ry0 + ry1)
        spawn_box(
            f"LakeHouse2_RailTop_{ri}",
            hx - 558,
            rcy,
            deck_top + 92.0,
            deck_top + 100.0,
            8.0,
            rlen,
            MATS["dark_slat"],
        )
        spawn_box(
            f"LakeHouse2_RailMid_{ri}",
            hx - 558,
            rcy,
            deck_top + 50.0,
            deck_top + 54.0,
            5.0,
            rlen,
            MATS["dark_slat"],
            collision=False,
        )
        n = max(2, int(rlen / 150.0) + 1)
        for pi in range(n):
            t = pi / (n - 1)
            spawn_box(
                f"LakeHouse2_RailPost_{ri}_{pi}",
                hx - 558,
                ry0 + rlen * t,
                deck_top,
                deck_top + 92.0,
                9.0,
                9.0,
                MATS["dark_slat"],
            )
    for si in range(2):
        sx_c = hx - 605.0 - si * 58.0
        g = island_height(sx_c, hy + 15.0)
        top = deck_top - 20.0 - si * 16.0
        spawn_box(
            f"LakeHouse2_TerrStep_{si}",
            sx_c,
            hy + 15.0,
            min(g, top) - 30.0,
            top,
            56.0,
            270.0,
            MATS["stone"],
        )
    for si, (px, py) in enumerate(
        ((hx - 780.0, hy + 30.0), (hx - 900.0, hy - 10.0), (hx - 1020.0, hy - 60.0))
    ):
        g = island_height(px, py)
        spawn_box(
            f"LakeHouse2_PathStoneW_{si}",
            px,
            py,
            g - 8.0,
            g + 5.0,
            120.0,
            85.0,
            MATS["stone"],
            yaw=-8.0 + si * 6.0,
        )

    # West glass wall: sill, lintel, mullions and three panes. Solid segments
    # carry the whole wall so no thin sheet lets Lumen leak light.
    spawn_box(
        "LakeHouse2_WestSill",
        west_x,
        hy,
        floor_z,
        floor_z + 12.0,
        28.0,
        800.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "LakeHouse2_WestLintel",
        west_x,
        hy,
        floor_z + 322.0,
        seg_top(west_x),
        28.0,
        800.0,
        MATS["wood_ext"],
    )
    mull_spans = ((-400.0, -374.0), (-140.0, -114.0), (114.0, 140.0), (374.0, 400.0))
    for mi, (my0, my1) in enumerate(mull_spans):
        spawn_box(
            f"LakeHouse2_WestMull_{mi}",
            west_x,
            hy + 0.5 * (my0 + my1),
            floor_z + 12.0,
            floor_z + 322.0,
            28.0,
            my1 - my0,
            MATS["dark_slat"],
        )
    for gi, (gy0, gy1) in enumerate(
        ((-374.0, -140.0), (-114.0, 114.0), (140.0, 374.0))
    ):
        spawn_box(
            f"LakeHouse2_MainGlass_{gi}",
            west_x,
            hy + 0.5 * (gy0 + gy1),
            floor_z + 14.0,
            floor_z + 320.0,
            5.0,
            (gy1 - gy0) - 4.0,
            MATS["glass"],
            collision=False,
        )

    # East solid wall with one horizontal window.
    spawn_box(
        "LakeHouse2_EastS1",
        east_x,
        hy - 245.0,
        floor_z,
        seg_top(east_x),
        26.0,
        310.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "LakeHouse2_EastS2",
        east_x,
        hy + 255.0,
        floor_z,
        seg_top(east_x),
        26.0,
        290.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "LakeHouse2_EastSill",
        east_x,
        hy + 10.0,
        floor_z,
        floor_z + 150.0,
        26.0,
        200.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "LakeHouse2_EastHead",
        east_x,
        hy + 10.0,
        floor_z + 245.0,
        seg_top(east_x),
        26.0,
        200.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "LakeHouse2_EastWinGlass",
        east_x,
        hy + 10.0,
        floor_z + 152.0,
        floor_z + 243.0,
        5.0,
        192.0,
        MATS["glass"],
        collision=False,
    )
    spawn_box(
        "LakeHouse2_EastWinSill",
        east_x - 4.0,
        hy + 10.0,
        floor_z + 144.0,
        floor_z + 152.0,
        34.0,
        216.0,
        MATS["dark_slat"],
    )
    spawn_box(
        "LakeHouse2_EastWinHead",
        east_x - 4.0,
        hy + 10.0,
        floor_z + 243.0,
        floor_z + 251.0,
        34.0,
        216.0,
        MATS["dark_slat"],
    )

    # South wall: explicit pieces around a door (x 90..200, h 220) and a
    # window (x -230..-70, z 120..245).
    syth = hy - HOUSE_HALF_Y
    spawn_box(
        "LakeHouse2_SouthPierW",
        hx - 260.0,
        syth,
        floor_z,
        seg_top(hx - 260.0),
        60.0,
        26.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "LakeHouse2_SouthPierM",
        hx + 10.0,
        syth,
        floor_z,
        seg_top(hx + 10.0),
        160.0,
        26.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "LakeHouse2_SouthPierE",
        hx + 245.0,
        syth,
        floor_z,
        seg_top(hx + 245.0),
        90.0,
        26.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "LakeHouse2_SouthWinSill",
        hx - 150.0,
        syth,
        floor_z,
        floor_z + 120.0,
        160.0,
        26.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "LakeHouse2_SouthWinHead",
        hx - 150.0,
        syth,
        floor_z + 245.0,
        seg_top(hx - 150.0),
        160.0,
        26.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "LakeHouse2_SouthDoorHead",
        hx + 145.0,
        syth,
        floor_z + 220.0,
        seg_top(hx + 145.0),
        110.0,
        26.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "LakeHouse2_DoorSlab",
        hx + 145.0,
        syth + 8.0,
        floor_z + 2.0,
        floor_z + 218.0,
        104.0,
        8.0,
        MATS["dark_slat"],
    )
    spawn_box(
        "LakeHouse2_DoorHandle",
        hx + 188.0,
        syth - 6.0,
        floor_z + 102.0,
        floor_z + 114.0,
        8.0,
        10.0,
        MATS["dark_slat"],
    )
    spawn_box(
        "LakeHouse2_SouthWinGlass",
        hx - 150.0,
        syth,
        floor_z + 122.0,
        floor_z + 243.0,
        154.0,
        5.0,
        MATS["glass"],
        collision=False,
    )
    spawn_box(
        "LakeHouse2_SouthWinFrameB",
        hx - 150.0,
        syth - 14.0,
        floor_z + 116.0,
        floor_z + 124.0,
        172.0,
        8.0,
        MATS["dark_slat"],
    )
    spawn_box(
        "LakeHouse2_SouthWinFrameT",
        hx - 150.0,
        syth - 14.0,
        floor_z + 241.0,
        floor_z + 249.0,
        172.0,
        8.0,
        MATS["dark_slat"],
    )
    spawn_box(
        "LakeHouse2_SouthWinMullV",
        hx - 150.0,
        syth - 14.0,
        floor_z + 120.0,
        floor_z + 245.0,
        8.0,
        8.0,
        MATS["dark_slat"],
    )
    # North wall: explicit pieces around a narrow window (x -210..-150, z 110..255).
    nyth = hy + HOUSE_HALF_Y
    spawn_box(
        "LakeHouse2_NorthPierW",
        hx - 250.0,
        nyth,
        floor_z,
        seg_top(hx - 250.0),
        80.0,
        26.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "LakeHouse2_NorthPierE1",
        hx - 53.0,
        nyth,
        floor_z,
        seg_top(hx - 53.0),
        194.0,
        26.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "LakeHouse2_NorthPierE2",
        hx + 193.0,
        nyth,
        floor_z,
        seg_top(hx + 193.0),
        194.0,
        26.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "LakeHouse2_NorthWinSill",
        hx - 180.0,
        nyth,
        floor_z,
        floor_z + 110.0,
        60.0,
        26.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "LakeHouse2_NorthWinHead",
        hx - 180.0,
        nyth,
        floor_z + 255.0,
        seg_top(hx - 180.0),
        60.0,
        26.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "LakeHouse2_NorthWinGlass",
        hx - 180.0,
        nyth,
        floor_z + 112.0,
        floor_z + 253.0,
        54.0,
        5.0,
        MATS["glass"],
        collision=False,
    )
    spawn_box(
        "LakeHouse2_NorthWinFrame",
        hx - 180.0,
        nyth + 14.0,
        floor_z + 108.0,
        floor_z + 257.0,
        8.0,
        8.0,
        MATS["dark_slat"],
    )

    # Stone chimney core, slightly offset to the north east, through the roof.
    chim_x, chim_y = hx + 180.0, hy + 200.0
    spawn_box(
        "LakeHouse2_Chimney",
        chim_x,
        chim_y,
        plinth_bottom,
        floor_z + 462.0,
        180.0,
        180.0,
        MATS["stone"],
    )
    spawn_box(
        "LakeHouse2_ChimneyCap",
        chim_x,
        chim_y,
        floor_z + 462.0,
        floor_z + 480.0,
        220.0,
        220.0,
        MATS["dark_slat"],
    )
    spawn_box(
        "LakeHouse2_Firebox",
        chim_x - 94.0,
        chim_y,
        floor_z + 8.0,
        floor_z + 112.0,
        10.0,
        104.0,
        MATS["dark_slat"],
    )
    spawn_box(
        "LakeHouse2_FireGlow",
        chim_x - 102.0,
        chim_y,
        floor_z + 14.0,
        floor_z + 46.0,
        6.0,
        58.0,
        MATS["fire_glow"],
        collision=False,
    )
    spawn_box(
        "LakeHouse2_Mantel",
        chim_x - 102.0,
        chim_y,
        floor_z + 114.0,
        floor_z + 132.0,
        28.0,
        156.0,
        MATS["wood_ext"],
    )

    # Mono pitch roof slab (east high), fascia band and warm ceilings.
    roof_cx = hx - 60.0
    rb_c = roof_bottom(roof_cx)
    spawn_box(
        "LakeHouse2_Roof",
        roof_cx,
        hy,
        rb_c,
        rb_c + 18.0,
        1160.0,
        1040.0,
        MATS["roof"],
        pitch=-ROOF_PITCH_DEG,
    )
    for fi, (fx, fy, fsx, fsy) in enumerate(
        (
            (hx - 640.0, hy, 12.0, 1040.0),
            (hx + 520.0, hy, 12.0, 1040.0),
            (roof_cx, hy + 520.0, 1160.0, 12.0),
            (roof_cx, hy - 520.0, 1160.0, 12.0),
        )
    ):
        fz = roof_bottom(fx) + 4.0
        spawn_box(
            f"LakeHouse2_Fascia_{fi}",
            fx,
            fy,
            fz - 16.0,
            fz + 20.0,
            fsx,
            fsy,
            MATS["dark_slat"],
            pitch=-ROOF_PITCH_DEG,
        )
    ceil_cx = hx - 465.0
    spawn_box(
        "LakeHouse2_EaveCeil",
        ceil_cx,
        hy,
        roof_bottom(ceil_cx) - 9.0,
        roof_bottom(ceil_cx) - 1.0,
        350.0,
        980.0,
        MATS["wood_ceil"],
        pitch=-ROOF_PITCH_DEG,
        collision=False,
    )
    spawn_box(
        "LakeHouse2_Ceil",
        hx,
        hy,
        roof_bottom(hx) - 9.0,
        roof_bottom(hx) - 1.0,
        580.0,
        800.0,
        MATS["wood_ceil"],
        pitch=-ROOF_PITCH_DEG,
        collision=False,
    )

    # Interior silhouettes seen through the west glass.
    spawn_box(
        "LakeHouse2_InCabinet",
        hx + 218.0,
        hy - 180.0,
        floor_z,
        floor_z + 72.0,
        96.0,
        340.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "LakeHouse2_InCabinetTop",
        hx + 212.0,
        hy - 180.0,
        floor_z + 72.0,
        floor_z + 80.0,
        110.0,
        356.0,
        MATS["dark_slat"],
    )
    spawn_box(
        "LakeHouse2_InTable",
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
            f"LakeHouse2_InTableLeg_{li}",
            lx,
            ly,
            floor_z,
            floor_z + 70.0,
            14.0,
            14.0,
            MATS["dark_slat"],
        )
    for ci, (cxm, cym) in enumerate(
        (
            (hx - 20.0, hy - 155.0),
            (hx - 20.0, hy + 35.0),
            (hx - 165.0, hy - 60.0),
            (hx + 125.0, hy - 60.0),
        )
    ):
        spawn_box(
            f"LakeHouse2_InChair_{ci}",
            cxm,
            cym,
            floor_z + 40.0,
            floor_z + 48.0,
            62.0,
            54.0,
            MATS["wood_ext"],
        )
    for si in range(9):
        spawn_box(
            f"LakeHouse2_InSlat_{si}",
            hx - 60.0,
            hy - 300.0 + si * 30.0,
            floor_z,
            floor_z + 238.0,
            7.0,
            10.0,
            MATS["dark_slat"],
            collision=False,
        )
    spawn_box(
        "LakeHouse2_InSofaSeat",
        hx - 150.0,
        hy + 235.0,
        floor_z + 34.0,
        floor_z + 56.0,
        190.0,
        80.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "LakeHouse2_InSofaBack",
        hx - 58.0,
        hy + 235.0,
        floor_z + 56.0,
        floor_z + 118.0,
        14.0,
        220.0,
        MATS["wood_ext"],
    )
    spawn_cyl(
        "LakeHouse2_PendantRod",
        hx - 20.0,
        hy - 60.0,
        floor_z + 252.0,
        floor_z + 322.0,
        5.0,
        MATS["dark_slat"],
        collision=False,
    )
    spawn_box(
        "LakeHouse2_PendantGlow",
        hx - 20.0,
        hy - 60.0,
        floor_z + 230.0,
        floor_z + 252.0,
        36.0,
        36.0,
        MATS["lamp_glow"],
        collision=False,
    )

    # Warm interior light: rect wash toward the glass plus two points.
    spawn_rect_light(
        "LakeHouse2_LightRect",
        hx - 170.0,
        hy,
        floor_z + 245.0,
        180.0,
        640.0,
        240.0,
        9.0,
        WARM_2700,
    )
    spawn_point_light(
        "LakeHouse2_LightPendant",
        hx - 20.0,
        hy - 60.0,
        floor_z + 228.0,
        16.0,
        1500.0,
        WARM_2700,
    )
    spawn_point_light(
        "LakeHouse2_LightFire",
        hx + 40.0,
        hy + 200.0,
        floor_z + 90.0,
        10.0,
        1200.0,
        WARM_2700,
    )

    # South entry step and big stone slabs to the north trail junction.
    step_g = island_height(hx + 145.0, hy - 445.0)
    spawn_box(
        "LakeHouse2_EntryStep",
        hx + 145.0,
        hy - 432.0,
        step_g - 16.0,
        floor_z - 10.0,
        190.0,
        76.0,
        MATS["stone"],
    )
    for pi, (px, py, yaw) in enumerate(
        ((hx + 150.0, hy - 500.0, -6.0), (hx + 185.0, hy - 545.0, 12.0))
    ):
        g = island_height(px, py)
        spawn_box(
            f"LakeHouse2_EntryStone_{pi}",
            px,
            py,
            g - 8.0,
            g + 5.0,
            190.0,
            130.0,
            MATS["stone"],
            yaw=yaw,
        )
    log(
        f"house built floor={floor_z:.1f} roofBottomWest={roof_bottom(west_x):.1f} "
        f"roofBottomEast={roof_bottom(east_x):.1f} chimneyTop={floor_z + 480.0:.1f}"
    )


# ------------------------------------------------------------------ Shed rear


def build_shed_rear():
    sx, sy = SHED_POS
    sz = island_height(sx, sy)
    # Segmented back wall (was Shed_WallBack 500 x 284 at sy+215), window
    # opening x sx-85..sx+85 and z sz+120..sz+250, thickness 24 with top
    # and bottom inserted into the roof and floor slabs to seal light leaks.
    wy = sy + 215.0
    spawn_box(
        "Shed_WallBackL",
        sx - 167.5,
        wy,
        sz + 12.0,
        sz + 322.0,
        165.0,
        24.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "Shed_WallBackR",
        sx + 167.5,
        wy,
        sz + 12.0,
        sz + 322.0,
        165.0,
        24.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "Shed_WallBackSill",
        sx,
        wy,
        sz + 12.0,
        sz + 120.0,
        170.0,
        24.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "Shed_WallBackLintel",
        sx,
        wy,
        sz + 250.0,
        sz + 322.0,
        170.0,
        24.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "Shed_BackWin_Glass",
        sx,
        wy,
        sz + 122.0,
        sz + 248.0,
        166.0,
        8.0,
        MATS["frosted"],
        collision=False,
    )
    spawn_box(
        "Shed_BackWin_FrameT",
        sx,
        wy + 14.0,
        sz + 246.0,
        sz + 256.0,
        190.0,
        10.0,
        MATS["dark_slat"],
    )
    spawn_box(
        "Shed_BackWin_FrameB",
        sx,
        wy + 14.0,
        sz + 114.0,
        sz + 124.0,
        190.0,
        10.0,
        MATS["dark_slat"],
    )
    spawn_box(
        "Shed_BackWin_FrameL",
        sx - 90.0,
        wy + 14.0,
        sz + 120.0,
        sz + 250.0,
        10.0,
        10.0,
        MATS["dark_slat"],
    )
    spawn_box(
        "Shed_BackWin_FrameR",
        sx + 90.0,
        wy + 14.0,
        sz + 120.0,
        sz + 250.0,
        10.0,
        10.0,
        MATS["dark_slat"],
    )
    spawn_box(
        "Shed_BackWin_MullV",
        sx,
        wy + 10.0,
        sz + 120.0,
        sz + 250.0,
        7.0,
        8.0,
        MATS["dark_slat"],
        collision=False,
    )
    spawn_box(
        "Shed_BackWin_MullH",
        sx,
        wy + 10.0,
        sz + 181.0,
        sz + 188.0,
        170.0,
        8.0,
        MATS["dark_slat"],
        collision=False,
    )
    spawn_box(
        "Shed_BackWin_SillBoard",
        sx,
        wy + 18.0,
        sz + 108.0,
        sz + 116.0,
        210.0,
        26.0,
        MATS["wood_ext"],
    )
    spawn_rect_light(
        "ShedRear_RectLight",
        sx,
        sy + 110.0,
        sz + 175.0,
        90.0,
        220.0,
        150.0,
        6.0,
        WARM_2700,
    )
    spawn_point_light(
        "ShedRear_PointLight", sx, sy + 60.0, sz + 170.0, 6.0, 1200.0, WARM_2700
    )
    # Front window glow softened to the same warm frosted material + frame.
    front = find_actor("Shed_WindowGlow")
    if front is not None:
        front.static_mesh_component.set_material(0, MATS["frosted"])
        fy = sy - 215.0
        spawn_box(
            "Shed_FrontWin_FrameT",
            sx,
            fy - 10.0,
            sz + 231.0,
            sz + 239.0,
            195.0,
            8.0,
            MATS["dark_slat"],
        )
        spawn_box(
            "Shed_FrontWin_FrameB",
            sx,
            fy - 10.0,
            sz + 106.0,
            sz + 114.0,
            195.0,
            8.0,
            MATS["dark_slat"],
        )
        spawn_box(
            "Shed_FrontWin_MullV",
            sx,
            fy - 9.0,
            sz + 110.0,
            sz + 235.0,
            7.0,
            7.0,
            MATS["dark_slat"],
            collision=False,
        )
        spawn_box(
            "Shed_FrontWin_MullH",
            sx,
            fy - 9.0,
            sz + 169.0,
            sz + 176.0,
            175.0,
            7.0,
            MATS["dark_slat"],
            collision=False,
        )
    log(
        f"shed rear window rebuilt sz={sz:.1f} opening=170x130 frosted=M_Shed_FrostedWarm"
    )


# ------------------------------------------------------- platform rail gap


def rebuild_platform_north_rail():
    cx, cy = PLATFORM_CENTER
    deck_top = island_height(cx, cy) + 300.0
    ry = cy + PLATFORM_SIZE_Y / 2.0 - 8.0

    def rail(label, x0, x1):
        length = x1 - x0
        mx = 0.5 * (x0 + x1)
        spawn_box(
            f"{label}Top",
            mx,
            ry,
            deck_top + 98.0,
            deck_top + 104.0,
            length,
            8.0,
            MATS["dark_slat"],
        )
        spawn_box(
            f"{label}Mid",
            mx,
            ry,
            deck_top + 52.0,
            deck_top + 56.0,
            length,
            5.0,
            MATS["dark_slat"],
            collision=False,
        )
        n = max(2, int(length / 170.0) + 1)
        for pi in range(n):
            t = pi / (n - 1)
            spawn_box(
                f"{label}Post_{pi}",
                x0 + length * t,
                ry,
                deck_top,
                deck_top + 98.0,
                9.0,
                9.0,
                MATS["dark_slat"],
            )

    rail("EastRidge_RailNW", cx - PLATFORM_SIZE_X / 2.0 + 8.0, cx - 150.0)
    rail("EastRidge_RailNE", cx + 150.0, cx + PLATFORM_SIZE_X / 2.0 - 8.0)
    log(f"platform north rail reopened gap 300cm at x={cx:.0f} deckTop={deck_top:.1f}")


# ---------------------------------------------------------------- NorthTrail


def build_north_trail():
    rng = random.Random(20261226)
    samples, total = polyline_samples(NORTH_TRAIL_POINTS, 170.0)
    lamp_every = 850.0
    next_lamp_at = 420.0
    lamp_side = 1.0
    max_grade = 0.0
    prev = None
    min_above_water = 1e18
    for si, (x, y, yaw, along) in enumerate(samples):
        h = island_height(x, y)
        min_above_water = min(min_above_water, h - WATER_Z)
        if prev is not None:
            d = max(1.0, math.hypot(x - prev[0], y - prev[1]))
            max_grade = max(max_grade, abs(h - prev[2]) / d * 100.0)
        prev = (x, y, h)
        lat = 25.0 if si % 2 == 0 else -25.0
        na_x, na_y = -math.sin(math.radians(yaw)), math.cos(math.radians(yaw))
        spawn_box(
            f"NorthTrail_Gravel_{si}",
            x + na_x * lat,
            y + na_y * lat,
            h - 12.0,
            h - 2.0,
            135.0,
            105.0,
            MATS["trail"],
            yaw=yaw + rng.uniform(-4.0, 4.0),
            collision=False,
        )
        spawn_box(
            f"NorthTrail_Stone_{si}",
            x + na_x * lat,
            y + na_y * lat,
            h - 8.0,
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
                f"NorthTrail_LampPost_{si}",
                lx,
                ly,
                lh - 6.0,
                lh + 80.0,
                11.0,
                MATS["dark_slat"],
            )
            spawn_box(
                f"NorthTrail_LampGlow_{si}",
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
                f"NorthTrail_LampLight_{si}", lx, ly, lh + 104.0, 7.0, 650.0, WARM_3000
            )
            lamp_side *= -1.0
            next_lamp_at += lamp_every
    # Rest terrace at the north end of the trail.
    rx, ry = REST_TERRACE_POS
    rg = island_height(rx, ry)
    spawn_box(
        "NorthRest_Terrace", rx, ry, rg - 24.0, rg + 18.0, 440.0, 330.0, MATS["stone"]
    )
    spawn_box(
        "NorthRest_BenchSeat",
        rx - 150.0,
        ry,
        rg + 18.0,
        rg + 62.0,
        58.0,
        300.0,
        MATS["deck"],
    )
    for bi, by in enumerate((ry - 110.0, ry + 110.0)):
        spawn_box(
            f"NorthRest_BenchLeg_{bi}",
            rx - 150.0,
            by,
            rg + 18.0,
            rg + 44.0,
            50.0,
            16.0,
            MATS["wood_ext"],
        )
    spawn_box(
        "NorthRest_BenchBack",
        rx - 112.0,
        ry,
        rg + 80.0,
        rg + 130.0,
        10.0,
        300.0,
        MATS["wood_ext"],
    )
    # Backrest posts run from the stone terrace through behind the seat up
    # into the back board, so nothing floats.
    for pi, py in enumerate((ry - 110.0, ry, ry + 110.0)):
        spawn_box(
            f"NorthRest_BenchPost_{pi}",
            rx - 112.0,
            py,
            rg + 18.0,
            rg + 132.0,
            14.0,
            14.0,
            MATS["wood_ext"],
        )
    spawn_cyl(
        "NorthRest_Stool_0",
        rx + 60.0,
        ry - 100.0,
        rg + 18.0,
        rg + 64.0,
        56.0,
        MATS["wood_ext"],
    )
    spawn_cyl(
        "NorthRest_Stool_1",
        rx + 60.0,
        ry + 100.0,
        rg + 18.0,
        rg + 64.0,
        56.0,
        MATS["wood_ext"],
    )
    spawn_box(
        "NorthRest_SignPost",
        rx + 190.0,
        ry + 120.0,
        rg - 8.0,
        rg + 150.0,
        12.0,
        12.0,
        MATS["dark_slat"],
    )
    spawn_box(
        "NorthRest_SignBoard",
        rx + 190.0,
        ry + 120.0,
        rg + 112.0,
        rg + 134.0,
        115.0,
        26.0,
        MATS["wood_ext"],
        yaw=215.0,
    )
    log(
        f"north trail length={total:.0f} stones={len(samples)} maxGrade={max_grade:.1f}% "
        f"minAboveWater={min_above_water:.0f} restGround={rg:.1f}"
    )
    return total, len(samples), max_grade, min_above_water


# -------------------------------------------------------------- EastRidgeVeg


def dist_to_segment(x, y, ax, ay, bx, by):
    vx, vy = bx - ax, by - ay
    len2 = vx * vx + vy * vy
    t = (
        0.0
        if len2 < 1e-6
        else max(0.0, min(1.0, ((x - ax) * vx + (y - ay) * vy) / len2))
    )
    return math.hypot(x - (ax + vx * t), y - (ay + vy * t))


def in_house_cam_zone(x, y):
    # Wave2Shot0 camera corridor west of the lake house glass.
    if dist_to_segment(x, y, 3060.0, 3350.0, 4310.0, 3800.0) >= 320.0:
        return False
    return math.hypot(x - 3060.0, y - 3350.0) < 750.0


def in_rest_view_zone(x, y):
    # Vista from the north rest terrace toward the shed and the lake.
    if x >= REST_TERRACE_POS[0]:
        return False
    return (
        dist_to_segment(x, y, REST_TERRACE_POS[0], REST_TERRACE_POS[1], -2600.0, 6200.0)
        < 430.0
    )


def veg_rejected(x, y, high):
    h = island_height(x, y)
    if h <= WATER_Z + 40.0 or h > 900.0:
        return True
    if dist_to_polyline(x, y, W1_TRAIL_POINTS) < 150.0:
        return True
    if dist_to_polyline(x, y, NORTH_TRAIL_POINTS) < 150.0:
        return True
    cx, cy = PLATFORM_CENTER
    if (
        abs(x - cx) < PLATFORM_SIZE_X / 2.0 + 90.0
        and abs(y - cy) < PLATFORM_SIZE_Y / 2.0 + 90.0
    ):
        return True
    hx, hy = HOUSE_POS
    if hx - 1150.0 < x < hx + 430.0 and hy - 560.0 < y < hy + 560.0:
        return True
    if math.hypot(x - REST_TERRACE_POS[0], y - REST_TERRACE_POS[1]) < 320.0:
        return True
    if in_house_cam_zone(x, y):
        return True
    if high and in_rest_view_zone(x, y):
        return True
    if high and in_view_wedge(x, y):
        return True
    return False


def veg_point_on_polyline(rng, pts):
    segs = []
    total = 0.0
    for i in range(len(pts) - 1):
        ln = math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1])
        segs.append((pts[i], pts[i + 1], ln, total))
        total += ln
    pick = rng.uniform(0.0, total)
    for (ax, ay), (bx, by), ln, start in segs:
        if start <= pick <= start + ln:
            t = 0.0 if ln < 1e-6 else (pick - start) / ln
            yaw = math.degrees(math.atan2(by - ay, bx - ax))
            off = rng.uniform(160.0, 720.0) * rng.choice((-1.0, 1.0))
            na_x, na_y = -math.sin(math.radians(yaw)), math.cos(math.radians(yaw))
            return ax + (bx - ax) * t + na_x * off, ay + (by - ay) * t + na_y * off
    return pts[0]


def make_ism_group(label, mesh_path, transforms, cast_shadow, collision):
    mesh = unreal.load_asset(mesh_path)
    if mesh is None or not transforms:
        log(f"veg group {label}: mesh missing or empty ({mesh_path})")
        return 0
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


def build_east_ridge_veg():
    rng = random.Random(20261227)
    hx, hy = HOUSE_POS
    cx, cy = PLATFORM_CENTER
    groups = {
        "EastRidgeVeg_Grass1": (
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/Grass_Patch_1.Grass_Patch_1",
            150.0,
            False,
            False,
        ),
        "EastRidgeVeg_Grass2": (
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/Grass_Patch_2.Grass_Patch_2",
            150.0,
            False,
            False,
        ),
        "EastRidgeVeg_Grass3": (
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/Grass_Patch_Long.Grass_Patch_Long",
            170.0,
            False,
            False,
        ),
        "EastRidgeVeg_Bush1": (
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/Bush_1.Bush_1",
            175.0,
            True,
            False,
        ),
        "EastRidgeVeg_ShrubSingle": (
            "/Game/Modular_Rural_Cabin/Meshes/Foliage/Shrubs_1_Single.Shrubs_1_Single",
            160.0,
            True,
            False,
        ),
        "EastRidgeVeg_MossRock": (
            "/Game/CC0Import/models/moss_rocks/StaticMeshes/rock_moss_set_01_rock01.rock_moss_set_01_rock01",
            115.0,
            False,
            True,
        ),
        "EastRidgeVeg_Boulder": (
            "/Game/CC0Import/models/boulder_rock_1/StaticMeshes/boulder_rock_1.boulder_rock_1",
            115.0,
            False,
            True,
        ),
        "EastRidgeVeg_CC0Shrub": (
            "/Game/CC0Import/models/shrub_meadow/StaticMeshes/shrub_03_a.shrub_03_a",
            170.0,
            True,
            False,
        ),
    }
    mesh_info = {}
    for label, (path, target_w, high, _col) in groups.items():
        mesh = unreal.load_asset(path)
        if mesh is None:
            mesh_info[label] = None
            continue
        bb = mesh.get_bounding_box()
        width = max(10.0, bb.max.x - bb.min.x, bb.max.y - bb.min.y)
        mesh_info[label] = (bb.min.z, width)

    def sample_point():
        r = rng.random()
        if r < 0.38:
            return veg_point_on_polyline(rng, W1_TRAIL_POINTS)
        if r < 0.63:
            return veg_point_on_polyline(rng, NORTH_TRAIL_POINTS)
        if r < 0.81:
            ang = rng.uniform(0.0, math.tau)
            rad = rng.uniform(620.0, 1350.0)
            return cx + math.cos(ang) * rad, cy + math.sin(ang) * rad
        ang = rng.uniform(0.0, math.tau)
        rad = rng.uniform(780.0, 1500.0)
        return hx + math.cos(ang) * rad, hy + math.sin(ang) * rad

    targets = {
        "EastRidgeVeg_Grass1": 300,
        "EastRidgeVeg_Grass2": 300,
        "EastRidgeVeg_Grass3": 260,
        "EastRidgeVeg_Bush1": 28,
        "EastRidgeVeg_ShrubSingle": 24,
        "EastRidgeVeg_MossRock": 26,
        "EastRidgeVeg_Boulder": 24,
        "EastRidgeVeg_CC0Shrub": 20,
    }
    total = 0
    for label, (path, target_w, high, collision) in groups.items():
        info = mesh_info.get(label)
        if info is None:
            continue
        min_z, width = info
        transforms = []
        attempts = 0
        while len(transforms) < targets[label] and attempts < targets[label] * 30:
            attempts += 1
            x, y = sample_point()
            if veg_rejected(x, y, high):
                continue
            s = max(0.5, min(2.8, target_w / width * rng.uniform(0.75, 1.3)))
            h = island_height(x, y)
            loc = unreal.Vector(x, y, h - min_z * s - 5.0)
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


# ---------------------------------------------------------------- pine clear


def pine_in_wave2_zone(x, y):
    if dist_to_polyline(x, y, NORTH_TRAIL_POINTS) < 175.0:
        return True
    hx, hy = HOUSE_POS
    if hx - 850.0 < x < hx + 480.0 and hy - 580.0 < y < hy + 580.0:
        return True
    if math.hypot(x - REST_TERRACE_POS[0], y - REST_TERRACE_POS[1]) < 380.0:
        return True
    if in_rest_view_zone(x, y):
        return True
    return False


def clear_pines_wave2():
    removed_total = 0
    for actor in eas.get_all_level_actors():
        if not actor.get_actor_label().startswith("ISM_Pine_"):
            continue
        comps = actor.get_components_by_class(unreal.InstancedStaticMeshComponent)
        if not comps:
            continue
        ism = comps[0]
        doomed = []
        for idx in range(ism.get_instance_count()):
            try:
                t = ism.get_instance_transform(idx, False)
            except Exception:
                continue
            if pine_in_wave2_zone(t.translation.x, t.translation.y):
                doomed.append(idx)
        for idx in sorted(doomed, reverse=True):
            ism.remove_instance(idx)
        if doomed:
            log(f"{actor.get_actor_label()}: cleared {len(doomed)} pines for wave2")
            removed_total += len(doomed)
    return removed_total


def clear_wave2_obstructions():
    lamps = []
    for a in eas.get_all_level_actors():
        if a.get_actor_label().startswith(
            (
                "EastRidge_LampPost_",
                "NorthTrail_LampPost_",
                "EastRidge_PlatformLampPost",
            )
        ):
            loc = a.get_actor_location()
            lamps.append((loc.x, loc.y))

    def near_lamp(x, y, radius=130.0):
        return any(math.hypot(x - lx, y - ly) < radius for lx, ly in lamps)

    stones = []
    for a in eas.get_all_level_actors():
        if a.get_actor_label().startswith(
            ("LakeHouse2_PathStoneW_", "LakeHouse2_EntryStone_")
        ):
            loc = a.get_actor_location()
            stones.append((loc.x, loc.y))

    def near_stone(x, y, radius=110.0):
        return any(math.hypot(x - sx2, y - sy2) < radius for sx2, sy2 in stones)

    removed = 0
    # Wave 1 dressing (fallen logs and stumps) crowding knee lamps.
    for actor in list(eas.get_all_level_actors()):
        if actor.get_actor_label().startswith("EastRidge_Dressing_"):
            loc = actor.get_actor_location()
            if near_lamp(loc.x, loc.y, 140.0):
                lbl0 = actor.get_actor_label()
                eas.destroy_actor(actor)
                removed += 1
                log(f"cleared dressing {lbl0} near lamp")
    high_veg = (
        "EastRidgeVeg_Bush1",
        "EastRidgeVeg_ShrubSingle",
        "EastRidgeVeg_CC0Shrub",
    )
    for actor in eas.get_all_level_actors():
        lbl = actor.get_actor_label()
        is_pine = lbl.startswith("ISM_Pine_")
        is_veg = lbl.startswith("EastRidgeVeg_")
        is_shrub = lbl.startswith("ISM_Shrub")
        is_grass = lbl.startswith("ISM_Grass_")
        if not (is_pine or is_veg or is_shrub or is_grass):
            continue
        comps = actor.get_components_by_class(unreal.InstancedStaticMeshComponent)
        if not comps:
            continue
        ism = comps[0]
        doomed = []
        for idx in range(ism.get_instance_count()):
            try:
                tr = ism.get_instance_transform(idx, False)
            except Exception:
                continue
            px, py = tr.translation.x, tr.translation.y
            bad = False
            if is_pine and (in_rest_view_zone(px, py) or near_lamp(px, py)):
                bad = True
            if is_veg and (in_house_cam_zone(px, py) or near_lamp(px, py)):
                bad = True
            if is_veg and lbl in high_veg and in_rest_view_zone(px, py):
                bad = True
            if is_shrub and (in_rest_view_zone(px, py) or in_house_cam_zone(px, py)):
                bad = True
            if is_grass and in_house_cam_zone(px, py):
                bad = True
            if (is_grass or lbl.startswith("EastRidgeVeg_Grass")) and near_stone(
                px, py
            ):
                bad = True
            if bad:
                doomed.append(idx)
        for idx in sorted(doomed, reverse=True):
            ism.remove_instance(idx)
        if doomed:
            log(f"{lbl}: cleared {len(doomed)} obstruction instances")
            removed += len(doomed)
    return removed


def wave2_counts():
    labels = [a.get_actor_label() for a in eas.get_all_level_actors()]
    veg_instances = 0
    for actor in eas.get_all_level_actors():
        if actor.get_actor_label().startswith("EastRidgeVeg_"):
            for comp in actor.get_components_by_class(
                unreal.InstancedStaticMeshComponent
            ):
                veg_instances += comp.get_instance_count()
    counts = {
        "house": sum(1 for l in labels if l.startswith("LakeHouse2_")),
        "northStones": sum(1 for l in labels if l.startswith("NorthTrail_Stone_")),
        "northAll": sum(
            1 for l in labels if l.startswith(("NorthTrail_", "NorthRest_"))
        ),
        "vegActors": sum(1 for l in labels if l.startswith("EastRidgeVeg_")),
        "vegInstances": veg_instances,
        "shedBack": sum(1 for l in labels if l.startswith("Shed_BackWin_")),
        "mintLeft": sum(1 for l in labels if l.startswith("MintPavilion_")),
        "total": len(labels),
    }
    log("WAVE2_COUNTS " + " ".join(f"{k}={v}" for k, v in counts.items()))
    return counts


def main():
    labels = {a.get_actor_label() for a in eas.get_all_level_actors()}
    last_stone = len(polyline_samples(NORTH_TRAIL_POINTS, 170.0)[0]) - 1
    veg_labels = {
        "EastRidgeVeg_Grass1",
        "EastRidgeVeg_Grass2",
        "EastRidgeVeg_Grass3",
        "EastRidgeVeg_Bush1",
        "EastRidgeVeg_ShrubSingle",
        "EastRidgeVeg_MossRock",
        "EastRidgeVeg_Boulder",
        "EastRidgeVeg_CC0Shrub",
    }
    core_present = (
        "LakeHouse2_Base" in labels
        and "LakeHouse2_Roof" in labels
        and "LakeHouse2_LightRect" in labels
        and "Shed_BackWin_Glass" in labels
        and "ShedRear_RectLight" in labels
        and "Shed_WallBack" not in labels
        and "NorthTrail_Stone_0" in labels
        and f"NorthTrail_Stone_{last_stone}" in labels
        and "NorthRest_Terrace" in labels
        and "EastRidge_RailNWTop" in labels
        and veg_labels.issubset(labels)
    )
    changed = False
    # Mint pavilion cleanup is decoupled from Wave 2 core detection.
    mint_removed = 0
    for actor in list(eas.get_all_level_actors()):
        if actor.get_actor_label().startswith("MintPavilion_"):
            eas.destroy_actor(actor)
            mint_removed += 1
    if mint_removed:
        changed = True
        log(f"removed {mint_removed} leftover MintPavilion actors")
    if core_present:
        log("wave2 actor set already present; verifying clear zones only")
        for lbl in ("Shed_WindowGlow", "Shed_BackWin_Glass"):
            a = find_actor(lbl)
            if (
                a is not None
                and a.static_mesh_component.get_material(0) != MATS["frosted"]
            ):
                a.static_mesh_component.set_material(0, MATS["frosted"])
                changed = True
                log(f"reapplied frosted warm material to {lbl}")
    else:
        exact = wave2_exact_rebuild_labels()
        removed = 0
        for actor in list(eas.get_all_level_actors()):
            lbl = actor.get_actor_label()
            if lbl.startswith(WAVE2_OWNED_PREFIXES) or lbl in exact:
                eas.destroy_actor(actor)
                removed += 1
        log(f"removed {removed} partial wave2 actors before rebuild")
        build_shed_rear()
        build_house()
        rebuild_platform_north_rail()
        build_north_trail()
        build_east_ridge_veg()
        changed = True
    cleared = clear_pines_wave2()
    if cleared:
        changed = True
    log(f"pines cleared this run: {cleared}")
    obstructions = clear_wave2_obstructions()
    if obstructions:
        changed = True
    log(f"obstructions cleared this run: {obstructions}")
    wave2_counts()
    if changed:
        assert unreal.EditorLoadingAndSavingUtils.save_map(world, TARGET), (
            "save_map failed"
        )
        print("WAVE2_EXPANDED saved")
    else:
        print("WAVE2_ALREADY_PRESENT nothing_to_save")


if __name__ == "__main__":
    main()
