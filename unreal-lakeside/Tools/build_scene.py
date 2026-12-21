#!/usr/bin/env python3
"""Lakeside Cottage UE 5.9 validation scene builder (UE Editor Python).

Runs INSIDE Unreal Editor (requires UE 5.9 installed; see README.md):

  UnrealEditor-Cmd.exe LakesideCottageUE.uproject ^
    -ExecutePythonScript="Tools/build_scene.py" -- --capture

Flags (after --): --blockout  --capture  --dusk  --night  --benchmark

Design notes:
  * Blueprint-only project: no C++ compile needed to run this.
  * House = imported real mesh (Mint CC0 lake house, or Fab cabin if a
    /Game/Fab import is detected). Primitive blockout boxes are used ONLY
    with --blockout for camera/lighting composition checks, and are
    clearly labeled BLOCKOUT in the Outliner. They are never final art.
  * Terrain sculpting + PCG forest are Phase 2 (need Fab/PCG assets);
    v1 uses a ground plane with CC0 terrain materials + scatter props.
  * Every plugin-dependent step is guarded: failures log warnings and
    the build continues, so a missing Water/PCG plugin never aborts it.
"""

import math
import random
import sys

try:
    import unreal
except ImportError:  # local syntax check outside the editor
    unreal = None

MAP_PATH = "/Game/Maps/Lakeside_Main"
IMPORT_DEST = "/Game/CC0Import"
MINT_SCALE = 8.0  # 1.71m-wide delivered bounds -> ~13.7m house


def log(msg):
    if unreal:
        unreal.log(f"[LakesideUE] {msg}")
    print(f"[LakesideUE] {msg}")


def warn(msg):
    if unreal:
        unreal.log_warning(f"[LakesideUE] {msg}")
    print(f"[LakesideUE][WARN] {msg}", file=sys.stderr)


def actor_subsystem():
    return unreal.get_editor_subsystem(unreal.EditorActorSubsystem)


def spawn(cls_name, label, loc=None, rot=None):
    cls = getattr(unreal, cls_name, None)
    if cls is None:
        warn(f"class unreal.{cls_name} unavailable, skipping {label}")
        return None
    loc = loc or unreal.Vector(0, 0, 0)
    rot = rot or unreal.Rotator(0, 0, 0)
    actor = actor_subsystem().spawn_actor_from_class(cls, loc, rot)
    if actor:
        try:
            actor.set_actor_label(label)
        except Exception:
            pass
    return actor


def find_look_at(frm, to):
    return unreal.MathLibrary.find_look_at_rotation(frm, to)


def new_level():
    les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
    try:
        les.new_level(MAP_PATH)
        log(f"created level {MAP_PATH}")
        return
    except Exception as e:
        warn(f"LevelEditorSubsystem.new_level failed ({e}); trying EditorLevelLibrary")
    try:
        unreal.EditorLevelLibrary.new_level(MAP_PATH)
    except Exception as e:
        warn(f"new_level fallback failed ({e}); building in current level")


def set_prop(obj, names, value):
    """Try several Python property names (UE renames across versions)."""
    for n in names:
        try:
            obj.set_editor_property(n, value)
            return True
        except Exception:
            continue
    return False


def import_assets(file_paths, dest=IMPORT_DEST):
    """Import GLB/textures via AssetImportTask (Interchange for GLB). Returns imported paths."""
    imported = []
    if not file_paths:
        return imported
    task = unreal.AssetImportTask()
    task.set_editor_property("filename", "")  # multi-file mode below
    task.set_editor_property("destination_path", dest)
    task.set_editor_property("automated", True)
    task.set_editor_property("save", True)
    task.set_editor_property("replace_existing", True)
    task.set_editor_property("factory", None)
    # Per-file tasks are more robust than one mega-task for mixed GLB/JPG sets.
    for fp in file_paths:
        t = unreal.AssetImportTask()
        t.set_editor_property("filename", fp)
        t.set_editor_property("destination_path", dest)
        t.set_editor_property("automated", True)
        t.set_editor_property("save", True)
        t.set_editor_property("replace_existing", True)
        try:
            t.set_editor_property("factory", None)
        except Exception:
            pass
        unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([t])
        try:
            imported.extend(list(t.get_editor_property("imported_object_paths")))
        except Exception:
            pass
    log(f"imported {len(imported)} assets -> {dest}")
    return imported


def load_engine_mesh(path):
    return unreal.load_asset(path)


def spawn_static_mesh(mesh_path, label, loc, rot=None, scale=None, material=None):
    mesh = load_engine_mesh(mesh_path)
    actor = spawn("StaticMeshActor", label, loc, rot)
    if not actor or not mesh:
        warn(f"could not spawn {label} from {mesh_path}")
        return None
    try:
        actor.static_mesh_component.set_static_mesh(mesh)
        if scale:
            actor.set_actor_scale3d(scale)
        if material:
            actor.static_mesh_component.set_material(0, material)
    except Exception as e:
        warn(f"{label} setup failed: {e}")
    return actor


def make_pbr_material(name, base_tex, normal_tex=None, rough_tex=None):
    """Create a simple PBR material from imported textures. Best-effort."""
    try:
        tools = unreal.AssetToolsHelpers.get_asset_tools()
        factory = unreal.MaterialFactoryNew()
        mat = tools.create_asset(name, "/Game/Materials", unreal.Material, factory)
        if not mat:
            return None
        mel = unreal.MaterialEditingLibrary
        mel.delete_all_material_expressions(mat)

        def tex_expr(tex_path, x, y, normal=False):
            expr = mel.create_material_expression(
                mat, unreal.MaterialExpressionTextureSample, x, y
            )
            tex = unreal.load_asset(tex_path) if tex_path else None
            if tex:
                expr.set_editor_property("texture", tex)
            if normal:
                try:
                    expr.set_editor_property(
                        "sampler_type", unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL
                    )
                except Exception:
                    pass
            return expr

        b = tex_expr(base_tex, -400, 0)
        mel.connect_material_property(b, "RGB", unreal.MaterialProperty.MP_BASE_COLOR)
        if normal_tex:
            n = tex_expr(normal_tex, -400, 200, normal=True)
            mel.connect_material_property(n, "", unreal.MaterialProperty.MP_NORMAL)
        if rough_tex:
            r = tex_expr(rough_tex, -400, 400)
            mel.connect_material_property(r, "R", unreal.MaterialProperty.MP_ROUGHNESS)
        mel.recompile_material(mat)
        unreal.EditorAssetLibrary.save_asset(mat.get_path_name())
        log(f"material {name} created")
        return mat
    except Exception as e:
        warn(
            f"make_pbr_material({name}) failed: {e}. Create it manually in the editor."
        )
        return None


def configure_sun(mode):
    """mode: day | dusk | night. Returns the directional light actor."""
    sun = spawn("DirectionalLight", "Sun_Main")
    if not sun:
        return None
    comp = (
        sun.light_component
        if hasattr(sun, "light_component")
        else sun.get_component_by_class(unreal.DirectionalLightComponent)
    )
    presets = {
        "day": dict(pitch=-38.0, yaw=-35.0, intensity=6.0, color=None),
        "dusk": dict(pitch=-6.0, yaw=-75.0, intensity=2.2, color=(1.0, 0.62, 0.38)),
        "night": dict(pitch=-55.0, yaw=-35.0, intensity=0.05, color=None),
    }
    p = presets.get(mode, presets["day"])
    sun.set_actor_rotation(unreal.Rotator(p["pitch"], p["yaw"], 0.0), False)
    try:
        comp.set_editor_property("intensity", p["intensity"])
        set_prop(comp, ["atmosphere_sun_light"], True)
        set_prop(comp, ["atmosphere_sun_light_index"], 0)
        if p["color"]:
            c = p["color"]
            comp.set_editor_property(
                "light_color",
                unreal.Color(int(c[0] * 255), int(c[1] * 255), int(c[2] * 255), 255),
            )
    except Exception as e:
        warn(f"sun setup: {e}")
    return sun


def build(flags):
    if unreal is None:
        raise RuntimeError(
            "unreal module not available - run inside UE 5.9 Editor Python"
        )
    new_level()
    mode = "night" if "--night" in flags else ("dusk" if "--dusk" in flags else "day")
    log(f"time of day preset: {mode}")

    # --- Atmosphere & light ---
    spawn("SkyAtmosphere", "Sky_Main")
    configure_sun(mode)
    sky = spawn("SkyLight", "SkyLight_Main")
    if sky:
        try:
            comp = sky.light_component
            set_prop(comp, ["real_time_capture", "real_time_capture_enabled"], True)
            set_prop(comp, ["source_type"], unreal.SourceType.SLS_CAPTURED_SCENE)
        except Exception as e:
            warn(f"skylight setup: {e}")
    fog = spawn("ExponentialHeightFog", "Fog_Main")
    if fog:
        try:
            fc = fog.get_component_by_class(unreal.ExponentialHeightFogComponent)
            fc.set_editor_property("fog_density", 0.008)
            set_prop(fc, ["volumetric_fog", "enable_volumetric_fog"], True)
        except Exception as e:
            warn(f"fog setup: {e}")

    # --- Ground (v1 plane; sculpted Landscape + PCG is Phase 2) ---
    ground_mat = None
    grass = unreal.load_asset(f"{IMPORT_DEST}/terrain_grass_diff")
    if grass:
        ground_mat = make_pbr_material("M_GroundGrass", grass.get_path_name())
    spawn_static_mesh(
        "/Engine/BasicShapes/Plane",
        "Ground_Main",
        unreal.Vector(0, 0, 0),
        scale=unreal.Vector(400, 400, 1),
        material=ground_mat,
    )

    # --- Water (needs Water plugin; guarded) ---
    try:
        wb = getattr(unreal, "WaterBodyLake", None)
        if wb:
            lake = spawn("WaterBodyLake", "Lake_Main", unreal.Vector(-15000, 0, -30))
            log("WaterBodyLake spawned (tune water material/extent in editor)")
        else:
            warn(
                "Water plugin not enabled: no Lake actor. Enable Water plugin, re-run."
            )
    except Exception as e:
        warn(f"water setup: {e}")

    # --- House ---
    house_actor = None
    mint = unreal.load_asset(f"{IMPORT_DEST}/mint_lake_house")
    fab_root = unreal.load_asset("/Game/Fab")
    if mint:
        house_actor = spawn_static_mesh(
            f"{IMPORT_DEST}/mint_lake_house",
            "House_MintCC0",
            unreal.Vector(0, 0, 0),
            rot=unreal.Rotator(0, 180, 0),
            scale=unreal.Vector(MINT_SCALE, MINT_SCALE, MINT_SCALE),
        )
        log(
            "Mint CC0 lake house placed (exterior candidate; interior TBD after screenshot)"
        )
    elif fab_root:
        log(
            "Fab content detected under /Game/Fab - place hero cabin manually or extend this script"
        )
    elif "--blockout" in flags:
        warn("BLOCKOUT mode: grey boxes for composition ONLY, not final art")
        spawn_static_mesh(
            "/Engine/BasicShapes/Cube",
            "BLOCKOUT_HouseBody",
            unreal.Vector(0, 0, 350),
            scale=unreal.Vector(14, 10, 7),
        )
        spawn_static_mesh(
            "/Engine/BasicShapes/Cube",
            "BLOCKOUT_Deck",
            unreal.Vector(-900, 0, 60),
            scale=unreal.Vector(4, 12, 1.2),
        )
    else:
        warn(
            "No house asset imported yet (run fetch + import, or add Fab cabin). "
            "Re-run with --blockout for camera checks."
        )

    # --- Scatter shore props (deterministic; PCG replaces this in Phase 2) ---
    rng = random.Random(42)
    prop_paths = [
        f"{IMPORT_DEST}/{n}"
        for n in ("boulder_rock_1", "boulder_rock_2", "fallen_log", "bush_shrub")
    ]
    for i, pp in enumerate(prop_paths):
        if not unreal.load_asset(pp):
            continue
        for k in range(10):
            x = rng.uniform(-9000, 2000)
            y = rng.uniform(-9000, 9000)
            if abs(x) < 1600 and abs(y) < 1600:
                continue  # keep house clearing clear
            spawn_static_mesh(
                pp,
                f"Prop_{i}_{k}",
                unreal.Vector(x, y, 20),
                rot=unreal.Rotator(0, rng.uniform(0, 360), 0),
                scale=unreal.Vector(
                    rng.uniform(0.8, 2.2), rng.uniform(0.8, 2.2), rng.uniform(0.8, 2.2)
                ),
            )
    log("shore prop scatter done (v1 actors; convert to PCG/HISM in Phase 2)")

    # --- Player start + validation cameras ---
    spawn(
        "PlayerStart",
        "PlayerStart_Main",
        unreal.Vector(2200, 600, 180),
        find_look_at(unreal.Vector(2200, 600, 180), unreal.Vector(-4000, 0, 200)),
    )
    cams = {
        "Cam_HeroExterior": (
            unreal.Vector(-5200, -3200, 1500),
            unreal.Vector(0, 0, 400),
        ),
        "Cam_DeckView": (unreal.Vector(-1800, 0, 320), unreal.Vector(-6000, 0, 150)),
        "Cam_LakeSunset": (unreal.Vector(-11000, 1800, 350), unreal.Vector(0, 0, 400)),
        "Cam_InteriorLiving": (
            unreal.Vector(500, 0, 260),
            unreal.Vector(-5000, 0, 200),
        ),
    }
    for name, (loc, tgt) in cams.items():
        cam = spawn("CineCameraActor", name, loc, find_look_at(loc, tgt))
        if cam:
            try:
                cc = cam.camera_component
                set_prop(cc, ["filmback"], cc.get_editor_property("filmback"))
            except Exception:
                pass
    log(f"cameras: {', '.join(cams.keys())}")

    # --- Save ---
    try:
        unreal.get_editor_subsystem(unreal.LevelEditorSubsystem).save_current_level()
        log(f"saved {MAP_PATH}")
    except Exception as e:
        warn(f"save failed (save manually in editor): {e}")

    if "--capture" in flags:
        capture_shots()
    if "--benchmark" in flags:
        benchmark_hint()
    log("build_scene complete. Open the level, press Play (PIE) to walk around.")


def capture_shots():
    """High-res screenshots of the validation cameras (PIE or editor viewport)."""
    world = unreal.EditorLevelLibrary.get_editor_world()
    names = ["Cam_HeroExterior", "Cam_DeckView", "Cam_LakeSunset", "Cam_InteriorLiving"]
    for n in names:
        actors = unreal.GameplayStatics.get_all_actors_of_class(
            world, unreal.CineCameraActor
        )
        target = next((a for a in actors if a.get_actor_label() == n), None)
        if not target:
            warn(f"capture: {n} not found, skipping")
            continue
        try:
            unreal.SystemLibrary.execute_console_command(world, "HighResShot 1920x1080")
            log(
                f"HighResShot queued for {n} (Saved/Screenshots). "
                "Tip: jump the viewport camera to each CineCameraActor first, "
                "or use Movie Render Queue for exact framing."
            )
        except Exception as e:
            warn(f"capture {n}: {e}")


def benchmark_hint():
    log(
        "BENCHMARK: press Play, run `stat fps` + `stat unit`, then capture a "
        "Unreal Insights trace (MCP PerfToolset when connected). Record avg FPS, "
        "1% low, GPU frame ms, VRAM (Task Manager / nvidia-smi) in docs/VERIFICATION.md."
    )


def main():
    flags = set(sys.argv[1:])
    log(f"flags: {sorted(flags)}")
    build(flags)


if __name__ == "__main__":
    main()
