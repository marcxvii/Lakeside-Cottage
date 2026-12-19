"""Build rigged character meshes with Python 3.11, bpy==4.3.0 and numpy<2.

Characters are modelled in Godot coordinates (X right, Y up, Z forward) and
converted to Blender's Z-up frame on export. Each GLB carries a single skinned
mesh, an armature, vertex colours (RGB finish tint, A short-range occlusion)
and box-projected UVs in metres. The runtime assigns its own PBR materials by
surface name and poses bones procedurally.

Run from the repository root:
    python tools/build_characters.py
"""

from math import atan2, cos, pi, radians, sin, sqrt, tau
from pathlib import Path

import bpy
import bmesh
from mathutils import Euler, Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[1] / "godot-lakeside"
OUT = ROOT / "assets/models/characters"


def g2b(p):
    """Godot (x, y, z) -> Blender (x, -z, y)."""
    return (p[0], -p[2], p[1])


def _srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hexcol(text):
    """Hex sRGB -> linear vertex tint so the engine renders the intended colour."""
    text = text.lstrip("#")
    return tuple(_srgb_to_linear(int(text[i:i + 2], 16) / 255.0) for i in (0, 2, 4))


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(a[i] * (1.0 - t) + b[i] * t for i in range(3))


def sstep(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


def norm_weights(w):
    w = {k: v for k, v in w.items() if v > 0.004}
    total = sum(w.values())
    if total <= 0.0:
        return {"Root": 1.0}
    items = sorted(w.items(), key=lambda kv: -kv[1])[:4]
    total = sum(v for _, v in items)
    return {k: v / total for k, v in items}


class MeshData:
    def __init__(self):
        self.v = []
        self.vw = []
        self.f = []
        self.fmat = []
        self.fcol = []
        self.fsmooth = []

    def vert(self, p, w):
        self.v.append((float(p[0]), float(p[1]), float(p[2])))
        self.vw.append(norm_weights(w if isinstance(w, dict) else {w: 1.0}))
        return len(self.v) - 1

    def face(self, ids, mat, col, smooth=True):
        self.f.append(tuple(ids))
        self.fmat.append(mat)
        self.fcol.append(col)
        self.fsmooth.append(smooth)


def frames(path, ref=(1.0, 0.0, 0.0)):
    pts = [Vector(p) for p in path]
    n = len(pts)
    tangents = []
    for i in range(n):
        if i == 0:
            t = pts[1] - pts[0]
        elif i == n - 1:
            t = pts[-1] - pts[-2]
        else:
            t = pts[i + 1] - pts[i - 1]
        tangents.append(t.normalized())
    r = Vector(ref)
    if abs(tangents[0].dot(r)) > 0.92:
        r = Vector((0.0, 0.0, 1.0))
    side = (r - tangents[0] * r.dot(tangents[0])).normalized()
    out = []
    for t in tangents:
        side = (side - t * side.dot(t)).normalized()
        up = t.cross(side).normalized()
        out.append((t, side, up))
    return out


def tube(md, path, radii, sides, weights, mat, col, ref=(1.0, 0.0, 0.0),
         caps=True, col_fn=None, arc=None, smooth=True, power=2.0):
    """Loft an elliptical tube along a Godot-space polyline.

    radii: scalar, (rx, ry) or list per ring.
    weights: dict, list per ring, or callable(ring, angle, pos).
    col_fn: callable(ring, angle, pos) -> rgb override.
    arc: (a0, a1) in radians for an open shell around the tube.
    """
    n = len(path)
    fr = frames(path, ref)
    cols = sides if arc is None else sides + 1
    if arc is None:
        angles = [tau * j / sides for j in range(sides)]
    else:
        a0, a1 = arc
        angles = [a0 + (a1 - a0) * j / sides for j in range(cols)]
    grid = []
    for i in range(n):
        ring = []
        t, s, u = fr[i]
        r = radii[i] if isinstance(radii, (list, tuple)) and len(radii) == n and isinstance(radii[0], (list, tuple)) else radii
        if isinstance(radii, (list, tuple)) and len(radii) == n and not isinstance(radii[0], (list, tuple)):
            r = radii[i]
        rx, ry = (r, r) if isinstance(r, (int, float)) else r
        for j, a in enumerate(angles):
            ca, sa = cos(a), sin(a)
            if power != 2.0:
                ca = (1.0 if ca >= 0 else -1.0) * abs(ca) ** (2.0 / power)
                sa = (1.0 if sa >= 0 else -1.0) * abs(sa) ** (2.0 / power)
            p = Vector(path[i]) + s * (rx * ca) + u * (ry * sa)
            if callable(weights):
                w = weights(i, a, p)
            elif isinstance(weights, list):
                w = weights[i]
            else:
                w = weights
            ring.append(md.vert(p, w))
        grid.append(ring)
    seg_count = cols if arc is None else cols - 1
    for i in range(n - 1):
        for j in range(seg_count):
            j2 = (j + 1) % cols if arc is None else j + 1
            ids = (grid[i][j], grid[i][j2], grid[i + 1][j2], grid[i + 1][j])
            a = angles[j]
            am = angles[j] + (angles[j2] - angles[j]) * 0.5 if arc is not None else a + pi / sides
            pos = (Vector(path[i]) + Vector(path[i + 1])) * 0.5
            c = col_fn(i, am, pos) if col_fn else col
            md.face(ids, mat, c, smooth)
    if caps and arc is None:
        for end, i in ((0, 0), (1, n - 1)):
            ring = grid[i]
            center_w = weights(i, 0.0, Vector(path[i])) if callable(weights) else (weights[i] if isinstance(weights, list) else weights)
            c = md.vert(path[i], center_w)
            for j in range(sides):
                j2 = (j + 1) % sides
                c0 = col_fn(i, angles[j], Vector(path[i])) if col_fn else col
                ids = (c, ring[j2], ring[j]) if end == 0 else (c, ring[j], ring[j2])
                md.face(ids, mat, c0, smooth)
    return grid


def sphere(md, center, radii, weights, mat, col, segs=16, rings=10, col_fn=None, rot=None):
    c = Vector(center)
    rx, ry, rz = radii if isinstance(radii, (list, tuple)) else (radii, radii, radii)
    mat3 = Euler(rot, "XYZ").to_matrix() if rot else None
    grid = []
    for i in range(rings + 1):
        phi = -pi / 2 + pi * i / rings
        row = []
        for j in range(segs):
            th = tau * j / segs
            d = Vector((rx * cos(phi) * cos(th), ry * sin(phi), rz * cos(phi) * sin(th)))
            if mat3:
                d = mat3 @ d
            p = c + d
            w = weights(p) if callable(weights) else weights
            row.append(md.vert(p, w))
        grid.append(row)
    for i in range(rings):
        for j in range(segs):
            j2 = (j + 1) % segs
            ids = (grid[i][j], grid[i + 1][j], grid[i + 1][j2], grid[i][j2])
            p = Vector(center) + Vector((0.0, 0.0, 0.0))
            c0 = col_fn(i / rings, j / segs, ids) if col_fn else col
            md.face(ids, mat, c0, True)
    return grid


def add_bm(md, bm, weights, mat, col, smooth=False, col_fn=None):
    bm.verts.ensure_lookup_table()
    bm.normal_update()
    idx = {}
    for v in bm.verts:
        p = Vector(v.co)
        w = weights(p) if callable(weights) else weights
        idx[v.index] = md.vert(p, w)
    for f in bm.faces:
        ids = tuple(idx[v.index] for v in f.verts)
        c0 = col_fn(f.calc_center_median()) if col_fn else col
        md.face(ids, mat, c0, smooth)
    bm.free()


def rbox(md, size, center, bevel, weights, mat, col, rot=None, segments=2, smooth=True, col_fn=None):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(bevel, min(size) * 0.45),
                        segments=segments, affect="EDGES", profile=0.55, clamp_overlap=True)
    m = Matrix.Translation(Vector(center))
    if rot:
        m = m @ Euler(rot, "XYZ").to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    add_bm(md, bm, weights, mat, col, smooth, col_fn)


def chain_weights(bones, t):
    """Blend between consecutive bone names along a chain by t in [0, 1]."""
    if len(bones) == 1:
        return {bones[0]: 1.0}
    x = max(0.0, min(0.9999, t)) * (len(bones) - 1)
    i = int(x)
    f = x - i
    return {bones[i]: 1.0 - f, bones[i + 1]: f}


# ---------------------------------------------------------------------------
# Export
# ---------------------------------------------------------------------------

def bake_and_export(name, md, bones):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene

    # Convert all vertices into Blender's Z-up space and build the mesh.
    verts = [g2b(p) for p in md.v]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], md.f)
    mesh.update()
    mats = []
    slots = {}
    for m in md.fmat:
        if m not in slots:
            slots[m] = len(slots)
            bm = bpy.data.materials.new(m)
            mats.append(bm)
    for m in mats:
        mesh.materials.append(m)
    for poly, mat, col, smooth in zip(mesh.polygons, md.fmat, md.fcol, md.fsmooth):
        poly.material_index = slots[mat]
        poly.use_smooth = smooth

    # Vertex normals (Blender) for AO rays and UV projection axes.
    normals = [Vector(n.vector).normalized() for n in mesh.vertex_normals]
    bm = bmesh.new()
    bm.from_mesh(mesh)
    tree = BVHTree.FromBMesh(bm)
    shade = []
    for i, v in enumerate(bm.verts):
        n = normals[i]
        tangent = n.orthogonal().normalized()
        bitangent = n.cross(tangent)
        origin = v.co + n * 0.003
        hits = 0
        for k in range(5):
            a = tau * k / 5.0
            d = n * 0.58 + tangent * cos(a) + bitangent * sin(a)
            if tree.ray_cast(origin, d, 0.115)[0] is not None:
                hits += 1
        shade.append(1.0 - 0.135 * hits)
    bm.free()

    mesh.uv_layers.new(name="UVMap")
    mesh.color_attributes.new(name="Color", type="BYTE_COLOR", domain="CORNER")
    # Re-fetch layer views after both allocations; adding a custom layer can reallocate mesh data.
    uv_layer = mesh.uv_layers["UVMap"]
    col_layer = mesh.color_attributes["Color"]
    loop_verts = [l.vertex_index for l in mesh.loops]
    loop_colors = [None] * len(mesh.loops)
    for poly, col in zip(mesh.polygons, md.fcol):
        axis = max(range(3), key=lambda k: abs(poly.normal[k]))
        for li in poly.loop_indices:
            co = mesh.vertices[loop_verts[li]].co
            u, w = ((co.y, co.z), (co.x, co.z), (co.x, co.y))[axis]
            loop_colors[li] = (u, w, col, shade[loop_verts[li]])
    for li, item in enumerate(loop_colors):
        if item is None:
            continue
        uv_layer.data[li].uv = (item[0], item[1])
        col_layer.data[li].color = (item[2][0], item[2][1], item[2][2], item[3])
    mesh.color_attributes.active_color_index = 0
    mesh.color_attributes.render_color_index = 0

    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)

    arm_data = bpy.data.armatures.new(name + "_rig")
    arm_obj = bpy.data.objects.new(name + "_rig", arm_data)
    scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    arm_obj.select_set(True)
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    edit = {}
    for bn, head, tail, parent in bones:
        b = arm_data.edit_bones.new(bn)
        b.head = Vector(g2b(head))
        b.tail = Vector(g2b(tail))
        if parent:
            b.parent = edit[parent]
            b.use_connect = False
        edit[bn] = b
    bpy.ops.object.mode_set(mode="OBJECT")

    bone_names = {b[0] for b in bones}
    groups = {}
    for w in md.vw:
        for bn in w:
            if bn not in bone_names:
                raise ValueError(f"{name}: vertex weight references unknown bone {bn}")
            if bn not in groups:
                groups[bn] = obj.vertex_groups.new(name=bn)
    for vi, w in enumerate(md.vw):
        for bn, val in w.items():
            groups[bn].add([vi], val, "REPLACE")

    obj.parent = arm_obj
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj

    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    arm_obj.select_set(True)
    OUT.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
            filepath=str(OUT / (name + ".glb")),
            export_format="GLB",
            use_selection=True,
            export_vertex_color="ACTIVE",
            export_materials="EXPORT",
            export_skins=True,
            export_animations=False,
            export_yup=True,
        )
    tris = sum(len(p.vertices) - 2 for p in mesh.polygons)
    print(f"EXPORTED {name}.glb verts={len(mesh.vertices)} faces={len(mesh.polygons)} tris={tris} bones={len(bones)}")


# ---------------------------------------------------------------------------
# First-person right arm + hand (camera space: +X right, +Y up, -Z forward)
# Grip origin (0, 0, 0) sits on the held handle axis.
# ---------------------------------------------------------------------------

def build_fp_arm():
    """Gripping right arm. The held handle runs along camera-space Y through the origin."""
    md = MeshData()
    skin = "#c79a7a"
    skin_dark = "#a57658"
    sleeve = "#4d5347"
    cuff = "#3f443b"
    SK, SD = hexcol(skin), hexcol(skin_dark)

    wrist = Vector((0.066, -0.012, 0.090))
    knuckle = Vector((0.040, 0.0, -0.032))
    elbow = Vector((0.190, -0.235, 0.250))

    bones = [
        ("Forearm", elbow, wrist, None),
        ("Hand", wrist, knuckle, "Forearm"),
    ]

    # Palm: loft from wrist toward the knuckle row, broader across the fingers.
    palm_path = [wrist, (0.058, -0.006, 0.052), (0.049, -0.001, 0.010), knuckle]
    palm_r = [(0.028, 0.031), (0.023, 0.040), (0.020, 0.045), (0.016, 0.044)]
    palm_w = [
        {"Hand": 0.5, "Forearm": 0.5},
        {"Hand": 0.9, "Forearm": 0.1},
        {"Hand": 1.0},
        {"Hand": 1.0},
    ]
    tube(md, palm_path, palm_r, 14, palm_w, "Skin", SK,
         col_fn=lambda i, a, p: mix(SK, SD, max(0.0, -sin(a)) * 0.26), power=2.8)
    # Knuckle ridge along the finger roots and the heel of the hand.
    sphere(md, (0.037, 0.000, -0.033), (0.014, 0.044, 0.015), "Hand", "Skin", SD, 14, 8)
    sphere(md, (0.052, 0.030, 0.038), (0.016, 0.022, 0.024), {"Hand": 0.85, "Forearm": 0.15}, "Skin", SK, 12, 8)

    # Forearm skin from wrist to the rolled cuff.
    arm_path = [wrist, (0.082, -0.028, 0.130), (0.100, -0.052, 0.170)]
    tube(md, arm_path, [(0.027, 0.030), (0.031, 0.033), (0.035, 0.036)], 14,
         [{"Hand": 0.3, "Forearm": 0.7}, {"Forearm": 1.0}, {"Forearm": 1.0}], "Skin", SK)
    # Sleeve from the cuff past the elbow.
    slv_path = [(0.078, -0.022, 0.128), (0.085, -0.032, 0.142), (0.104, -0.064, 0.176),
                (0.132, -0.118, 0.218), (0.163, -0.186, 0.270), (0.190, -0.250, 0.320)]
    tube(md, slv_path, [(0.040, 0.042), (0.041, 0.043), (0.046, 0.048), (0.053, 0.055),
                        (0.058, 0.060), (0.060, 0.062)], 16, "Forearm", "Sleeve", hexcol(sleeve),
         col_fn=lambda i, a, p: mix(hexcol(sleeve), hexcol("#3a3f35"), 0.35 * max(0.0, -sin(a)) + 0.12 * max(0.0, cos(a * 2.0))))
    # Ribbed knit cuff.
    cuff_path = [(0.073, -0.015, 0.116), (0.078, -0.022, 0.128), (0.084, -0.030, 0.141)]
    tube(md, cuff_path, [(0.037, 0.039), (0.0435, 0.0455), (0.0435, 0.0455)], 20,
         "Forearm", "Cuff", hexcol(cuff),
         col_fn=lambda i, a, p: mix(hexcol(cuff), hexcol("#2f332c"), 0.5 if int((a / tau) * 20.0) % 2 == 0 else 0.0))

    # Fingers wrap around the handle at the origin (radius ~0.021).
    grip = {
        "Index": (0.032, 0.076, 0.0094, -50.0, -198.0),
        "Middle": (0.011, 0.083, 0.0096, -46.0, -202.0),
        "Ring": (-0.010, 0.078, 0.0092, -50.0, -196.0),
        "Pinky": (-0.031, 0.064, 0.0080, -56.0, -186.0),
    }
    for fname, (fy, length, rad, a0, a1) in grip.items():
        # Four joints along a spiral around the handle axis, slightly convergent.
        angles = [a0, a0 + (a1 - a0) * 0.36, a0 + (a1 - a0) * 0.72, a1]
        radii = [0.046, 0.0365, 0.034, 0.0345]
        pts = []
        for k, (ang, rr) in enumerate(zip(angles, radii)):
            ta = radians(ang)
            fan_y = fy * (1.0 - 0.18 * k)
            pts.append(Vector((rr * cos(ta), fan_y, rr * sin(ta))))
        bones.append((f"{fname}1", pts[0], pts[1], "Hand"))
        bones.append((f"{fname}2", pts[1], pts[2], f"{fname}1"))
        bones.append((f"{fname}3", pts[2], pts[3], f"{fname}2"))
        path = [pts[0], pts[0].lerp(pts[1], 0.24), pts[0].lerp(pts[1], 0.72), pts[1],
                pts[1].lerp(pts[2], 0.55), pts[2], pts[2].lerp(pts[3], 0.55), pts[3]]
        rr = [(rad, rad * 1.06), (rad * 1.02, rad * 1.05), (rad, rad * 1.02), (rad * 1.04, rad * 1.0),
              (rad * 0.98, rad * 0.94), (rad * 0.96, rad * 0.92), (rad * 0.9, rad * 0.86), (rad * 0.72, rad * 0.68)]
        ww = [{"Hand": 0.5, f"{fname}1": 0.5}, {f"{fname}1": 1.0}, {f"{fname}1": 1.0}, {f"{fname}1": 0.5, f"{fname}2": 0.5},
              {f"{fname}2": 0.85, f"{fname}1": 0.15}, {f"{fname}2": 0.55, f"{fname}3": 0.45},
              {f"{fname}3": 0.85, f"{fname}2": 0.15}, {f"{fname}3": 1.0}]

        def finger_col(i, a, p, rad=rad):
            axis = Vector((0.0, p.y, 0.0))
            outward = (p - axis)
            # Inner palm side toward the handle is shaded slightly darker.
            d = outward.normalized().dot(Vector((1.0, 0.0, 0.0))) if outward.length > 1e-5 else 0.0
            shade = 0.30 * max(0.0, -d) if False else 0.26 * max(0.0, outward.normalized().dot(Vector((1.0, 0.0, 0.0))) * -0.0 + 0.6 * (1.0 if i in (5, 6) and (i % 2 == 1) else 0.0))
            return mix(SK, SD, 0.18 + 0.22 * (0.5 - 0.5 * (outward.normalized().dot(Vector((0.6, 0.6, -0.5)).normalized()))))

        tube(md, path, rr, 10, ww, "Skin", SK, ref=(0.0, 1.0, 0.0), col_fn=finger_col, caps=True)
        # Fingernail: small, near-skin tone, tucked onto the outer face of the last joint.
        out = Vector((pts[3].x, 0.0, pts[3].z)).normalized()
        nail_c = pts[3].lerp(pts[2], 0.30) + out * (rad * 0.72)
        sphere(md, nail_c, (0.0022, rad * 0.52, 0.0064), f"{fname}3", "Nail", hexcol("#d9b59c"), 8, 6)
        sphere(md, pts[3], (rad * 0.74, rad * 0.74, rad * 0.74), f"{fname}3", "Skin", SD, 8, 6)

    # Thumb wraps over the back of the handle from the heel of the hand.
    t_path = [(0.054, 0.036, 0.048), (0.034, 0.050, 0.054), (0.006, 0.048, 0.046),
              (-0.016, 0.038, 0.034), (-0.024, 0.024, 0.020), (-0.022, 0.012, 0.012)]
    trad = 0.0124
    t_radii = [(trad, trad * 1.05), (trad, trad), (trad * 0.97, trad * 0.97), (trad * 0.92, trad * 0.92),
               (trad * 0.86, trad * 0.86), (trad * 0.68, trad * 0.68)]
    t_bones = ["Thumb1", "Thumb1", "Thumb1", "Thumb2", "Thumb2", "Thumb3"]
    bones.append(("Thumb1", t_path[0], t_path[2], "Hand"))
    bones.append(("Thumb2", t_path[2], t_path[4], "Thumb1"))
    bones.append(("Thumb3", t_path[4], t_path[5], "Thumb2"))
    t_w = [
        {"Hand": 0.6, "Thumb1": 0.4}, {"Hand": 0.3, "Thumb1": 0.7}, {"Thumb1": 1.0},
        {"Thumb1": 0.45, "Thumb2": 0.55}, {"Thumb2": 0.55, "Thumb3": 0.45}, {"Thumb3": 1.0},
    ]
    tube(md, t_path, t_radii, 10, t_w, "Skin", SK, ref=(0.0, 0.0, 1.0),
         col_fn=lambda i, a, p: mix(SK, SD, 0.16 + 0.18 * max(0.0, -sin(a))))
    # Thenar pad blending the thumb into the palm.
    sphere(md, (0.046, 0.034, 0.044), (0.020, 0.024, 0.026), {"Hand": 0.9, "Thumb1": 0.1}, "Skin", SK, 12, 8)
    sphere(md, t_path[-1], (trad * 0.72, trad * 0.72, trad * 0.72), "Thumb3", "Skin", SD, 8, 6)
    # Thumb nail on the outer (top) face of the last joint.
    sphere(md, (-0.022, 0.020, 0.017), (0.0060, 0.0020, 0.0050), "Thumb3", "Nail", hexcol("#d9b59c"), 8, 6)

    bake_and_export("fp_arm", md, bones)


# ---------------------------------------------------------------------------
# Traveler (A-Yuan) — stands and sits by the courtyard campfire. Faces +Z.
# ---------------------------------------------------------------------------

def build_traveler():
    md = MeshData()
    C = hexcol
    coat = C("#6b4f3c")
    coat_dk = C("#4f392a")
    cloak = C("#3d5146")
    cloak_dk = C("#2c3d34")
    scarf = C("#a34b38")
    scarf_dk = C("#7d3527")
    trousers = C("#39342f")
    boots = C("#3c2b20")
    soles = C("#201913")
    leather = C("#6b482c")
    leather_dk = C("#4a3020")
    wool = C("#b89a6c")
    shirt = C("#b7a68d")
    skin = C("#c79a78")
    skin_dk = C("#a77a5c")
    hair = C("#2f231c")
    beanie = C("#4b3b31")
    beanie_dk = C("#3a2d25")
    eye = C("#1b1410")
    staff = C("#6d5136")
    star = C("#b58c4a")
    brass = C("#b08a4a")
    lamp = C("#ffd38a")

    bones = [
        ("Root", (0, 0, 0), (0, 0.20, 0), None),
        ("Hips", (0, 1.00, 0), (0, 1.12, 0), "Root"),
        ("Spine", (0, 1.12, 0), (0, 1.30, 0), "Hips"),
        ("Chest", (0, 1.30, 0), (0, 1.50, 0), "Spine"),
        ("Neck", (0, 1.50, 0), (0, 1.585, 0.008), "Chest"),
        ("Head", (0, 1.585, 0.008), (0, 1.77, 0.012), "Neck"),
        ("Shoulder.L", (-0.035, 1.455, 0), (-0.19, 1.44, 0), "Chest"),
        ("UpperArm.L", (-0.205, 1.43, 0), (-0.250, 1.14, 0.0), "Shoulder.L"),
        ("Forearm.L", (-0.250, 1.14, 0.0), (-0.255, 0.88, 0.045), "UpperArm.L"),
        ("Hand.L", (-0.255, 0.88, 0.045), (-0.252, 0.77, 0.055), "Forearm.L"),
        ("Shoulder.R", (0.035, 1.455, 0), (0.19, 1.44, 0), "Chest"),
        ("UpperArm.R", (0.205, 1.43, 0), (0.272, 1.175, 0.045), "Shoulder.R"),
        ("Forearm.R", (0.272, 1.175, 0.045), (0.296, 1.12, 0.105), "UpperArm.R"),
        ("Hand.R", (0.296, 1.12, 0.105), (0.305, 1.12, 0.20), "Forearm.R"),
        ("Thigh.L", (-0.095, 0.98, 0), (-0.10, 0.55, 0.015), "Hips"),
        ("Shin.L", (-0.10, 0.55, 0.015), (-0.10, 0.105, 0.0), "Thigh.L"),
        ("Foot.L", (-0.10, 0.105, 0.0), (-0.10, 0.035, 0.155), "Shin.L"),
        ("Thigh.R", (0.095, 0.98, 0), (0.10, 0.55, 0.015), "Hips"),
        ("Shin.R", (0.10, 0.55, 0.015), (0.10, 0.105, 0.0), "Thigh.R"),
        ("Foot.R", (0.10, 0.105, 0.0), (0.10, 0.035, 0.155), "Shin.R"),
    ]

    def leg_weights(side):
        th, sh, ft = f"Thigh.{side}", f"Shin.{side}", f"Foot.{side}"

        def fn(i, a, p):
            y = p.y
            if y > 0.93:
                return {"Hips": 0.5, th: 0.5}
            if y > 0.60:
                return {th: 1.0}
            if y > 0.50:
                t = sstep(0.50, 0.60, y)
                return {th: t, sh: 1.0 - t}
            if y > 0.14:
                return {sh: 1.0}
            t = sstep(0.09, 0.17, y)
            return {sh: t, ft: 1.0 - t}
        return fn

    for side, sx in (("L", -1.0), ("R", 1.0)):
        # Trousers: hip -> knee -> boot top.
        tube(md, [(sx * 0.095, 0.985, 0.0), (sx * 0.098, 0.80, 0.006), (sx * 0.10, 0.62, 0.012),
                  (sx * 0.10, 0.55, 0.015), (sx * 0.10, 0.44, 0.008), (sx * 0.10, 0.335, 0.0)],
             [(0.088, 0.094), (0.082, 0.088), (0.068, 0.074), (0.065, 0.070), (0.060, 0.065), (0.060, 0.064)],
             14, leg_weights(side), "Trousers", trousers,
             col_fn=lambda i, a, p: mix(trousers, C("#2a2623"), 0.4 * max(0.0, -sin(a)) + (0.15 if i in (2, 3) else 0.0)))
        # Boot shaft, foot and sole.
        tube(md, [(sx * 0.10, 0.345, 0.0), (sx * 0.10, 0.30, 0.004), (sx * 0.10, 0.16, 0.012), (sx * 0.10, 0.065, 0.012)],
             [(0.064, 0.068), (0.066, 0.070), (0.060, 0.064), (0.060, 0.066)], 14,
             {f"Shin.{side}": 0.75, f"Foot.{side}": 0.25}, "Boots", boots,
             col_fn=lambda i, a, p: mix(boots, C("#2a1d15"), 0.35 * max(0.0, -sin(a))))
        sphere(md, (sx * 0.10, 0.050, 0.070), (0.058, 0.046, 0.125), f"Foot.{side}", "Boots", boots, 16, 8,
               col_fn=lambda u, v, ids: mix(boots, C("#2a1d15"), 0.3 * (1.0 - u)))
        rbox(md, (0.118, 0.024, 0.270), (sx * 0.10, 0.012, 0.064), 0.010,
             {f"Foot.{side}": 1.0}, "Soles", soles, smooth=True, segments=1)

    # Coat body: lofted elliptical sections from hem to shoulders.
    coat_ring_specs = [
        (0.525, 0.000, 0.238, 0.176),
        (0.56, 0.000, 0.232, 0.172),
        (0.66, 0.000, 0.214, 0.160),
        (0.80, 0.000, 0.193, 0.146),
        (0.96, 0.000, 0.173, 0.128),
        (1.02, 0.002, 0.176, 0.130),
        (1.14, 0.004, 0.184, 0.136),
        (1.28, 0.008, 0.200, 0.147),
        (1.39, 0.008, 0.214, 0.144),
        (1.45, 0.004, 0.200, 0.126),
        (1.50, 0.000, 0.118, 0.098),
    ]

    def coat_weights(i, a, p):
        y = p.y
        side = "L" if p.x < 0 else "R"
        if y <= 0.58:
            k = 0.42 if abs(p.x) > 0.06 else 0.22
            if abs(p.x) <= 0.06:
                return {"Hips": 0.56, "Thigh.L": 0.22, "Thigh.R": 0.22}
            return {"Hips": 1.0 - k, f"Thigh.{side}": k}
        if y <= 0.68:
            side = "L" if p.x < 0 else "R"
            return {"Hips": 0.78, f"Thigh.{side}": 0.22}
        if y <= 0.88:
            return {"Hips": 0.85, "Spine": 0.15}
        if y <= 1.04:
            return {"Hips": 0.55, "Spine": 0.45}
        if y <= 1.22:
            t = sstep(1.04, 1.22, y)
            return {"Spine": 1.0 - t, "Chest": t}
        return {"Chest": 1.0}

    def coat_color(i, a, p):
        shade = 0.5 + 0.5 * cos(a * 3.0 + i * 0.9)
        under = max(0.0, -sin(a)) if False else 0.0
        fold = 0.30 * max(0.0, 1.0 - p.z * 4.0) * 0.0
        base = mix(coat, coat_dk, 0.22 * shade + 0.28 * max(0.0, 0.18 - p.z * 1.2))
        # Darker inner skirt hem near the bottom.
        if i == 0:
            base = mix(base, coat_dk, 0.35)
        return base

    tube(md, [(0.0, y, z) for y, z, _, _ in coat_ring_specs],
         [(rx, rz) for _, _, rx, rz in coat_ring_specs], 24,
         coat_weights, "Coat", coat, ref=(1.0, 0.0, 0.0), caps=True, col_fn=coat_color)

    # Shirt V at the collar and lapel panels.
    sphere(md, (0.0, 1.405, 0.128), (0.070, 0.090, 0.045), "Chest", "Shirt", shirt, 14, 8)
    for sx in (-1.0, 1.0):
        rbox(md, (0.055, 0.19, 0.022), (sx * 0.060, 1.365, 0.142), 0.008, "Chest", "Coat",
             coat_dk, rot=(radians(-12), 0.0, sx * radians(-13)), segments=2)
    # Coat front seam line and horn buttons.
    for by in (1.24, 1.13, 1.02, 0.90, 0.78):
        yy = by
        if yy > 1.02:
            rz = 0.136 + (yy - 1.14) * 0.07
        elif yy > 0.96:
            rz = 0.130
        else:
            rz = 0.130 + (0.96 - yy) * 0.13
        sphere(md, (0.012, yy, rz + 0.004), (0.014, 0.014, 0.008), coat_weights(0, 0.0, Vector((0.012, yy, rz))),
               "Horn", hexcol("#3a2a1f"), 10, 6)
    # Pockets.
    for sx in (-1.0, 1.0):
        rbox(md, (0.105, 0.036, 0.022), (sx * 0.125, 0.86, 0.120), 0.008,
             coat_weights(0, 0.0, Vector((sx * 0.125, 0.86, 0.120))), "Coat", coat_dk, rot=(0.0, sx * radians(-8), 0.0))

    # Waist belt over the coat with a brass buckle.
    belt_w = {"Hips": 0.55, "Spine": 0.45}
    tube(md, [(0.0, 0.985, 0.0), (0.0, 1.035, 0.0)], [(0.181, 0.136), (0.184, 0.138)], 26,
         belt_w, "Leather", leather_dk, ref=(1.0, 0.0, 0.0), caps=False)
    rbox(md, (0.060, 0.058, 0.020), (0.0, 1.010, 0.136), 0.008, belt_w, "Brass", brass)
    rbox(md, (0.036, 0.034, 0.012), (0.0, 1.010, 0.144), 0.005, belt_w, "Leather", leather_dk)

    # Shoulder capelet: open at the front, draped over shoulders and upper arms.
    cloak_rings = [
        (1.500, 0.112, 0.104),
        (1.468, 0.192, 0.140),
        (1.415, 0.236, 0.170),
        (1.350, 0.262, 0.190),
        (1.280, 0.276, 0.202),
        (1.215, 0.282, 0.208),
    ]
    tube(md, [(0.0, y, -0.004) for y, _, _ in cloak_rings],
         [(rx, rz) for _, rx, rz in cloak_rings], 28,
         lambda i, a, p: {"Chest": 1.0} if i < 3 else {"Chest": 0.82, "Spine": 0.18},
         "Cloak", cloak, ref=(1.0, 0.0, 0.0), caps=False, arc=(radians(-58), radians(238)),
         col_fn=lambda i, a, p: mix(cloak, cloak_dk, 0.5 * (0.5 + 0.5 * cos(a * 4.0)) * (0.4 + 0.3 * i / 5.0) + (0.25 if i == 5 else 0.0)))
    # Bunched hood behind the neck.
    sphere(md, (0.0, 1.505, -0.105), (0.135, 0.070, 0.075), "Chest", "Cloak", cloak_dk, 16, 8)
    # Cloak clasp.
    sphere(md, (-0.055, 1.405, 0.148), (0.022, 0.022, 0.012), "Chest", "Brass", brass, 10, 6)

    # Scarf wrapped around the neck, with a hanging end on the chest.
    scarf_loop = [(0.086 * cos(t), 1.535 + 0.012 * sin(t * 2.0), 0.012 + 0.080 * sin(t)) for t in [tau * k / 16 for k in range(16)]]
    scarf_loop.append(scarf_loop[0])
    tube(md, scarf_loop, 0.036, 12, {"Chest": 0.5, "Neck": 0.5}, "Scarf", scarf,
         col_fn=lambda i, a, p: mix(scarf, scarf_dk, 0.35 * (0.5 + 0.5 * sin(i * 1.7 + a * 2.0))))
    rbox(md, (0.072, 0.220, 0.038), (0.050, 1.395, 0.160), 0.014, "Chest", "Scarf", scarf,
         rot=(radians(-7), 0.0, radians(5)), segments=2,
         col_fn=lambda p: mix(scarf, scarf_dk, 0.35 if int((p.y - 1.285) * 34.0) % 2 == 0 else 0.0))

    # Sleeves and arms.
    # Left arm relaxed along the body.
    tube(md, [(-0.198, 1.438, 0.0), (-0.232, 1.34, 0.006), (-0.250, 1.20, 0.004), (-0.253, 1.135, 0.002),
              (-0.255, 1.02, 0.022), (-0.255, 0.92, 0.040), (-0.255, 0.875, 0.045)],
         [(0.082, 0.090), (0.074, 0.080), (0.064, 0.070), (0.062, 0.068), (0.056, 0.060), (0.050, 0.054), (0.050, 0.054)],
         14,
         lambda i, a, p: {"Chest": 0.55, "UpperArm.L": 0.45} if i == 0 else (
             {"UpperArm.L": 1.0} if i <= 2 else (
                 {"UpperArm.L": 0.5, "Forearm.L": 0.5} if i == 3 else
                 ({"UpperArm.L": 0.15, "Forearm.L": 0.85} if i == 4 else {"Forearm.L": 1.0}))),
         "Coat", coat, ref=(1.0, 0.0, 0.0),
         col_fn=lambda i, a, p: mix(coat, coat_dk, 0.3 * (0.5 + 0.5 * cos(a * 3.0 + i * 0.8))))
    # Left hand.
    sphere(md, (-0.254, 0.835, 0.048), (0.030, 0.046, 0.026), "Hand.L", "Skin", skin, 12, 8)
    for k, (dx, dy) in enumerate(((-0.024, 0.0), (-0.008, 0.004), (0.008, 0.002), (0.022, -0.004))):
        tube(md, [(-0.254 + dx * 0.5, 0.80, 0.048), (-0.254 + dx, 0.752, 0.054 + dy), (-0.254 + dx, 0.724, 0.050 + dy)],
             [0.0095, 0.0085, 0.0072], 8, "Hand.L", "Skin", skin)
    tube(md, [(-0.228, 0.845, 0.060), (-0.216, 0.812, 0.074), (-0.214, 0.790, 0.074)],
         [0.0112, 0.0102, 0.0088], 8, "Hand.L", "Skin", skin)

    # Right arm bent forward, hand wrapped around the staff.
    tube(md, [(0.198, 1.438, 0.0), (0.232, 1.36, 0.012), (0.262, 1.26, 0.030), (0.272, 1.175, 0.045),
              (0.284, 1.148, 0.070), (0.292, 1.128, 0.095)],
         [(0.082, 0.090), (0.074, 0.080), (0.066, 0.072), (0.064, 0.070), (0.058, 0.062), (0.052, 0.056)],
         14,
         lambda i, a, p: {"Chest": 0.5, "UpperArm.R": 0.5} if i == 0 else (
             {"UpperArm.R": 1.0} if i <= 2 else (
                 {"UpperArm.R": 0.5, "Forearm.R": 0.5} if i == 3 else (
                     {"UpperArm.R": 0.15, "Forearm.R": 0.85} if i == 4 else {"Forearm.R": 1.0}))),
         "Coat", coat, ref=(1.0, 0.0, 0.0),
         col_fn=lambda i, a, p: mix(coat, coat_dk, 0.3 * (0.5 + 0.5 * cos(a * 3.0 + i * 0.8))))
    # Right hand & curled fingers around the staff at (0.310, 1.12, 0.19).
    sphere(md, (0.300, 1.12, 0.135), (0.032, 0.044, 0.030), "Hand.R", "Skin", skin, 12, 8)
    for k, fy in enumerate((0.030, 0.010, -0.010, -0.030)):
        a0 = (0.300, 1.12 + fy, 0.150)
        tube(md, [a0, (0.318 - 0.004 * k, 1.12 + fy, 0.178), (0.324, 1.12 + fy, 0.208), (0.300, 1.12 + fy, 0.226)],
             [0.0102, 0.0098, 0.0090, 0.0076], 8, "Hand.R", "Skin", skin)
    tube(md, [(0.286, 1.150, 0.132), (0.296, 1.156, 0.166), (0.306, 1.150, 0.196)],
         [0.0122, 0.0112, 0.0092], 8, "Hand.R", "Skin", skin)

    # Backpack, straps and bedroll (bound to Chest).
    rbox(md, (0.33, 0.40, 0.17), (0.0, 1.235, -0.245), 0.045, "Chest", "Leather", leather, segments=3)
    rbox(md, (0.34, 0.13, 0.035), (0.0, 1.365, -0.335), 0.014, "Chest", "Leather", leather_dk, segments=2)
    rbox(md, (0.30, 0.11, 0.03), (0.0, 1.13, -0.338), 0.012, "Chest", "Leather", leather_dk, segments=2)
    for sx in (-1.0, 1.0):
        tube(md, [(sx * 0.105, 1.435, -0.080), (sx * 0.115, 1.46, 0.060), (sx * 0.118, 1.38, 0.155),
                  (sx * 0.120, 1.24, 0.150), (sx * 0.135, 1.10, 0.130)],
             [0.024, 0.022, 0.020, 0.020, 0.022], 8,
             lambda i, a, p: {"Chest": 0.7, "Spine": 0.3} if i >= 3 else {"Chest": 1.0},
             "Leather", leather_dk, ref=(1.0, 0.0, 0.0))
        rbox(md, (0.034, 0.036, 0.016), (sx * 0.120, 1.20, 0.161), 0.005, "Chest", "Brass", brass)
        # Bedroll straps.
        tube(md, [(sx * 0.125, 1.47, -0.245 - 0.086 * sin(tau * 4 / 4)), (sx * 0.125, 1.47, -0.245 + 0.086)],
             [0.008, 0.008], 6, "Chest", "Leather", leather_dk)
    tube(md, [(-0.215, 1.475, -0.245), (-0.10, 1.482, -0.245), (0.0, 1.484, -0.245), (0.10, 1.482, -0.245), (0.215, 1.475, -0.245)],
         [(0.078, 0.078), (0.084, 0.084), (0.086, 0.086), (0.084, 0.084), (0.078, 0.078)], 14, "Chest",
         "Wool", wool, ref=(0.0, 1.0, 0.0),
         col_fn=lambda i, a, p: mix(wool, C("#8f744e"), 0.45 if int((p.x + 0.3) * 26.0) % 2 == 0 else 0.0))
    for sx in (-1.0, 1.0):
        # End spirals of the roll.
        sphere(md, (sx * 0.216, 1.475, -0.245), (0.010, 0.066, 0.066), "Chest", "Wool", C("#8f744e"), 12, 6)

    # Neck, head, face, hair and beanie.
    tube(md, [(0.0, 1.49, 0.0), (0.0, 1.60, 0.006)], [(0.050, 0.052), (0.047, 0.050)], 14,
         lambda i, a, p: {"Neck": 1.0} if i == 1 else {"Chest": 0.4, "Neck": 0.6}, "Skin", skin)
    sphere(md, (0.0, 1.655, 0.008), (0.078, 0.100, 0.092), "Head", "Skin", skin, 20, 14,
           col_fn=lambda u, v, ids: mix(skin, skin_dk, 0.22 if u > 0.62 else 0.0))
    sphere(md, (0.0, 1.592, 0.032), (0.056, 0.048, 0.062), "Head", "Skin", skin_dk, 16, 10)
    sphere(md, (0.0, 1.634, 0.097), (0.014, 0.026, 0.020), "Head", "Skin", skin, 10, 8)
    for sx in (-1.0, 1.0):
        sphere(md, (sx * 0.078, 1.652, 0.004), (0.013, 0.032, 0.020), "Head", "Skin", skin_dk, 10, 8)
        sphere(md, (sx * 0.031, 1.670, 0.092), (0.0115, 0.0105, 0.008), "Head", "Eye", eye, 10, 6)
        rbox(md, (0.036, 0.008, 0.012), (sx * 0.032, 1.691, 0.096), 0.004, "Head", "Hair", hair,
             rot=(0.0, 0.0, sx * radians(-7)), segments=1)
    # Short beard along the jaw and moustache.
    sphere(md, (0.0, 1.578, 0.054), (0.052, 0.040, 0.048), "Head", "Hair", hair, 16, 8,
           col_fn=lambda u, v, ids: mix(hair, skin_dk, 0.55 if u > 0.45 else 0.25))
    sphere(md, (0.0, 1.610, 0.090), (0.026, 0.009, 0.012), "Head", "Hair", hair, 10, 6)
    # Hair at the back and sides.
    sphere(md, (0.0, 1.672, -0.004), (0.085, 0.090, 0.098), "Head", "Hair", hair, 18, 12,
           col_fn=lambda u, v, ids: mix(hair, C("#44332a"), 0.2 * (0.5 + 0.5 * sin(v * 30.0))))
    # Knit beanie with rolled brim, sitting above the brow.
    sphere(md, (0.0, 1.752, -0.004), (0.087, 0.078, 0.100), "Head", "Beanie", beanie, 20, 12,
           col_fn=lambda u, v, ids: mix(beanie, beanie_dk, 0.35 if int(v * 26.0) % 2 == 0 else 0.0))
    brim = [(0.090 * cos(t) * 0.99, 1.722 + 0.010 * cos(t * 2), 0.002 + 0.101 * sin(t) * 0.99) for t in [tau * k / 20 for k in range(20)]]
    brim.append(brim[0])
    tube(md, brim, 0.020, 10, "Head", "Beanie", beanie_dk,
         col_fn=lambda i, a, p: mix(beanie_dk, beanie, 0.45 if int(i) % 2 == 0 else 0.0))

    # Walking staff with a small hanging lantern (rigid, bound to Root).
    st_path = [(0.310, 0.0, 0.190), (0.312, 0.45, 0.190), (0.310, 0.90, 0.190), (0.308, 1.35, 0.192),
               (0.306, 1.66, 0.194), (0.306, 1.725, 0.212), (0.306, 1.735, 0.248), (0.306, 1.705, 0.280), (0.306, 1.665, 0.292)]
    st_r = [0.021, 0.019, 0.018, 0.017, 0.016, 0.015, 0.014, 0.013, 0.011]
    tube(md, st_path, st_r, 10, "Root", "Bark", staff, ref=(1.0, 0.0, 0.0),
         col_fn=lambda i, a, p: mix(staff, C("#4d3823"), 0.25 * (0.5 + 0.5 * cos(a * 3.0 + i * 1.3))))
    lx, lz = 0.306, 0.292
    # Hanging wire, top cap, base cup, glass, frame bars.
    tube(md, [(lx, 1.662, lz), (lx, 1.612, lz) + Vector((0, 0, 0.0)) if False else (lx, 1.612, lz)], [0.005, 0.005], 6, "Root", "Brass", brass)
    tube(md, [(lx, 1.612, lz), (lx, 1.590, lz), (lx, 1.570, lz)], [0.014, 0.036, 0.040], 12, "Root", "Brass", brass)
    tube(md, [(lx, 1.572, lz), (lx, 1.505, lz), (lx, 1.436, lz)], [(0.036, 0.036), (0.044, 0.044), (0.040, 0.040)], 14, "Root", "Lamp", lamp)
    tube(md, [(lx, 1.438, lz), (lx, 1.420, lz), (lx, 1.408, lz)], [0.042, 0.046, 0.036], 12, "Root", "Brass", brass)
    for k in range(4):
        a = pi / 4 + k * pi / 2
        bx, bz = lx + cos(a) * 0.043, lz + sin(a) * 0.043
        tube(md, [(bx, 1.566, bz), (bx, 1.44, bz)], [0.0055, 0.0055], 6, "Root", "Brass", brass)
    # Small handle hoop at the top.
    hoop = [(lx + 0.026 * cos(t), 1.606 + 0.024 * sin(t), lz) for t in [pi * k / 8 for k in range(9)]]
    tube(md, hoop, 0.0045, 6, "Root", "Brass", brass)

    bake_and_export("traveler", md, bones)


# ---------------------------------------------------------------------------
# Orange tabby cat "Ju Zi" — realistic proportions, faces +Z.
# ---------------------------------------------------------------------------

def build_cat():
    md = MeshData()
    C = hexcol
    fur = C("#d07a32")
    fur_dk = C("#99501f")
    fur_lt = C("#e9a25c")
    cream = C("#f0dcc2")
    pink = C("#c98b80")
    nose_c = C("#b0655d")
    eye_c = C("#c7a033")
    pupil = C("#12100c")
    whisker = C("#f4ecda")

    bones = [
        ("Root", (0, 0, 0), (0, 0.10, 0), None),
        ("Spine", (0, 0.215, -0.18), (0, 0.220, -0.01), "Root"),
        ("Chest", (0, 0.220, -0.01), (0, 0.235, 0.14), "Spine"),
        ("Neck", (0, 0.235, 0.14), (0, 0.275, 0.190), "Chest"),
        ("Head", (0, 0.275, 0.190), (0, 0.300, 0.290), "Neck"),
        ("Ear.L", (0.038, 0.345, 0.200), (0.052, 0.415, 0.186), "Head"),
        ("Ear.R", (-0.038, 0.345, 0.200), (-0.052, 0.415, 0.186), "Head"),
        ("Tail1", (0, 0.245, -0.185), (0, 0.270, -0.255), "Spine"),
        ("Tail2", (0, 0.270, -0.255), (0, 0.315, -0.315), "Tail1"),
        ("Tail3", (0, 0.315, -0.315), (0, 0.375, -0.350), "Tail2"),
        ("Tail4", (0, 0.375, -0.350), (0, 0.440, -0.320), "Tail3"),
        ("UpperF.L", (0.052, 0.175, 0.096), (0.052, 0.105, 0.100), "Chest"),
        ("LowerF.L", (0.052, 0.105, 0.100), (0.052, 0.035, 0.102), "UpperF.L"),
        ("PawF.L", (0.052, 0.035, 0.102), (0.052, 0.018, 0.145), "LowerF.L"),
        ("UpperF.R", (-0.052, 0.175, 0.096), (-0.052, 0.105, 0.100), "Chest"),
        ("LowerF.R", (-0.052, 0.105, 0.100), (-0.052, 0.035, 0.102), "UpperF.R"),
        ("PawF.R", (-0.052, 0.035, 0.102), (-0.052, 0.018, 0.145), "LowerF.R"),
        ("UpperB.L", (0.058, 0.185, -0.138), (0.058, 0.110, -0.160), "Spine"),
        ("LowerB.L", (0.058, 0.110, -0.160), (0.058, 0.035, -0.148), "UpperB.L"),
        ("PawB.L", (0.058, 0.035, -0.148), (0.058, 0.018, -0.105), "LowerB.L"),
        ("UpperB.R", (-0.058, 0.185, -0.138), (-0.058, 0.110, -0.160), "Spine"),
        ("LowerB.R", (-0.058, 0.110, -0.160), (-0.058, 0.035, -0.148), "UpperB.R"),
        ("PawB.R", (-0.058, 0.035, -0.148), (-0.058, 0.018, -0.105), "LowerB.R"),
    ]

    # Torso: rump -> belly -> chest -> neck base. Angle 90deg is the back (+Y), -90deg the belly.
    torso_path = [(0.0, 0.215, -0.185), (0.0, 0.218, -0.13), (0.0, 0.212, -0.06), (0.0, 0.214, 0.01),
                  (0.0, 0.222, 0.075), (0.0, 0.232, 0.130), (0.0, 0.245, 0.165)]
    torso_r = [(0.060, 0.060), (0.070, 0.070), (0.074, 0.073), (0.072, 0.074), (0.077, 0.084), (0.078, 0.086), (0.060, 0.064)]
    torso_w = [
        {"Spine": 1.0},
        {"Spine": 1.0},
        {"Spine": 0.85, "Chest": 0.15},
        {"Spine": 0.45, "Chest": 0.55},
        {"Chest": 1.0},
        {"Chest": 1.0},
        {"Chest": 0.6, "Neck": 0.4},
    ]

    def torso_col(i, a, p):
        back = sin(a)          # +1 on the spine, -1 on the belly
        side_top = max(0.0, back)
        base = mix(fur, fur_lt, 0.25 * max(0.0, cos(a * 2.0)))
        body = mix(base, fur_dk, 0.55 * sstep(0.2, 0.95, back))
        # Mackerel tabby stripes run down the flanks.
        band = 0.5 + 0.5 * cos((p.z + 0.30) * tau / 0.108 + 0.55 * sin(a) + 0.3 * sin(a * 3.0))
        if back > -0.28:
            body = mix(body, fur_dk, 0.72 * sstep(0.50, 0.86, band) * (0.55 + 0.45 * sstep(-0.3, 0.3, back)))
        belly = sstep(-0.10, -0.55, back)
        body = mix(body, cream, 0.92 * belly)
        # White bib towards the throat.
        if p.z > 0.10:
            body = mix(body, cream, 0.75 * sstep(0.10, 0.16, p.z) * sstep(-0.15, -0.6, back + 0.25))
        return body

    tube(md, torso_path, torso_r, 22, torso_w, "Fur", fur, ref=(1.0, 0.0, 0.0), col_fn=torso_col)

    # Neck ruff (fluffy chest) and neck tube.
    tube(md, [(0.0, 0.238, 0.130), (0.0, 0.262, 0.168), (0.0, 0.285, 0.195)],
         [(0.068, 0.072), (0.058, 0.062), (0.049, 0.052)], 16,
         [{"Chest": 0.8, "Neck": 0.2}, {"Neck": 0.7, "Head": 0.3}, {"Head": 1.0}], "Fur", fur,
         ref=(1.0, 0.0, 0.0),
         col_fn=lambda i, a, p: mix(fur, cream, 0.85 if sin(a) < -0.15 else 0.15) if i < 2 else mix(fur, fur_lt, 0.2))
    sphere(md, (0.0, 0.238, 0.150), (0.070, 0.058, 0.050), {"Chest": 0.5, "Neck": 0.5}, "Fur", cream, 16, 8,
           col_fn=lambda u, v, ids: mix(cream, fur_lt, 0.25 if u > 0.55 else 0.0))

    # Head.
    sphere(md, (0.0, 0.305, 0.222), (0.062, 0.056, 0.062), "Head", "Fur", fur, 22, 14,
           col_fn=lambda u, v, ids: mix(fur, fur_dk, 0.32 * sstep(0.55, 0.95, abs(sin(v * tau)) * 0.0 + (1.0 - u) * 0.0)))
    # Forehead tabby M stripes and crown.
    for k, dz in enumerate((0.0, 0.022, 0.044)):
        pass
    # Cheek fluff.
    for sx in (-1.0, 1.0):
        sphere(md, (sx * 0.050, 0.288, 0.232), (0.032, 0.040, 0.042), "Head", "Fur", fur_lt, 14, 10,
               col_fn=lambda u, v, ids: mix(fur, cream, 0.55 if u < 0.38 else 0.12))
        # Ears: outer cone and pink inner.
        base = Vector((sx * 0.040, 0.345, 0.208))
        tip = Vector((sx * 0.055, 0.420, 0.190))
        ear_w = [{"Head": 0.55, f"Ear.{'L' if sx > 0 else 'R'}": 0.45},
                 {f"Ear.{'L' if sx > 0 else 'R'}": 1.0}, {f"Ear.{'L' if sx > 0 else 'R'}": 1.0}]
        tube(md, [base, base.lerp(tip, 0.55), tip], [(0.029, 0.016), (0.021, 0.011), (0.004, 0.003)], 10,
             ear_w, "Fur", fur, ref=(0.0, 0.0, 1.0),
             col_fn=lambda i, a, p: mix(fur, fur_dk, 0.35 if i == 2 else 0.1))
        inner_base = Vector((sx * 0.041, 0.350, 0.214))
        inner_tip = Vector((sx * 0.052, 0.404, 0.200))
        tube(md, [inner_base, inner_base.lerp(inner_tip, 0.55), inner_tip],
             [(0.018, 0.007), (0.013, 0.005), (0.002, 0.002)], 8, ear_w, "Fur", pink, ref=(0.0, 0.0, 1.0))
        # Eye: amber iris + vertical pupil + eyelids contour.
        eye_c_pos = (sx * 0.030, 0.320, 0.270)
        sphere(md, eye_c_pos, (0.0135, 0.0135, 0.011), "Head", "Eye", eye_c, 14, 10)
        sphere(md, (sx * 0.031, 0.320, 0.279), (0.0042, 0.0115, 0.004), "Head", "Pupil", pupil, 10, 6)
        sphere(md, (sx * 0.033, 0.326, 0.276), (0.0032, 0.0032, 0.002), "Head", "Eye", C("#f6efd8"), 8, 5)
        # Whiskers.
        for k, (ang, tilt) in enumerate(((-0.18, 0.05), (0.0, 0.0), (0.2, -0.06))):
            root = Vector((sx * 0.030, 0.286 + tilt, 0.276))
            end = root + Vector((sx * 0.075, 0.020 + ang * 0.10, 0.022))
            mid = root.lerp(end, 0.5) + Vector((0.0, 0.012 + k * 0.004, 0.0))
            tube(md, [root, mid, end], [0.0013, 0.0010, 0.0005], 4, "Head", "Whisker", whisker)
    # Muzzle, nose, chin, mouth line.
    sphere(md, (0.0, 0.286, 0.268), (0.036, 0.026, 0.030), "Head", "Fur", cream, 16, 10)
    sphere(md, (0.0, 0.302, 0.272), (0.022, 0.020, 0.030), "Head", "Fur", fur, 14, 8)
    sphere(md, (0.0, 0.292, 0.296), (0.012, 0.0085, 0.008), "Head", "Fur", nose_c, 12, 8)
    sphere(md, (0.0, 0.270, 0.272), (0.018, 0.012, 0.020), "Head", "Fur", cream, 12, 8)
    # Forehead stripes (three dark-tipped ridges on top of the head).
    for k, sx in enumerate((-0.022, 0.0, 0.022)):
        sphere(md, (sx, 0.350 - abs(sx) * 0.3, 0.236), (0.0075, 0.012, 0.030), "Head", "Fur", fur_dk, 10, 6)

    # Legs.
    def leg(side, front, sx):
        if front:
            upper, lower, paw = f"UpperF.{side}", f"LowerF.{side}", f"PawF.{side}"
            x, z0, z1 = sx * 0.052, 0.096, 0.100
            body_parent = "Chest"
            top_y = 0.185
            haunch_c, haunch_r = (sx * 0.056, 0.205, 0.094), (0.038, 0.060, 0.050)
            haunch_w = {body_parent: 0.45, upper: 0.55}
        else:
            upper, lower, paw = f"UpperB.{side}", f"LowerB.{side}", f"PawB.{side}"
            x, z0, z1 = sx * 0.058, -0.138, -0.160
            body_parent = "Spine"
            top_y = 0.195
            haunch_c, haunch_r = (sx * 0.064, 0.185, -0.142), (0.046, 0.078, 0.070)
            haunch_w = {body_parent: 0.35, upper: 0.65}
        sphere(md, haunch_c, haunch_r, haunch_w, "Fur", fur, 16, 10,
               col_fn=lambda u, v, ids: mix(fur, fur_dk, 0.28 * sstep(0.3, 0.9, 0.5 + 0.5 * sin(v * tau * 3.0)) + 0.15 * (1.0 - u)))
        path = [(x, top_y, z0), (x, 0.135, (z0 + z1) * 0.5), (x, 0.105, z1), (x, 0.068, z1 + 0.002), (x, 0.036, z1 + 0.004)]
        rr = [(0.040, 0.044), (0.033, 0.036), (0.028, 0.030), (0.024, 0.026), (0.024, 0.027)]
        ww = [{body_parent: 0.25, upper: 0.75}, {upper: 1.0}, {upper: 0.5, lower: 0.5},
              {lower: 0.7, paw: 0.3}, {lower: 0.25, paw: 0.75}]
        tube(md, path, rr, 12, ww, "Fur", fur, ref=(1.0, 0.0, 0.0),
             col_fn=lambda i, a, p: mix(fur, cream, 0.9 if i >= 3 else 0.0) if True else fur)
        # Paw with cream sock.
        toe_z = z1 + (0.043 if front else 0.043)
        sphere(md, (x, 0.026, z1 + 0.020), (0.027, 0.024, 0.041), paw, "Fur", cream, 14, 8,
               col_fn=lambda u, v, ids: mix(cream, C("#d9c2a6"), 0.35 * max(0.0, 1.0 - u)))

    for side, sx in (("L", 1.0), ("R", -1.0)):
        leg(side, True, sx)
        leg(side, False, sx)

    # Tail with tabby rings and a cream tip.
    tail_path = [(0.0, 0.245, -0.195), (0.0, 0.258, -0.235), (0.0, 0.278, -0.270), (0.0, 0.302, -0.300),
                 (0.0, 0.334, -0.325), (0.0, 0.368, -0.340), (0.0, 0.402, -0.342), (0.0, 0.434, -0.330),
                 (0.0, 0.456, -0.308)]
    tail_r = [0.026, 0.025, 0.024, 0.023, 0.022, 0.021, 0.019, 0.017, 0.012]
    tail_w = [
        {"Spine": 0.6, "Tail1": 0.4}, {"Tail1": 1.0}, {"Tail1": 0.6, "Tail2": 0.4},
        {"Tail2": 1.0}, {"Tail2": 0.5, "Tail3": 0.5}, {"Tail3": 1.0},
        {"Tail3": 0.4, "Tail4": 0.6}, {"Tail4": 1.0}, {"Tail4": 1.0},
    ]

    def tail_col(i, a, p):
        if i >= 7:
            return cream
        ring = 0.5 + 0.5 * cos(i * tau / 2.6)
        c = mix(fur, fur_dk, 0.65 * sstep(0.35, 0.85, ring))
        return mix(c, cream, 0.25 if i >= 6 else 0.0)

    tube(md, tail_path, tail_r, 12, tail_w, "Fur", fur, ref=(1.0, 0.0, 0.0), col_fn=tail_col)

    bake_and_export("cat", md, bones)


if __name__ == "__main__":
    build_fp_arm()
    build_traveler()
    build_cat()
