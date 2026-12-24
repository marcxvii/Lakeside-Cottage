#!/usr/bin/env python3
"""Generate a realistic tied dark polyethylene trash bag OBJ (and optionally import into UE 5.9).

Authoring conventions:
- Standard right-handed Y-up OBJ in centimeters (UE 5.9 Interchange imports Y-up cleanly to Z-up).
- Resting bottom flattened at Y = 0 so it grounds flush on floors with zero floating.
- Smooth organic silhouette: sagging weighted belly, subtle asymmetric creases,
  cinched gathered neck, twisted tie band, and flared top ruffle/ears.

Usage (system Python):
    python -B unreal-lakeside/Tools/build_trash_bag.py

Import into UE 5.9 headless (after generating OBJ):
    UnrealEditor-Cmd.exe LakesideCottageUE.uproject -run=pythonscript -script=...build_trash_bag.py -- -nullrhi
"""

from __future__ import annotations

import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OBJ_DIR = ROOT / "Assets" / "SourceCC0" / "hero_furniture"
OBJ_PATH = OBJ_DIR / "SM_TrashBag_Tied.obj"


def _add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def _sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _cross(a, b):
    return (
        a[1] * b[2] - a[2] * b[1],
        a[2] * b[0] - a[0] * b[2],
        a[0] * b[1] - a[1] * b[0],
    )


def _norm(v):
    length = math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])
    if length < 1e-9:
        return (0.0, 1.0, 0.0)
    return (v[0] / length, v[1] / length, v[2] / length)


def bag_point(u: float, v: float) -> tuple[float, float, float]:
    """Parametric crinkled tied garbage bag. u in [0, 1] around, v in [0, 1] bottom->top."""
    theta = u * 2.0 * math.pi
    ct, st = math.cos(theta), math.sin(theta)

    # Height profile (0 .. 41 cm)
    total_h = 41.0
    if v < 0.04:
        # Flat resting bottom disc expanding smoothly outward
        t = v / 0.04
        y = 0.0
        r = 12.2 * t
    elif v < 0.72:
        # Heavy sagging filled bag body
        t = (v - 0.04) / 0.68
        y = 28.8 * (t ** 0.92)
        belly = 12.2 + 7.4 * math.sin(t * math.pi * 0.88) * (1.0 - 0.24 * t)
        neck_pull = (t ** 2.6) * 10.6
        r = max(3.6, belly - neck_pull)
    elif v < 0.80:
        # Tightly cinched gathered neck with a subtle tie-collar ridge
        t = (v - 0.72) / 0.08
        y = 28.8 + 3.6 * t
        tie_bump = 0.55 * math.exp(-((t - 0.5) / 0.22) ** 2)
        r = 3.55 - 0.65 * math.sin(t * math.pi) + tie_bump
    elif v < 0.93:
        # Gently flared ruffled collar above tie knot
        t = (v - 0.80) / 0.13
        y = 32.4 + 6.4 * t
        r = 3.2 + 4.4 * (t ** 0.82)
    else:
        # Smooth inward curl closing the top rim without sharp jagged fan seams
        t = (v - 0.93) / 0.07
        y = 38.8 - 2.6 * (t ** 1.4)
        r = 7.6 * (1.0 - 0.86 * (t ** 1.15))

    # Organic sagging asymmetry (filled lump slightly shifted off-center)
    body_w = math.sin(min(1.0, max(0.0, (v - 0.03) / 0.70)) * math.pi)
    sx = 1.0 + 0.09 * math.cos(theta - 0.6) * body_w + 0.05 * math.sin(2.0 * theta + 0.4) * body_w
    sz = 1.0 + 0.07 * math.sin(theta + 1.1) * body_w - 0.04 * math.cos(2.0 * theta - 0.3) * body_w

    # Diagonal tension creases rising toward the gathered knot
    if 0.04 <= v <= 0.80:
        neck_prox = max(0.0, (v - 0.26) / 0.54)
        gather = 0.075 * neck_prox * math.sin(9.0 * theta + 0.45 * v * math.pi)
        gather += 0.050 * neck_prox * math.cos(13.0 * theta - 0.7 * v * math.pi)
        crumple = 0.052 * body_w * math.sin(5.0 * theta + 4.8 * v)
        crumple += 0.034 * body_w * math.cos(7.0 * theta - 6.5 * v)
        crumple += 0.022 * body_w * math.sin(11.0 * theta + 9.2 * v)
        r *= (1.0 + gather + crumple)

    # Soft gathered ruffle + gentle tied ears that fade smoothly toward the inward lip
    if v > 0.80:
        t = min(1.0, (v - 0.80) / 0.13)
        fade = 1.0 if v <= 0.93 else max(0.0, 1.0 - (v - 0.93) / 0.07)
        ruffle = (0.14 * t * math.sin(7.0 * theta + 0.6) + 0.09 * t * math.cos(11.0 * theta - 0.5)) * fade
        ears = 0.22 * (t ** 1.1) * (math.cos(2.0 * theta - 0.35) ** 2) * fade
        r *= (1.0 + ruffle + ears)
        y += (1.3 * (t ** 1.2) * (math.cos(2.0 * theta - 0.35) - 0.2) + 0.45 * t * math.sin(5.0 * theta)) * fade

    # Slight natural lean in the lower belly and opposite tilt at top
    lean_x = 1.6 * body_w - 1.1 * max(0.0, (v - 0.72) / 0.28)
    lean_z = -0.9 * body_w + 0.7 * max(0.0, (v - 0.72) / 0.28)

    x = r * sx * ct + lean_x
    z = r * sz * st + lean_z
    # Soft vertical slump waves on sides (never below floor y=0)
    if v > 0.05 and v < 0.72:
        y += 0.65 * body_w * math.sin(3.0 * theta + 3.0 * v)
    y = max(0.0, min(total_h + 3.5, y))
    return (x, y, z)


def build_bag_mesh(nu: int = 44, nv: int = 34):
    verts: list[tuple[float, float, float]] = []
    uvs: list[tuple[float, float]] = []
    faces: list[tuple[int, int, int]] = []

    # Ring vertices (u wraps cleanly, extra column at u=1 for seamless UV)
    for j in range(nv):
        v = j / (nv - 1)
        for i in range(nu + 1):
            u = i / nu
            verts.append(bag_point(u if i < nu else 0.0, v))
            uvs.append((u * 2.0, v * 2.0))

    cols = nu + 1
    for j in range(nv - 1):
        for i in range(nu):
            a = j * cols + i
            b = a + 1
            c = (j + 1) * cols + i + 1
            d = (j + 1) * cols + i
            # Outward CCW winding in right-handed Y-up
            faces.append((a, d, c))
            faces.append((a, c, b))

    # Close bottom center (fan) and top center (tucked inside the ruffle)
    bot_idx = len(verts)
    verts.append((0.0, 0.0, 0.0))
    uvs.append((0.5, 0.0))
    for i in range(nu):
        a = i
        b = i + 1
        faces.append((bot_idx, a, b))

    top_idx = len(verts)
    verts.append((-0.9, 36.2, 0.6))
    uvs.append((0.5, 1.0))
    top_row = (nv - 1) * cols
    for i in range(nu):
        a = top_row + i
        b = top_row + i + 1
        faces.append((top_idx, b, a))

    # Accumulate smooth vertex normals
    norms = [(0.0, 0.0, 0.0)] * len(verts)
    for i0, i1, i2 in faces:
        p0, p1, p2 = verts[i0], verts[i1], verts[i2]
        fn = _cross(_sub(p1, p0), _sub(p2, p0))
        norms[i0] = _add(norms[i0], fn)
        norms[i1] = _add(norms[i1], fn)
        norms[i2] = _add(norms[i2], fn)

    # Weld normals across the u=0 / u=1 seam
    for j in range(nv):
        l_idx = j * cols
        r_idx = j * cols + nu
        avg = _add(norms[l_idx], norms[r_idx])
        norms[l_idx] = avg
        norms[r_idx] = avg

    norms = [_norm(n) for n in norms]
    return verts, uvs, norms, faces


def write_obj(path: Path):
    path.parent.mkdir(parents=True, exist_ok=True)
    verts, uvs, norms, faces = build_bag_mesh()
    lines = [
        "# Self-authored procedural tied dark trash bag (Lakeside Cottage UE 5.9)",
        "o SM_TrashBag_Tied",
    ]
    for x, y, z in verts:
        # Pure +90 deg X rotation (det +1): maps Y-up to Z-up so UE imports upright with Z in [0, ~44].
        lines.append(f"v {x:.4f} {-z:.4f} {y:.4f}")
    for u, v in uvs:
        lines.append(f"vt {u:.4f} {v:.4f}")
    for nx, ny, nz in norms:
        lines.append(f"vn {nx:.4f} {-nz:.4f} {ny:.4f}")
    for a, b, c in faces:
        lines.append(f"f {a+1}/{a+1}/{a+1} {b+1}/{b+1}/{b+1} {c+1}/{c+1}/{c+1}")
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"Wrote {path} ({len(verts)} verts, {len(faces)} tris)")


def ensure_bag_collision(mesh):
    """Use the mesh bounds for stable pickup rays and simple rigid-body throwing."""
    import unreal
    smes = unreal.get_editor_subsystem(unreal.StaticMeshEditorSubsystem)
    body = mesh.get_editor_property('body_setup')
    if body is None:
        raise RuntimeError('Bag mesh has no body setup')
    if smes is not None:
        smes.remove_collisions(mesh)
        result = smes.add_simple_collisions(mesh, unreal.ScriptingCollisionShapeType.BOX)
        if result < 0:
            raise RuntimeError('Failed to build bag box collision')
    else:
        bounds = mesh.get_bounding_box()
        size = bounds.max - bounds.min
        box = unreal.KBoxElem()
        box.set_editor_property('center', (bounds.min + bounds.max) * 0.5)
        for axis, value in zip(('x', 'y', 'z'), (size.x, size.y, size.z)):
            box.set_editor_property(axis, max(4.0, value))
        agg = body.get_editor_property('agg_geom')
        agg.set_editor_property('convex_elems', [])
        agg.set_editor_property('box_elems', [box])
        agg.set_editor_property('sphere_elems', [])
        agg.set_editor_property('sphyl_elems', [])
        body.set_editor_property('agg_geom', agg)
    body.set_editor_property('collision_trace_flag', unreal.CollisionTraceFlag.CTF_USE_SIMPLE_AND_COMPLEX)
    if not unreal.EditorAssetLibrary.save_loaded_asset(mesh):
        raise RuntimeError('Failed to save bag collision')


def import_into_ue(obj_path: Path):
    import unreal

    dest_pkg = "/Game/Meshes"
    asset_name = "SM_TrashBag_Tied"

    task = unreal.AssetImportTask()
    task.filename = str(obj_path)
    task.destination_path = dest_pkg
    task.destination_name = asset_name
    task.automated = True
    task.replace_existing = True
    task.save = True

    opts = unreal.FbxImportUI()
    opts.import_mesh = True
    opts.import_textures = False
    opts.import_materials = False
    opts.import_as_skeletal = False
    opts.static_mesh_import_data.combine_meshes = True
    opts.static_mesh_import_data.generate_lightmap_u_vs = True
    opts.static_mesh_import_data.auto_generate_collision = True
    opts.static_mesh_import_data.normal_import_method = unreal.FBXNormalImportMethod.FBXNIM_IMPORT_NORMALS
    task.options = opts

    unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
    mesh_path = f"{dest_pkg}/{asset_name}.{asset_name}"
    mesh = unreal.load_asset(mesh_path)
    if mesh is None:
        raise RuntimeError(f"Failed to import {mesh_path}")

    # Assign a dark polyethylene material instance (M_Reno_Solid base)
    base_mat = unreal.load_asset("/Game/Materials/M_Reno_Solid.M_Reno_Solid")
    if base_mat is not None:
        mi_path = "/Game/Materials/MI_TrashBag_Dark"
        mi = unreal.load_asset(mi_path)
        if mi is None:
            factory = unreal.MaterialInstanceConstantFactoryNew()
            mi = unreal.AssetToolsHelpers.get_asset_tools().create_asset(
                "MI_TrashBag_Dark", "/Game/Materials", unreal.MaterialInstanceConstant, factory
            )
        mi.set_editor_property("parent", base_mat)
        unreal.MaterialEditingLibrary.set_material_instance_vector_parameter_value(
            mi, "Color", unreal.LinearColor(0.020, 0.022, 0.026, 1.0)
        )
        unreal.MaterialEditingLibrary.set_material_instance_scalar_parameter_value(
            mi, "Roughness", 0.54
        )
        unreal.EditorAssetLibrary.save_loaded_asset(mi)
        mesh.set_material(0, mi)

    ensure_bag_collision(mesh)

    bb = mesh.get_bounding_box()
    size = bb.max - bb.min
    body = mesh.get_editor_property("body_setup")
    agg = body.get_editor_property("agg_geom") if body else None
    prims = (
        len(agg.get_editor_property("convex_elems")) + len(agg.get_editor_property("box_elems"))
        if agg
        else 0
    )
    unreal.log(
        f"TRASHBAG_IMPORTED path={mesh_path} min=({bb.min.x:.2f},{bb.min.y:.2f},{bb.min.z:.2f}) "
        f"max=({bb.max.x:.2f},{bb.max.y:.2f},{bb.max.z:.2f}) "
        f"size=({size.x:.2f},{size.y:.2f},{size.z:.2f}) "
        f"tris={mesh.get_num_triangles(0)} simple_prims={prims}"
    )


if __name__ == "__main__":
    try:
        import unreal  # noqa: F401
        in_ue = True
    except ImportError:
        in_ue = False

    if not in_ue:
        write_obj(OBJ_PATH)
    else:
        if not OBJ_PATH.exists():
            write_obj(OBJ_PATH)
        import_into_ue(OBJ_PATH)
