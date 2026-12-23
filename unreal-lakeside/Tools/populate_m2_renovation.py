#!/usr/bin/env python3
"""Populate M2 renovation interactables in Lakeside_Main.umap (idempotent).

Removes any existing M2_* actors and spawns:
- 1 Trash Bin + 3 Trash props (living entry)
- 4 Dirt stain decals/patches (entry, living, dining, porch) + 1 at Lao Gu's shed
- 2 Repair spots (porch deck, living entry) + 1 at Lao Gu's shed
- 1 Paintable feature wall (6 vertical strips on the living/dining spine wall X=52.2)
- 1 Heavy carry item (firewood rack) + 1 matching install slot near the stone fireplace
- 3 M2 verification CineCameraActors (Cam_M2_Overview, Cam_M2_PaintWall, Cam_M2_PorchRepair)

Also checks and logs any dirty material status without altering unrelated assets.

Run inside UE 5.9 Editor (via MCP execute_python):
    exec(open(r"D:/Lakeside-Cottage/unreal-lakeside/Tools/populate_m2_renovation.py", encoding="utf-8").read(), {"__name__": "__main__"})
"""

from __future__ import annotations

import json
from pathlib import Path

import unreal

PROJ_DIR = unreal.Paths.convert_relative_path_to_full(unreal.Paths.project_dir()).replace("\\", "/")
assert "unreal-lakeside" in PROJ_DIR, f"Wrong project dir: {PROJ_DIR}"

eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
FLOOR_Z = 36.0


def log(msg: str):
    unreal.log(f"[M2Populate] {msg}")


def look_at(frm: unreal.Vector, to: unreal.Vector) -> unreal.Rotator:
    return unreal.MathLibrary.find_look_at_rotation(frm, to)


def load_cls(name: str):
    cls = unreal.load_class(None, f"/Script/LakesideCottageUE.{name}")
    if cls is None:
        raise RuntimeError(f"Failed to load C++ class /Script/LakesideCottageUE.{name}. Did DLL compile?")
    return cls


def clear_previous_m2():
    removed = 0
    for a in list(eas.get_all_level_actors()):
        lbl = a.get_actor_label()
        if lbl.startswith("M2_") or lbl.startswith("Cam_M2_"):
            eas.destroy_actor(a)
            removed += 1
    log(f"Removed {removed} previous M2 actors/cameras")


def spawn_m2_actor(cls_name: str, label: str, loc: tuple, yaw: float = 0.0):
    cls = load_cls(cls_name)
    actor = eas.spawn_actor_from_class(
        cls,
        unreal.Vector(loc[0], loc[1], loc[2]),
        unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw),
    )
    if actor is None:
        raise RuntimeError(f"Failed to spawn {cls_name} as {label}")
    actor.set_actor_label(label)
    actor.set_editor_property("tags", [unreal.Name(label)])
    return actor


def spawn_cam(label: str, frm: tuple, to: tuple, focal_length: float = 22.0):
    fv, tv = unreal.Vector(*frm), unreal.Vector(*to)
    ca = eas.spawn_actor_from_class(unreal.CineCameraActor, fv, look_at(fv, tv))
    ca.set_actor_label(label)
    cc = ca.get_cine_camera_component()
    cc.set_editor_property("current_focal_length", focal_length)
    cc.focus_settings.focus_method = unreal.CameraFocusMethod.DISABLE
    return ca


def apply_mid(comp, mat, rgb: tuple, rough: float | None = None, opacity: float | None = None):
    if comp is None or mat is None:
        return
    mid = comp.create_dynamic_material_instance(0, mat)
    if mid is None:
        return
    mid.set_vector_parameter_value("Color", unreal.LinearColor(rgb[0], rgb[1], rgb[2], 1.0))
    if rough is not None:
        mid.set_scalar_parameter_value("Roughness", rough)
    if opacity is not None:
        mid.set_scalar_parameter_value("Opacity", opacity)
    comp.set_material(0, mid)


def main():
    # 0. Ensure parameterized renovation master materials exist and are compiled
    exec(open(r"D:/Lakeside-Cottage/unreal-lakeside/Tools/create_reno_materials.py", encoding="utf-8").read(), {"__name__": "__main__"})
    mat_solid = unreal.load_asset("/Game/Materials/M_Reno_Solid.M_Reno_Solid")
    mat_dirt = unreal.load_asset("/Game/Materials/M_Reno_Dirt.M_Reno_Dirt")
    clear_previous_m2()

    # 1. Trash bin + 3 trash items near front entry (bin clear of potted plant canopy & dining chair)
    bin_a = spawn_m2_actor("LakesideTrashBinActor", "M2_TrashBin_Living", (-368.0, 150.0, FLOOR_Z))
    for comp in bin_a.get_components_by_class(unreal.StaticMeshComponent):
        nm = comp.get_name()
        if "Rim" in nm:
            apply_mid(comp, mat_solid, (0.18, 0.20, 0.16), rough=0.65)
        else:
            apply_mid(comp, mat_solid, (0.04, 0.045, 0.05), rough=0.62)

    trash_defs = [
        ("M2_Trash_Box1", (-310.0, -168.0, FLOOR_Z + 11.0), 18.0, "旧纸箱", (0.22, 0.13, 0.06), (0.30, 0.24, 0.22)),
        ("M2_Trash_Box2", (-258.0, -148.0, FLOOR_Z + 9.0), -26.0, "拆封木箱", (0.14, 0.08, 0.03), (0.28, 0.26, 0.18)),
        ("M2_Trash_Bag", (-365.0, 26.0, FLOOR_Z + 10.0), 42.0, "废料袋", (0.035, 0.04, 0.045), (0.24, 0.24, 0.20)),
    ]
    for lbl, loc, yaw, item_lbl, rgb, sc in trash_defs:
        a = spawn_m2_actor("LakesideTrashActor", lbl, loc, yaw=yaw)
        a.set_editor_property("ItemLabel", item_lbl)
        a.set_editor_property("TrashColor", unreal.LinearColor(rgb[0], rgb[1], rgb[2], 1.0))
        a.set_editor_property("BaseScale", unreal.Vector(*sc))
        smc = a.get_component_by_class(unreal.StaticMeshComponent)
        if smc:
            smc.set_world_scale3d(unreal.Vector(*sc))
            apply_mid(smc, mat_solid, rgb, rough=0.82)

    # 2. Dirt stain patches (interior + porch + Lao Gu's shed)
    dirt_defs = [
        ("M2_Dirt_Entry", (-312.0, -112.0, FLOOR_Z), (50.0, 42.0, 12.0), (0.06, 0.035, 0.018)),
        ("M2_Dirt_Living", (-222.0, -217.0, FLOOR_Z + 2.0), (48.0, 42.0, 12.0), (0.07, 0.04, 0.02)),
        ("M2_Dirt_Dining", (-178.0, 266.0, FLOOR_Z), (52.0, 44.0, 12.0), (0.055, 0.032, 0.016)),
        ("M2_Dirt_Porch", (-540.0, -120.0, FLOOR_Z), (58.0, 50.0, 12.0), (0.05, 0.028, 0.014)),
    ]
    for lbl, loc, ext, rgb in dirt_defs:
        a = spawn_m2_actor("LakesideDirtActor", lbl, loc)
        a.set_editor_property("StainExtent", unreal.Vector(*ext))
        a.set_editor_property("StainColor", unreal.LinearColor(rgb[0], rgb[1], rgb[2], 1.0))
        for comp in a.get_components_by_class(unreal.StaticMeshComponent):
            comp.set_relative_scale3d(unreal.Vector(ext[0] * 2.2 / 100.0, ext[1] * 2.2 / 100.0, 1.0))
            apply_mid(comp, mat_dirt, rgb, opacity=0.88)

    # 3. Repair spots (deck + entry — clear of patio bench!)
    rep1 = spawn_m2_actor("LakesideRepairSpotActor", "M2_Repair_Deck", (-535.0, -205.0, FLOOR_Z), yaw=90.0)
    rep1.set_editor_property("SpotLabel", "露台翘板")
    rep1.set_editor_property("MaxHits", 3)

    rep2 = spawn_m2_actor("LakesideRepairSpotActor", "M2_Repair_Entry", (-215.0, -20.0, FLOOR_Z), yaw=0.0)
    rep2.set_editor_property("SpotLabel", "玄关地板")
    rep2.set_editor_property("MaxHits", 3)

    # 4. Paintable feature wall on west face of Lodge_Part_SpineMid (X=50.6, Y in [-246, -64])
    wall = spawn_m2_actor("LakesidePaintWallActor", "M2_PaintWall_Living", (50.6, -155.0, FLOOR_Z), yaw=180.0)
    wall.set_editor_property("WallDimensions", unreal.Vector(2.8, 182.0, 224.0))
    wall.set_editor_property("StripCount", 6)
    wall.set_editor_property("UnpaintedColor", unreal.LinearColor(0.28, 0.26, 0.23, 1.0))
    wall.call_method("RebuildWallStrips")

    # 5. Heavy carry firewood rack + matching install slot beside stone fireplace
    slot = spawn_m2_actor("LakesideInstallSlotActor", "M2_CarrySlot_Firewood", (-22.0, -528.0, FLOOR_Z), yaw=0.0)
    slot.set_editor_property("ExpectedCarryTag", "FirewoodRack")
    slot.set_editor_property("SlotLabel", "壁炉旁安装位")
    for comp in slot.get_components_by_class(unreal.StaticMeshComponent):
        apply_mid(comp, mat_solid, (0.06, 0.28, 0.16), rough=0.65)

    carry = spawn_m2_actor("LakesideCarryItemActor", "M2_Carry_Firewood", (-5.0, 238.0, FLOOR_Z), yaw=15.0)
    carry.set_editor_property("CarryTag", "FirewoodRack")
    carry.set_editor_property("ItemLabel", "柴火木架")
    carry.set_editor_property("ItemScale", unreal.Vector(0.66, 0.42, 0.44))
    carry.set_editor_property("ItemColor", unreal.LinearColor(0.10, 0.05, 0.025, 1.0))
    for comp in carry.get_components_by_class(unreal.StaticMeshComponent):
        apply_mid(comp, mat_solid, (0.10, 0.05, 0.025), rough=0.78)

    # 6. First batch at Lao Gu's pier shed if island metadata is present
    meta_path = Path(PROJ_DIR) / "Saved" / "M1Island" / "island_meta.json"
    if meta_path.exists():
        meta = json.loads(meta_path.read_text(encoding="utf-8"))
        sx, sy, sz = meta["shed_pos"]
        # Seat strictly inside Shed_Floor (Y in [sy-230, sy+230]) and doorway opening (X in [sx-95, sx+95])
        sd = spawn_m2_actor("LakesideDirtActor", "M2_Dirt_Shed", (sx - 35.0, sy - 125.0, sz + 26.0))
        sd.set_editor_property("StainExtent", unreal.Vector(46.0, 38.0, 12.0))
        sd.set_editor_property("StainColor", unreal.LinearColor(0.06, 0.035, 0.018, 1.0))
        for comp in sd.get_components_by_class(unreal.StaticMeshComponent):
            comp.set_relative_scale3d(unreal.Vector(46.0 * 2.2 / 100.0, 38.0 * 2.2 / 100.0, 1.0))
            apply_mid(comp, mat_dirt, (0.06, 0.035, 0.018), opacity=0.88)
        sr = spawn_m2_actor("LakesideRepairSpotActor", "M2_Repair_Shed", (sx + 35.0, sy - 165.0, sz + 26.0))
        sr.set_editor_property("SpotLabel", "棚屋门前板")
        log(f"Placed shed renovation targets near ({sx:.0f}, {sy:.0f}, {sz + 26.0:.0f})")

    # 7. Verification cameras for M2 before/after screenshots (clear of doors & slats!)
    spawn_cam("Cam_M2_Overview", (-385.0, -345.0, 198.0), (-95.0, -85.0, 92.0), 19.0)
    spawn_cam("Cam_M2_PaintWall", (-295.0, -155.0, 162.0), (50.6, -155.0, 134.0), 21.0)
    spawn_cam("Cam_M2_PorchRepair", (-755.0, -295.0, 152.0), (-515.0, -170.0, 42.0), 22.0)

    les.save_current_level()
    log("=== DONE: Populated M2 renovation interactables & saved Lakeside_Main.umap ===")


if __name__ == "__main__":
    main()
