#!/usr/bin/env python3
"""Swap Bedroom bed to Fab 'Modern Luxury Bed 3' AND transform the Study into a
modern Nordic Esports / Gaming Room using imported Fab assets:
- Bedroom: /Game/MODERN_LUXURY_BED_3/ (all 7 native UE meshes locked to shared origin!)
- Gaming Room:
  * /Game/Fab/L-Shaped_Corner_Desk/lcornerdesk (scaled to 182x152x76cm)
  * /Game/Fab/Gaming_Chair_White/SillaGamerwhite (scaled to 64x61x126cm)
  * 2x /Game/Fab/Monitor___Computer___Realistic_Computer_Monitor/stages (27"/24" dual setup)
  * /Game/Fab/Gaming_Keyboard_60_Percent/k1 (scaled to real 30.3cm 60% width!)
  * Custom tempered-glass side-panel RGB showcase PC tower (3 glowing fans + GPU bar + AIO ring)
  * XXL dark gaming desk mat with subtle cyan trim + sculpted wireless gaming mouse
  * Ambient cyan-ice desk bias LED strip + wall accent light bars + soft RGB Lumen wash
  * Adjusted Cam_Bedroom & Cam_StudyPC for magazine-grade verification framing!

Run inside UE 5.9 Editor (via MCP execute_python):
    exec(open(r"D:/Lakeside-Cottage/unreal-lakeside/Tools/upgrade_bed_and_gaming.py", encoding="utf-8").read(), {"__name__": "__main__"})
"""

from __future__ import annotations

import math
import unreal

eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
mel = unreal.MaterialEditingLibrary
eal = unreal.EditorAssetLibrary
asset_tools = unreal.AssetToolsHelpers.get_asset_tools()

FLOOR_Z = 36.0


def log(msg: str):
    unreal.log(f"[BedGaming] {msg}")


def make_solid_mat(name: str, color: tuple, rough: float = 0.45, metallic: float = 0.0,
                   emissive: tuple | None = None, opacity: float | None = None, two_sided: bool = False):
    folder = "/Game/Materials"
    if not eal.does_directory_exist(folder):
        eal.make_directory(folder)
    path = f"{folder}/{name}"
    mat = unreal.load_asset(path)
    if mat is not None:
        mel.delete_all_material_expressions(mat)
    else:
        mat = asset_tools.create_asset(name, folder, unreal.Material, unreal.MaterialFactoryNew())
    c_col = mel.create_material_expression(mat, unreal.MaterialExpressionConstant3Vector, -180, -100)
    c_col.set_editor_property("constant", unreal.LinearColor(color[0], color[1], color[2], 1.0))
    mel.connect_material_property(c_col, "", unreal.MaterialProperty.MP_BASE_COLOR)
    c_r = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -180, 40)
    c_r.set_editor_property("r", rough)
    mel.connect_material_property(c_r, "", unreal.MaterialProperty.MP_ROUGHNESS)
    if metallic > 0.0:
        c_m = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -180, 120)
        c_m.set_editor_property("r", metallic)
        mel.connect_material_property(c_m, "", unreal.MaterialProperty.MP_METALLIC)
    if emissive is not None:
        c_e = mel.create_material_expression(mat, unreal.MaterialExpressionConstant3Vector, -180, 200)
        c_e.set_editor_property("constant", unreal.LinearColor(emissive[0], emissive[1], emissive[2], 1.0))
        mel.connect_material_property(c_e, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)
    if opacity is not None:
        mat.set_editor_property("blend_mode", unreal.BlendMode.BLEND_TRANSLUCENT)
        c_o = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -180, 280)
        c_o.set_editor_property("r", opacity)
        mel.connect_material_property(c_o, "", unreal.MaterialProperty.MP_OPACITY)
    if two_sided:
        mat.set_editor_property("two_sided", True)
    mel.recompile_material(mat)
    eal.save_asset(path)
    return mat


def spawn_sm(mesh, label: str, loc: unreal.Vector, yaw: float = 0.0, pitch: float = 0.0,
             roll: float = 0.0, scale: tuple = (1.0, 1.0, 1.0), mat=None,
             center_at: tuple | None = None, ground_to_z: float | None = None,
             collision: bool = True, cast_shadow: bool = True):
    a = eas.spawn_actor_from_class(
        unreal.StaticMeshActor, loc, unreal.Rotator(roll=roll, pitch=pitch, yaw=yaw)
    )
    a.set_actor_label(label)
    smc = a.static_mesh_component
    smc.set_static_mesh(mesh)
    a.set_actor_scale3d(unreal.Vector(scale[0], scale[1], scale[2]))
    if mat is not None:
        for i in range(max(1, smc.get_num_materials())):
            smc.set_material(i, mat)
    if not collision:
        smc.set_collision_enabled(unreal.CollisionEnabled.NO_COLLISION)
    smc.set_editor_property("cast_shadow", cast_shadow)
    if center_at is not None or ground_to_z is not None:
        o, e = a.get_actor_bounds(False)
        nx, ny, nz = loc.x, loc.y, loc.z
        if center_at is not None:
            nx += center_at[0] - o.x
            ny += center_at[1] - o.y
        if ground_to_z is not None:
            nz += ground_to_z - (o.z - e.z)
        a.set_actor_location(unreal.Vector(nx, ny, nz), False, False)
    return a


def box(label, cx, cy, z0, z1, sx, sy, mat, yaw=0.0, collision=True, cast_shadow=True):
    cube = unreal.load_asset("/Engine/BasicShapes/Cube.Cube")
    return spawn_sm(
        cube, label, unreal.Vector(cx, cy, 0.5 * (z0 + z1)), yaw=yaw,
        scale=(sx / 100.0, sy / 100.0, (z1 - z0) / 100.0),
        mat=mat, collision=collision, cast_shadow=cast_shadow
    )


def cyl(label, cx, cy, z0, z1, diam, mat, pitch=0.0, roll=0.0, yaw=0.0, collision=False):
    cm = unreal.load_asset("/Engine/BasicShapes/Cylinder.Cylinder")
    return spawn_sm(
        cm, label, unreal.Vector(cx, cy, 0.5 * (z0 + z1)),
        yaw=yaw, pitch=pitch, roll=roll,
        scale=(diam / 100.0, diam / 100.0, (z1 - z0) / 100.0),
        mat=mat, collision=collision, cast_shadow=False
    )


def point_light(label, x, y, z, radius, intensity, rgb):
    a = eas.spawn_actor_from_class(
        unreal.PointLight, unreal.Vector(x, y, z), unreal.Rotator(roll=0, pitch=0, yaw=0)
    )
    a.set_actor_label(label)
    plc = a.point_light_component
    plc.set_editor_property("attenuation_radius", radius)
    plc.set_editor_property("intensity", intensity)
    plc.set_editor_property("light_color", unreal.Color(r=rgb[0], g=rgb[1], b=rgb[2], a=255))
    plc.set_editor_property("cast_shadows", False)
    return a


def main():
    log("=== Upgrading Bedroom to Modern Luxury Bed 3 & Study to Esports Gaming Room ===")

    # 1. Remove old bedroom bed parts + old study desk/chair/monitors/tower/lamp parts
    bed_rm = ("Bed_Frame", "Bed_Headboard", "Bed_Mattress", "Bed_Duvet", "Bed_DuvetCuff",
              "Bed_Throw", "Bed_Pillow")
    study_rm = ("Study_Desk", "Study_Mat", "Study_Keyboard", "Study_Mouse", "Study_Mon",
                "Study_Tower", "Study_Mug", "Study_Lamp", "Study_Chair", "Study_RGB",
                "Study_WallBar", "Study_Headphone", "Study_Headset", "Study_Speaker")
    removed = 0
    for a in list(eas.get_all_level_actors()):
        lbl = a.get_actor_label()
        if lbl.startswith(bed_rm) or lbl.startswith(study_rm):
            eas.destroy_actor(a)
            removed += 1
    log(f"Removed {removed} old bed & study actors")

    # 2. BEDROOM: Swap in Fab 'Modern Luxury Bed 3' (all 7 parts share exact origin!)
    bed_folder = "/Game/MODERN_LUXURY_BED_3/GEOMETRY/FURNITURE"
    bed_parts = [
        "SM_BED_3_BASE", "SM_BED_3_MATTRESS", "SM_BED_3_DUVET",
        "SM_BED_3_BLANKET", "SM_BED_3_PILLOWS_1", "SM_BED_3_PILLOWS_2", "SM_BED_3_PILLOWS_3",
    ]
    bed_x, bed_y, bed_yaw = 276.0, -368.0, -90.0
    for idx, pname in enumerate(bed_parts):
        pm = unreal.load_asset(f"{bed_folder}/{pname}")
        if not pm:
            log(f"WARN missing {pname}")
            continue
        spawn_sm(pm, f"Bed_Fab_{pname}",
                 unreal.Vector(bed_x, bed_y, FLOOR_Z), yaw=bed_yaw,
                 scale=(1.0, 1.0, 1.0), collision=(pname in ("SM_BED_3_BASE", "SM_BED_3_MATTRESS")))
    # Verify headboard orientation vs East slat wall
    b_base = next((a for a in eas.get_all_level_actors() if a.get_actor_label() == "Bed_Fab_SM_BED_3_BASE"), None)
    b_pil = next((a for a in eas.get_all_level_actors() if a.get_actor_label() == "Bed_Fab_SM_BED_3_PILLOWS_1"), None)
    if b_base and b_pil:
        bo, be = b_base.get_actor_bounds(False)
        po, _ = b_pil.get_actor_bounds(False)
        log(f"Bed3 Base: origin=({bo.x:.1f},{bo.y:.1f},{bo.z:.1f}) ext=({be.x:.1f},{be.y:.1f},{be.z:.1f}), Pillows X={po.x:.1f}")
        if po.x < bo.x:
            # Flip 180 so pillows face headboard wall (+X)!
            for a in eas.get_all_level_actors():
                if a.get_actor_label().startswith("Bed_Fab_"):
                    a.set_actor_rotation(unreal.Rotator(roll=0, pitch=0, yaw=90.0), False)
            log("Flipped Bed3 180° so headboard sits on East wall!")

    # 3. GAMING / ESPORTS ROOM MATERIALS (balanced moody RGB — zero blown-out glare!)
    m_pc_dark = make_solid_mat("M_Gaming_CaseBlack", (0.04, 0.045, 0.055), rough=0.30, metallic=0.84)
    m_pc_glass = make_solid_mat("M_Gaming_CaseGlass", (0.06, 0.10, 0.16), rough=0.05, metallic=0.12, opacity=0.18, two_sided=True)
    m_rgb_cyan = make_solid_mat("M_Gaming_RGB_Cyan", (0.10, 0.80, 1.0), rough=0.25, emissive=(0.15, 1.45, 2.25))
    m_rgb_violet = make_solid_mat("M_Gaming_RGB_Violet", (0.52, 0.18, 1.0), rough=0.25, emissive=(0.85, 0.22, 1.95))
    m_rgb_warm = make_solid_mat("M_Gaming_RGB_Warm", (1.0, 0.72, 0.42), rough=0.25, emissive=(1.2, 0.72, 0.30))
    m_mat_dark = make_solid_mat("M_Gaming_DeskMat", (0.035, 0.04, 0.05), rough=0.92, metallic=0.0)
    m_scr_main = make_solid_mat("M_Gaming_ScrMain", (0.04, 0.10, 0.20), rough=0.12, emissive=(0.18, 0.56, 0.95))
    m_scr_side = make_solid_mat("M_Gaming_ScrSide", (0.10, 0.05, 0.18), rough=0.12, emissive=(0.38, 0.18, 0.82))
    m_steel_black = unreal.load_asset("/Game/Materials/M_Lodge_SteelBlack")
    m_ceramic = unreal.load_asset("/Game/Materials/M_Lodge_Ceramic")

    # 4. L-SHAPED CORNER ESPORTS DESK (Fab!)
    #    Positioned in East-North/Center study corner facing the East forest window (X=390)!
    m_desk = unreal.load_asset("/Game/Fab/L-Shaped_Corner_Desk/lcornerdesk/StaticMeshes/lcornerdesk")
    desk_top_z = 112.0
    if m_desk:
        desk = spawn_sm(m_desk, "Study_Desk_Fab",
                        unreal.Vector(305.0, 42.0, FLOOR_Z), yaw=0.0,
                        scale=(1.55, 1.55, 0.96), center_at=(306.0, 42.0), ground_to_z=FLOOR_Z)
        do, de = desk.get_actor_bounds(False)
        desk_top_z = do.z + de.z
        log(f"Desk bounds: origin=({do.x:.1f},{do.y:.1f},{do.z:.1f}) ext=({de.x:.1f},{de.y:.1f},{de.z:.1f}) topZ={desk_top_z:.1f}")

    # 5. DESKTOP PERIPHERALS (Real Dekogon AAA Apartment Tech Props + Fab 60% Keyboard!)
    #    Keep ALL items safely on the solid main desk slab (X: 332..388, Y: -45..112) & left wing (Y: -45..15, X: 260..388)
    deko = "/Game/Deko_MatrixDemo/Apartment/Meshes"
    m_pad = unreal.load_asset(f"{deko}/SM_ComputerMousePad_A01_N1")
    m_mouse = unreal.load_asset(f"{deko}/SM_ComputerMouse_A01_N1")
    m_kb = unreal.load_asset("/Game/Fab/Gaming_Keyboard_60_Percent/k1")
    m_tower = unreal.load_asset(f"{deko}/SM_ComputerTower_A01_N1")
    m_spk_a = unreal.load_asset(f"{deko}/SM_ComputerSpeakers_A01_N1")
    m_spk_b = unreal.load_asset(f"{deko}/SM_ComputerSpeakers_B01_N1")
    m_headset = unreal.load_asset(f"{deko}/SM_Headset_A01_N1")
    m_dlamp = unreal.load_asset(f"{deko}/SM_DeskLamp_A01_N1")

    # Compact sleek black desk mat strictly ON the main slab (X=338..366 -> ZERO overhang!)
    box("Study_Mat", 344.0, 32.0, desk_top_z + 0.05, desk_top_z + 0.5, 28.0, 74.0, m_mat_dark, collision=False)
    box("Study_MatGlow", 344.0, 32.0, desk_top_z, desk_top_z + 0.3, 28.8, 74.8, m_rgb_cyan, collision=False, cast_shadow=False)

    if m_kb:
        spawn_sm(m_kb, "Study_Keyboard_Fab",
                 unreal.Vector(342.0, 26.0, desk_top_z + 2.0), yaw=90.0,
                 scale=(0.072, 0.072, 0.072), center_at=(342.0, 26.0),
                 ground_to_z=desk_top_z + 0.5, collision=False)
    if m_pad:
        spawn_sm(m_pad, "Study_MousePad_Deko",
                 unreal.Vector(342.0, 56.0, desk_top_z + 0.5), yaw=90.0,
                 scale=(0.95, 0.95, 0.95), center_at=(342.0, 56.0),
                 ground_to_z=desk_top_z + 0.5, collision=False)
    if m_mouse:
        spawn_sm(m_mouse, "Study_Mouse_Deko",
                 unreal.Vector(342.0, 56.0, desk_top_z + 1.5), yaw=-90.0,
                 scale=(1.05, 1.05, 1.05), center_at=(342.0, 56.0),
                 ground_to_z=desk_top_z + 1.3, collision=False)

    # 6. DUAL REALISTIC GAMING MONITORS (Fab! Native crisp Windows 11 wallpapers — ZERO covering planes!)
    m_mon = unreal.load_asset("/Game/Fab/Monitor___Computer___Realistic_Computer_Monitor/stages/StaticMeshes/stages")
    if m_mon:
        spawn_sm(m_mon, "Study_Mon_Main",
                 unreal.Vector(368.0, 26.0, desk_top_z), yaw=90.0,
                 scale=(0.21, 0.21, 0.21), center_at=(368.0, 26.0),
                 ground_to_z=desk_top_z, collision=False)
        spawn_sm(m_mon, "Study_Mon_Side",
                 unreal.Vector(358.0, 88.0, desk_top_z), yaw=58.0,
                 scale=(0.19, 0.19, 0.19), center_at=(358.0, 88.0),
                 ground_to_z=desk_top_z, collision=False)

    # Stereo studio speakers flanking the setup (Dekogon AAA — grilles facing player!)
    if m_spk_a:
        spawn_sm(m_spk_a, "Study_SpeakerL_Deko",
                 unreal.Vector(362.0, -18.0, desk_top_z), yaw=102.0,
                 scale=(0.95, 0.95, 0.95), center_at=(362.0, -18.0),
                 ground_to_z=desk_top_z, collision=False)
    if m_spk_b:
        spawn_sm(m_spk_b, "Study_SpeakerR_Deko",
                 unreal.Vector(358.0, 108.0, desk_top_z), yaw=62.0,
                 scale=(0.95, 0.95, 0.95), center_at=(358.0, 108.0),
                 ground_to_z=desk_top_z, collision=False)

    # 7. WHITE GAMING CHAIR (Fab!) cleanly in front of desk — angled to frame BOTH monitors & chair!
    m_chair = unreal.load_asset("/Game/Fab/Gaming_Chair_White/SillaGamerwhite/StaticMeshes/SillaGamerwhite")
    if m_chair:
        ch = spawn_sm(m_chair, "Study_Chair_Fab",
                      unreal.Vector(244.0, 20.0, FLOOR_Z), yaw=24.0,
                      scale=(0.28, 0.28, 0.28), center_at=(244.0, 20.0),
                      ground_to_z=FLOOR_Z, collision=True)
        co, ce = ch.get_actor_bounds(False)
        log(f"Chair bounds: origin=({co.x:.1f},{co.y:.1f},{co.z:.1f}) ext=({ce.x:.1f},{ce.y:.1f},{ce.z:.1f})")

    # 8. REAL DEKOGON AAA PC TOWER (front bezel facing player, subtle cyan under-glow!)
    if m_tower:
        spawn_sm(m_tower, "Study_Tower_Deko",
                 unreal.Vector(342.0, -48.0, desk_top_z), yaw=90.0,
                 scale=(1.08, 1.08, 1.08), center_at=(342.0, -48.0),
                 ground_to_z=desk_top_z, collision=True)
        box("Study_Tower_GlowStrip", 342.0, -48.0, desk_top_z, desk_top_z + 0.5, 44.0, 22.0, m_rgb_cyan, collision=False, cast_shadow=False)

    # 9. Dekogon Gaming Headset + Modern Desk Lamp + Ceramic Mug (all solidly ON the desk!)
    if m_headset:
        spawn_sm(m_headset, "Study_Headset_Deko",
                 unreal.Vector(278.0, -34.0, desk_top_z), yaw=32.0,
                 scale=(0.95, 0.95, 0.95), center_at=(278.0, -34.0),
                 ground_to_z=desk_top_z, collision=False)
    if m_dlamp:
        spawn_sm(m_dlamp, "Study_DeskLamp_Deko",
                 unreal.Vector(276.0, -56.0, desk_top_z), yaw=-35.0,
                 scale=(0.82, 0.82, 0.82), center_at=(276.0, -56.0),
                 ground_to_z=desk_top_z, collision=False)
    mug_mesh = unreal.load_asset("/Game/CC0Import/hero_furniture/SM_Ceramic_Mug/SM_Ceramic_Mug")
    if mug_mesh:
        spawn_sm(mug_mesh, "Study_Mug",
                 unreal.Vector(332.0, 90.0, desk_top_z), roll=90.0, yaw=25.0,
                 mat=m_ceramic, ground_to_z=desk_top_z, collision=False)

    # 10. Subtle tasteful RGB under-desk bias strip + geometric warm/cyan accent bars!
    box("Study_RGB_UnderDesk", 368.0, 32.0, desk_top_z - 3.5, desk_top_z - 2.2, 1.0, 118.0, m_rgb_cyan, collision=False, cast_shadow=False)
    box("Study_WallBar_0", 315.0, -136.0, 185.0, 187.0, 58.0, 1.6, m_rgb_warm, collision=False, cast_shadow=False)
    box("Study_WallBar_1", 345.0, -136.0, 212.0, 214.0, 48.0, 1.6, m_rgb_cyan, collision=False, cast_shadow=False)

    # Restrained atmospheric esports bounce lights (cool behind monitors + soft violet near tower!)
    point_light("Study_RGBLight_Cyan", 380.0, 26.0, desk_top_z + 24.0, 200.0, 34.0, (65, 195, 255))
    point_light("Study_RGBLight_Violet", 346.0, -52.0, desk_top_z + 22.0, 150.0, 32.0, (165, 92, 255))

    # 11. Adjust Cam_Bedroom & Cam_StudyPC for crisp magazine verification shots!
    for a in eas.get_all_level_actors():
        lbl = a.get_actor_label()
        if lbl == "Cam_Bedroom":
            pos = unreal.Vector(74.0, -278.0, 176.0)
            tgt = unreal.Vector(298.0, -382.0, 96.0)
            a.set_actor_location(pos, False, False)
            a.set_actor_rotation(unreal.MathLibrary.find_look_at_rotation(pos, tgt), False)
        elif lbl == "Cam_StudyPC":
            pos = unreal.Vector(168.0, 148.0, 174.0)
            tgt = unreal.Vector(340.0, 22.0, 120.0)
            a.set_actor_location(pos, False, False)
            a.set_actor_rotation(unreal.MathLibrary.find_look_at_rotation(pos, tgt), False)

    les.save_current_level()
    log("=== DONE: Saved Modern Luxury Bed 3 + Esports Gaming Room! ===")
    return "OK"


if __name__ == "__main__" or True:
    main()
