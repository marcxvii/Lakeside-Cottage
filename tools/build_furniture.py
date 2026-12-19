"""Bake catalog meshes with Python 3.11, bpy==4.3.0 and numpy<2.

The bundled pillow geometry is derived from Poly Haven's CC0 throw_pillows_01.
https://polyhaven.com/a/throw_pillows_01
Vertex RGB carries the finish color and alpha stores short-range occlusion.
Mesh coordinates are in metres. Convert Godot Y-up to Blender Z-up before export.
"""

import ast
import io
import tokenize
from math import cos, pi, sin, tau
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[1] / "godot-lakeside"


def catalog():
    source = (ROOT / "scripts/ai_craft/craft_catalog.gd").read_text("utf8")
    source = source.split("var items: Array[Dictionary] = ", 1)[1].split("for item in items:")[0].strip()
    for expression, value in [
        ("PI * 0.5 - 0.12", 1.45079633),
        ("PI * 0.5 - 0.18", 1.39079633),
        ("PI * 0.5 + 0.24", 1.81079633),
        ("PI * 0.5", 1.57079633),
        ("PI * 0.25", 0.78539816),
        ("PI", 3.14159265),
    ]:
        source = source.replace(expression, str(value))
    names = {"true": "True", "false": "False", "PRESSED_FLOWER": '"cat_pressed_flower"'}
    tokens = tokenize.generate_tokens(io.StringIO(source).readline)
    return ast.literal_eval(tokenize.untokenize([(t.type, names.get(t.string, t.string)) for t in tokens]))


OUT = ROOT / "assets/models/furniture/workshop"
SOFT = {"pine_bed": [7, 8, 9], "rocking_chair": [7, 11]}


def finish(key, i, p):
    if key == "vinyl_player" and i in [2, 3]:
        return "Record"
    if p.get("opacity", 1) < 0.9:
        return "Glass"
    if p.get("emissive"):
        return "Shade" if key == "floor_lamp" and i == 5 else "Glow"
    if p.get("metalness", 0) >= 0.35:
        return "Metal"
    if "rug" in key or i in SOFT.get(key, []) or p.get("tex") == "fabric":
        return "Linen"
    if p.get("tex", "").startswith(("wood", "bark")):
        return "Timber"
    if p.get("tex") in ("stone_wall", "concrete", "marble"):
        return "Stone"
    return "Clay"


def revolved(bm, profile, count=24, pleat=0):
    last = []
    for r, h in profile:
        row = []
        for j in range(count):
            t = tau * j / count
            radius = r + pleat * (j % 2)
            row.append(bm.verts.new((radius * cos(t), radius * sin(t), h)))
        if last:
            for j in range(count):
                bm.faces.new((last[j - 1], last[j], row[j], row[j - 1])).smooth = not pleat
        last = row


def geometry(bm, key, i, p, kind):
    a, shape = p["args"], p["shape"]
    if key == "linen_curtains" and shape == "box":
        prev = []
        for j in range(65):
            u = j / 64
            row = []
            for k in range(10):
                v = k / 9
                x = (u - 0.5) * (0.52 + 0.06 * (1 - v))
                depth = 0.045 * cos(tau * 6 * u + 0.35 * sin(v * 5))
                row.append(bm.verts.new((x, depth, (v - 0.5) * 1.8 + 0.1 * depth)))
            if prev:
                for k in range(9):
                    bm.faces.new((prev[k], row[k], row[k + 1], prev[k + 1])).smooth = True
            prev = row
    elif kind == "Shade":
        revolved(bm, [(0.274, -0.17), (0.154, 0.17)], 96, 0.012)
    elif shape in ("box", "prism", "ridge", "slab"):
        w, h, d = a
        soft = kind == "Linen" and h > 0.045
        rocker = key == "rocking_chair" and i < 2
        bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            x, y, z = v.co
            v.co = (x * w * (0.02 if shape == "prism" and z > 0 else 1), y * d, z * h)
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=min(a) * 0.43 if soft else min(0.014, min(a) * 0.17),
            segments=4 if soft else 2,
            affect="EDGES",
            profile=0.55,
        )
        if shape in ("ridge", "slab"):
            bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > 1], cuts=24)
            for v in bm.verts:
                x, y, z = v.co
                if shape == "slab":
                    v.co.y += (0.009 * sin(12 * x) + 0.004 * cos(29 * x) + 0.002 * sin(64 * x)) * y / d
                    v.co.z += 0.002 * sin(11 * x)
                else:
                    v.co.z += 0.002 * sin(x * 65 + i)
            for f in bm.faces:
                f.smooth = shape == "ridge"
        if rocker or soft:
            bmesh.ops.subdivide_edges(
                bm,
                edges=[e for e in bm.edges if e.calc_length() > 0.11],
                cuts=9 if rocker else 3,
                use_grid_fill=True,
            )
            for v in bm.verts:
                x, y, z = v.co
                if rocker:
                    v.co.z += 0.11 * (2 * y / d) ** 2
                else:
                    v.co.z *= 1 + 0.16 * cos(pi * x / w) * cos(pi * y / d)
                    v.co.y *= 1 + 0.14 * cos(pi * x / w) * cos(pi * z / h)
                    if key == "cozy_sofa":
                        v.co.y += 0.004 * sin(x * 63 + z * 19) * sin(z * 8)
                        v.co.z += 0.005 * cos(y * 41 + x * 19) * cos(x * 30)
                    if key == "pine_bed" and i == 8:
                        v.co.z += (0.008 * sin(36 * x + 2 * y) + 0.005 * cos(57 * x - y)) * max(0, z / h)
            for f in bm.faces:
                f.smooth = soft
    elif shape == "sphere":
        bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=a[0])
        for f in bm.faces:
            f.smooth = True
    elif shape == "torus":
        revolved(bm, [(a[0] + a[1] * cos(t * tau / 10), a[1] * sin(t * tau / 10)) for t in range(11)])
    else:
        top, bottom, height = a[:3] if shape == "cylinder" else (0, *a[:2])
        bmesh.ops.create_cone(
            bm,
            cap_ends=True,
            segments=96 if key == "attic_botanical_rug" else 24,
            radius1=bottom,
            radius2=top,
            depth=height,
        )
        rims = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 0.00001]
        bmesh.ops.bevel(
            bm,
            geom=rims,
            offset=min(0.006, height * 0.12, bottom * 0.12),
            segments=2,
            affect="EDGES",
            clamp_overlap=True,
        )
        bm.normal_update()
        for f in bm.faces:
            f.smooth = abs(f.normal.z) < 0.99


def details(key):
    def part(shape, args, pos, color, kind, rot=(0, 0, 0)):
        return {"shape": shape, "args": args, "position": pos, "color": color, "kind": kind, "rotation": rot}

    brass = "#c79147"
    if key == "linen_curtains":
        for side in [-1, 1]:
            for j in range(7):
                yield part(
                    "torus",
                    [0.035, 0.005],
                    [side * 0.64 + (j - 3) * 0.082, 1.81, 0.064],
                    brass,
                    "Metal",
                    (0, pi / 2, 0),
                )
    if key == "vinyl_player":
        yield part("box", [0.023, 0.002, 0.005], [-0.014, 0.191, 0], "#efe3bf", "Record")
    if key == "floor_lamp":
        for y, r in [(1.31, 0.281), (1.65, 0.161), (0.14, 0.045), (1.25, 0.045)]:
            yield part("torus", [r, 0.007], [0, y, 0], brass, "Metal")
        yield part("cylinder", [0.002, 0.002, 0.27], [0.13, 1.24, 0], brass, "Metal")
        yield part("sphere", [0.013], [0.13, 1.1, 0], brass, "Metal")
    if key == "rocking_chair":
        for side in [-1, 1]:
            for z in [0.21, -0.19]:
                yield part("cylinder", [0.021, 0.029, 0.22], [side * 0.32, 0.6, z], "#915228", "Timber")
            yield part(
                "cylinder", [0.016, 0.016, 0.54], [side * 0.30, 0.23, 0], brass, "Metal", (pi / 2, 0, 0)
            )
    if key == "tea_table":
        for x, y, z in [(0.08, 0.48, 0.04), (0.22, 0.47, -0.06)]:
            yield part("torus", [0.033, 0.004], [x, y + 0.032, z], "#efe0ae", "Clay")
            yield part("cylinder", [0.029, 0.029, 0.003], [x, y + 0.033, z], "#512209", "Clay")
            yield part("torus", [0.018, 0.005], [x + 0.038, y, z], "#efe0ae", "Clay", (pi / 2, 0, 0))
        yield part("torus", [0.059, 0.009], [-0.2, 0.53, -0.02], "#692c16", "Clay", (pi / 2, 0, 0))
        yield part("cylinder", [0.018, 0.032, 0.1], [-0.041, 0.55, -0.02], "#963917", "Clay", (0, 0, -0.8))
        yield part("cylinder", [0.05, 0.059, 0.014], [-0.12, 0.585, -0.02], "#743319", "Clay")
        yield part("sphere", [0.014], [-0.12, 0.602, -0.02], brass, "Metal")
    if key == "attic_botanical_rug":
        for r in [1.08, 1.11, 1.32, 1.35]:
            yield part("torus", [r, 0.006], [0, 0.025, 0], "#995938", "Linen")
    if key == "woven_rug":
        for side in [-1, 1]:
            for j in range(40):
                yield part(
                    "box",
                    [0.09, 0.008, 0.017],
                    [side * 1.128, 0.008, (j - 19.5) * 0.035],
                    "#e8d4a7",
                    "Linen",
                    (0, 0.12 * sin(j), 0),
                )
            for j in range(15):
                yield part(
                    "box",
                    [0.054, 0.004, 0.054],
                    [(j - 7) * 0.11, 0.027, side * 0.49],
                    "#ffe6ac",
                    "Linen",
                    (0, pi / 4, 0),
                )
    if key == "lake_desk":
        for j in range(3):
            yield part(
                "box",
                [0.242, 0.005, 0.185],
                [-0.12, 0.821 + j * 0.003, 0.06],
                "#ead6ac",
                "Clay",
                (0, j * 0.06, 0),
            )
        yield part("box", [0.016, 0.005, 0.085], [-0.09, 0.829, 0.147], "#982d16", "Clay")


def foliage(bm, radius):
    # Arched, folded blades, distributed in a spiral around each branch tip.
    for j in range(18):
        t = j * 2.39996
        prev = []
        for k in range(6):
            u = k / 5
            row = []
            for side in (-1, 0, 1):
                w = radius * side * (0.003 + 0.114 * sin(pi * u))
                r = radius * u * (1.12 - j * 0.031)
                z = radius * (u * (j * 0.08 - 0.65) + 0.37 * sin(pi * u) - 0.07 * abs(side) * sin(pi * u))
                row.append(bm.verts.new((r * cos(t) - w * sin(t), r * sin(t) + w * cos(t), z)))
            if prev:
                for n in [0, 1]:
                    bm.faces.new((prev[n], row[n], row[n + 1], prev[n + 1])).smooth = True
            prev = row


def studio(key):
    """Hand-shaped upholstery, joinery and kitchen fittings. Y is up."""

    def make(shape, size, xyz, color, kind, rot=(0, 0, 0)):
        return {
            "shape": shape,
            "args": size,
            "position": xyz,
            "color": "#" + color,
            "kind": kind,
            "rotation": rot,
        }

    def box(size, xyz, color, kind="Clay", rot=(0, 0, 0)):
        return make("box", size, xyz, color, kind, rot)

    def roundel(r, h, pos, color, kind="Metal", rot=(0, 0, 0)):
        return make("cylinder", [r, r, h], pos, color, kind, rot)

    def ring(r, d, pos, color, kind="Metal", rot=(0, 0, 0)):
        return make("torus", [r, d], pos, color, kind, rot)

    def cup(x, y, z):
        yield roundel(0.04, 0.075, [x, y + 0.038, z], "f4ebe0", "Clay")
        yield roundel(0.035, 0.003, [x, y + 0.076, z], "391908", "Clay")
        yield ring(0.038, 0.002, [x, y + 0.077, z], "f2e3cf", "Clay")
        yield ring(0.023, 0.004, [x + 0.043, y + 0.042, z], "f2e3cf", "Clay", (pi / 2, 0, 0))
        yield roundel(0.075, 0.009, [x, y + 0.004, z], "e4d6bc", "Clay")

    if key == "cozy_sofa":
        yield box([1.77, 0.12, 0.81], [0, 0.08, 0], "452e22", "Walnut")
        for side in [-1, 1]:
            yield box([0.692, 0.358, 0.765], [side * 0.35, 0.276, 0.062], "d2c2aa", "Linen")
            yield box([0.245, 0.66, 0.89], [side * 0.811, 0.399, 0], "cbbda6", "Linen")
            yield box([0.72, 0.695, 0.254], [side * 0.352, 0.437, -0.337], "cebda4", "Linen", (-0.08, 0, 0))
            yield make(
                "pillow",
                [0.49, 0.465, 0.212],
                [side * 0.347, 0.652, -0.113],
                "b0a08a" if side == 1 else "e4d5c2",
                "Linen",
                (-0.28, side * -0.18, side * 0.12),
            )
            yield make(
                "pillow",
                [0.336, 0.34, 0.176],
                [side * 0.512, 0.586, 0.056],
                "e5d9c6" if side == 1 else "9b8567",
                "Linen",
                (-0.31, side * -0.38, side * -0.21),
            )
        yield make("throw", [0.38], [0.463, 0.468, 0.155], "64544a", "Linen")
    elif key == "modern_coffee_table":
        for side in [-1, 1]:
            yield box(
                [0.135, 0.218, 0.65], [side * 0.535, 0.115, 0], "31261e", "Timber", (0, 0, -0.14 * side)
            )
            yield make("slab", [1.58, 0.171, 0.409], [0, 0.294, side * 0.214], "c7a277", "Walnut")
        for j, (x, z, c) in enumerate(
            [(-0.495, -0.085, "625741"), (-0.51, -0.075, "a58a64"), (-0.486, -0.09, "e6d6b7")]
        ):
            y = 0.381 + j * 0.043
            angle = (0, 0.21 * j - 0.15, 0)
            yield box([0.299, 0.037, 0.216], [x, y + 0.021, z], "e1d4bc", "Clay", angle)
            yield box(
                [0.016, 0.041, 0.226],
                [x - 0.146 * cos(angle[1]), y + 0.021, z + 0.146 * sin(angle[1])],
                c,
                "Clay",
                angle,
            )
            for dy in [0.003, 0.04]:
                yield box([0.313, 0.006, 0.228], [x, y + dy, z], c, "Clay", angle)
            yield box([0.165, 0.002, 0.087], [x, y + 0.044, z], "514938", "Clay", angle)
        yield from cup(-0.18, 0.381, 0.097)
        yield roundel(0.161, 0.022, [0.42, 0.392, -0.03], "786046", "Walnut")
        yield ring(0.155, 0.005, [0.42, 0.407, -0.03], "d4aa62")
        yield roundel(0.085, 0.14, [0.42, 0.474, -0.03], "393729", "Clay")
        yield make("leaves", [0.158], [0.42, 0.596, -0.03], "506330", "Leaf")
        for x, z, h in [(0.56, 0.184, 0.131), (0.418, 0.21, 0.088)]:
            yield roundel(0.046, h, [x, 0.381 + h / 2, z], "e8cc99", "Clay")
            yield roundel(0.002, 0.016, [x, 0.386 + h, z], "433326", "Clay")
            yield make("sphere", [0.008], [x, 0.397 + h, z], "ffb344", "Glow")
    elif key == "shaggy_rug":
        yield box([2.8, 0.029, 2.1], [0, 0.015, 0], "9b805d", "Rug")
        for i in range(65):
            z = (i - 32) * 0.0318
            yield make(
                "ridge", [2.76, 0.023, 0.034], [0, 0.033, z], ["bc9a71", "b99870", "c5a47c"][i % 3], "Rug"
            )
    elif key == "wood_chandelier":
        yield roundel(0.062, 0.036, [0, 0.60, 0], "332920")
        yield roundel(0.006, 0.262, [0, 0.47, 0], "2c241c")
        yield make("wicker", [], [0, 0, 0], "bb874d", "Timber")
        for r, y in [(0.115, 0.377), (0.325, 0.186), (0.178, 0.014)]:
            yield ring(r, 0.009, [0, y, 0], "966636", "Timber")
        yield roundel(0.03, 0.11, [0, 0.318, 0], "b0874d")
        yield make("sphere", [0.065], [0, 0.20, 0], "ffdb88", "Glow")
    elif key == "olive_tree_pot":
        yield make("cylinder", [0.253, 0.177, 0.422], [0, 0.211, 0], "665e50", "Stone")
        yield ring(0.25, 0.012, [0, 0.42, 0], "887863", "Stone")
        yield roundel(0.239, 0.027, [0, 0.42, 0], "32261b", "Clay")
        yield make("tree", [], [0, 0.427, 0], "665137", "Timber")
        for j in range(78):
            x, y, z = branch_tip(j)
            yield make(
                "leaves",
                [0.185 + 0.04 * cos(j)],
                [x, y + 0.427, z],
                ["61682f", "525929", "7b8040", "54582f"][j % 4],
                "Leaf",
            )
    elif key in ("modern_kitchen_island", "coffee_bar"):
        kitchen = key == "modern_kitchen_island"
        cx = -0.46 if kitchen else 0
        depth = 0.38 if kitchen else 0.24
        yield box([1.29, 0.1, depth * 1.8], [cx, 0.05, 0], "2f241c", "Timber")
        yield box([1.371, 0.78, depth * 2], [cx, 0.48, 0], "554433", "Walnut")
        for j in range(3):
            x = cx + (j - 1) * 0.455
            for h, y in [(0.55, 0.383), (0.198, 0.764)]:
                yield box(
                    [0.448, h, 0.03], [x, y, depth + 0.016], "a5967e" if kitchen else "af8862", "Walnut"
                )
                for side in [-1, 1]:
                    yield box([0.043, h, 0.021], [x + side * 0.199, y, depth + 0.04], "815f42", "Walnut")
                    yield box(
                        [0.36, 0.043, 0.02], [x, y + side * (h / 2 - 0.022), depth + 0.04], "815f42", "Walnut"
                    )
                yield box([0.167, 0.014, 0.016], [x, y + h / 2 - 0.072, depth + 0.085], "b59661", "Metal")
                for side in [-1, 1]:
                    yield roundel(
                        0.007,
                        0.05,
                        [x + side * 0.067, y + h / 2 - 0.072, depth + 0.058],
                        "b59661",
                        "Metal",
                        (pi / 2, 0, 0),
                    )
        if not kitchen:
            yield box([1.445, 0.064, depth * 2 + 0.148], [cx, 0.902, 0], "d4c6b3", "Marble")
        if kitchen:
            yield box([0.795, 1.87, 0.7], [0.729, 0.953, -0.042], "454642", "Metal")
            for side in [-1, 1]:
                x = 0.729 + side * 0.201
                yield box([0.397, 1.295, 0.086], [x, 1.239, 0.335], "c2c1bb", "Enamel")
                yield box([0.022, 0.513, 0.03], [0.729 + side * 0.059, 1.142, 0.421], "675a49", "Metal")
                for y in [0.897, 1.387]:
                    yield box([0.022, 0.021, 0.058], [0.729 + side * 0.059, y, 0.396], "746b60", "Metal")
            yield box([0.806, 0.51, 0.086], [0.729, 0.32, 0.335], "c9c7be", "Enamel")
            yield box([0.59, 0.021, 0.03], [0.729, 0.5, 0.406], "55483b", "Metal")
            for i in range(7):
                yield roundel(
                    0.024,
                    0.012,
                    [0.456 + 0.084 * (i % 3), 1.61 - 0.094 * (i // 3) + 0.018 * sin(i), 0.384],
                    ["886d38", "6e3331", "364753"][i % 3],
                    "Clay",
                    (pi / 2, 0, 0),
                )
            # Countertop and inset double sink. Continuous polished front bullnose.
            for x, w in [(-1.093, 0.18), (-0.075, 0.67)]:
                yield box([w, 0.064, 0.912], [x, 0.902, 0], "ded3bf", "Marble")
            for z, d in [(-0.321, 0.271), (0.346, 0.22)]:
                yield box([0.615, 0.064, d], [-0.708, 0.902, z], "ded3bf", "Marble")
            for z in [-0.182, 0.233]:
                yield box([0.616, 0.015, 0.027], [-0.711, 0.937, z], "c6c2b8", "Metal")
            for x in [-1.0, -0.711, -0.423]:
                yield box([0.025, 0.081, 0.408], [x, 0.904, 0.024], "a7a49b", "Metal")
            for x in [-0.855, -0.568]:
                yield box([0.274, 0.012, 0.396], [x, 0.878, 0.025], "665e52", "Metal")
                for z in [-0.163, 0.212]:
                    yield box([0.268, 0.063, 0.014], [x, 0.909, z], "a8a296", "Metal")
                yield ring(0.03, 0.005, [x, 0.887, 0.0], "bcb7ac")
                yield roundel(0.024, 0.005, [x, 0.887, 0], "2d2823")
            for j in range(3):
                yield roundel(0.044, 0.124, [-1.118, 0.996, -0.294 + 0.13 * j], "d6cbb6", "Clay")
                yield roundel(0.046, 0.017, [-1.118, 1.062, -0.294 + 0.13 * j], "856646", "Walnut")
            yield roundel(0.059, 0.098, [-0.283, 0.984, -0.327], "f4eee7", "Clay")
            yield make("leaves", [0.141], [-0.283, 1.111, -0.327], "41582c", "Leaf")
            yield make("tap", [], [-0.716, 0.936, -0.233], "d5d1c6", "Metal")
            yield roundel(0.036, 0.05, [-0.716, 0.962, -0.233], "89877e")
            yield box([0.37, 0.017, 0.542], [-0.087, 0.944, 0], "1e1c1b", "Enamel")
            for z in [-0.127, 0.127]:
                yield ring(0.097, 0.007, [-0.087, 0.958, z], "655e56")
                yield roundel(0.064, 0.012, [-0.087, 0.96, z], "443f39")
                for t in range(4):
                    yield box(
                        [0.102, 0.022, 0.014],
                        [-0.087 + 0.081 * cos(t * pi / 2), 0.977, z + 0.081 * sin(t * pi / 2)],
                        "24201b",
                        "Metal",
                        (0, -t * pi / 2, 0),
                    )
            yield roundel(0.102, 0.14, [-0.087, 1.058, -0.127], "b6a180")
            yield roundel(0.108, 0.016, [-0.087, 1.131, -0.127], "ede3cb")
            yield roundel(0.025, 0.022, [-0.087, 1.15, -0.127], "262221")
            yield ring(0.104, 0.012, [-0.087, 1.15, -0.127], "292523", "Metal", (pi / 2, 0, 0))
            yield make(
                "cylinder", [0.019, 0.04, 0.132], [-0.214, 1.1, -0.127], "bbaa8a", "Metal", (0, 0, 0.92)
            )
        else:
            yield box([0.326, 0.396, 0.284], [-0.301, 1.139, -0.04], "232120", "Enamel")
            yield box([0.334, 0.139, 0.408], [-0.301, 1.294, 0.017], "413c36", "Metal")
            yield box([0.329, 0.042, 0.411], [-0.301, 0.959, 0.02], "1f1a17", "Metal")
            for x in [-0.39, -0.31, -0.23]:
                yield roundel(0.024, 0.015, [x, 1.287, 0.228], "d1bea2", "Metal", (pi / 2, 0, 0))
            yield from cup(-0.303, 0.982, 0.143)
            yield from cup(0.12, 0.934, 0.14)
            for j in range(3):
                x = 0.132 + j * 0.164
                yield roundel(0.067, 0.193, [x, 1.03, -0.09], "ccbfa1", "Clay")
                yield roundel(0.07, 0.022, [x, 1.134, -0.09], "93683e", "Walnut")
    else:
        return


def branch_tip(j):
    a = j * 2.39996
    r = (0.36 + 0.27 * cos(j * 0.64)) * (1 - j * 0.005)
    return r * cos(a), 0.82 + j * 0.016 + 0.13 * sin(j), r * sin(a)


def tube(bm, points, radii, sides=8):
    prev = []
    for i, point in enumerate(points):
        direction = (Vector(points[min(i + 1, len(points) - 1)]) - Vector(points[max(0, i - 1)])).normalized()
        u = direction.cross(Vector((0, 1, 0)) if abs(direction.y) < 0.95 else Vector((1, 0, 0))).normalized()
        v = direction.cross(u)
        row = [
            bm.verts.new(Vector(point) + radii[i] * (cos(j * tau / sides) * u + sin(j * tau / sides) * v))
            for j in range(sides)
        ]
        if prev:
            for j in range(sides):
                bm.faces.new((prev[j - 1], prev[j], row[j], row[j - 1])).smooth = True
        prev = row


def studio_mesh(bm, p):
    shape = p["shape"]
    if shape == "pillow":
        bm.from_mesh(pillows[int(p["position"][0] > 0)])
        bounds = [(min(v.co[j] for v in bm.verts), max(v.co[j] for v in bm.verts)) for j in range(3)]
        for v in bm.verts:
            x, y, z = [(v.co[j] - (lo + hi) / 2) / (hi - lo) for j, (lo, hi) in enumerate(bounds)]
            w, h, d = p["args"]
            v.co = (w * x, -d * z, h * y)
    elif shape == "tree":
        tube(
            bm, [(0, 0, 0), (0.035, 0, 0.56), (-0.04, 0, 1.15), (0.02, 0, 1.9)], [0.052, 0.041, 0.024, 0.006]
        )
        for j in range(78):
            x, z, y = branch_tip(j)
            tube(
                bm,
                [(0, 0, max(0.32, z * 0.57)), (x * 0.72, -y * 0.66, z * 0.79), (x, -y, z)],
                [0.014, 0.009, 0.002],
                6,
            )
    elif shape == "leaves":
        foliage(bm, p["args"][0])
        for v in bm.verts:
            v.co.z += 0.024 * sin(v.co.x * 29 + v.co.y * 35 + p["position"][1] * 24)
        for f in bm.faces:
            f.smooth = True
    elif shape == "wicker":
        for j in range(72):
            a = j * tau / 72
            tube(
                bm,
                [
                    (r * cos(a + t), r * sin(a + t), h)
                    for r, h, t in [(0.115, 0.377, 0), (0.326, 0.186, 0.19), (0.178, 0.014, 0.38)]
                ],
                [0.003] * 3,
                5,
            )
    elif shape == "tap":
        curve = [(0, 0, 0), (0, 0, 0.246)]
        curve.extend(
            (0, -0.103 + 0.103 * cos(j * pi / 16), 0.246 + 0.103 * sin(j * pi / 16)) for j in range(1, 17)
        )
        curve.append((0, -0.206, 0.19))
        tube(bm, curve, [0.014] * len(curve), 16)
    elif shape == "throw":
        prev = []
        for j in range(35):
            t = j / 34
            row = []
            for i in range(28):
                s = i / 27
                wave = 0.013 * sin(s * 26 + 3 * t) + 0.006 * cos(46 * s - 4 * t) + 0.012 * cos(12 * s)
                u = (s - 0.5) * 0.38 + 0.065 * sin(3 * t)
                v = 0.26 - min(t, 0.68) * 0.833 + min(0, 0.68 - t) * 0.085
                z = 0.025 - max(0, t - 0.66) * 1.08
                row.append(bm.verts.new((u, v + wave * min(1, t * t * 2), z + wave)))
            if prev:
                for i in range(27):
                    bm.faces.new((prev[i], prev[i + 1], row[i + 1], row[i])).smooth = True
            prev = row
        for v in prev:
            tube(
                bm,
                [v.co, v.co + Vector((0.006, -0.004, -0.047 + 0.009 * cos(166 * v.co.x)))],
                [0.003, 0.002],
                4,
            )
    else:
        return False
    return True


def export(item):
    key = item["id"][4:]
    mesh = bpy.data.meshes.new(key)
    colors, slots = [], {}
    parts = list(studio(key)) or item["parts"] + list(details(key))
    for i, p in enumerate(parts):
        bm = bmesh.new()
        kind = p.get("kind", finish(key, i, p))
        rgb = bytes.fromhex(p.get("color", "#8c6d53")[1:])
        if studio_mesh(bm, p):
            pass
        elif p["shape"] == "sphere" and rgb[1] > max(rgb[0], rgb[2]) and p["args"][0] > 0.055:
            kind = "Leaf"
            foliage(bm, p["args"][0])
        else:
            geometry(bm, key, i, p, kind)
        rotation = Euler(p.get("rotation", (0, 0, 0)), "YXZ").to_matrix()
        for v in bm.verts:
            x, y, z = v.co
            x, y, z = rotation @ Vector((x, z, -y)) + Vector(p["position"])
            v.co = x, -z, y
        slot = slots.setdefault(kind, len(slots))
        for f in bm.faces:
            f.material_index = slot
        colors.extend([tuple(c / 255 for c in rgb[:3])] * len(bm.faces))
        if i == 0:
            merged = bmesh.new()
        bm.to_mesh(mesh)
        merged.from_mesh(mesh)
        bm.free()
    merged.normal_update()
    # Bake short-range occlusion into the vertex alpha channel.
    tree = BVHTree.FromBMesh(merged)
    shade = {}
    for v in merged.verts:
        n = v.normal
        tangent = n.orthogonal().normalized()
        bitangent = n.cross(tangent)
        origin = v.co + n * 0.002
        hits = sum(
            tree.ray_cast(origin, n * 0.62 + tangent * cos(t) + bitangent * sin(t), 0.14)[0] is not None
            for t in (0, 1.57, 3.14, 4.71)
        )
        shade[v] = 1 - 0.13 * hits
    uv = merged.loops.layers.uv.new()
    color = merged.loops.layers.color.new("Color")
    for f, rgb in zip(merged.faces, colors, strict=True):
        axis = max(range(3), key=lambda i: abs(f.normal[i]))
        for loop in f.loops:
            x, y, z = loop.vert.co
            loop[uv].uv = ((y, z), (x, z), (x, y))[axis]
            loop[color] = (*rgb, shade[loop.vert])
    merged.to_mesh(mesh)
    merged.free()
    mesh.color_attributes.active_color_index = 0
    mesh.color_attributes.render_color_index = 0
    for kind in slots:
        mesh.materials.append(bpy.data.materials.get(kind) or bpy.data.materials.new(kind))
    obj = bpy.data.objects.new(key, mesh)
    bpy.context.collection.objects.link(obj)
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / (key + ".glb")),
        export_format="GLB",
        export_vertex_color="ACTIVE",
        export_materials="EXPORT",
    )
    bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.meshes.remove(mesh)


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(Path(__file__).with_name("throw_pillows_01.glb")))
    pillows = [o.data.copy() for o in bpy.context.scene.objects]
    for obj in list(bpy.context.scene.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    OUT.mkdir(exist_ok=True)
    for item in catalog():
        if "modelPath" not in item:
            export(item)
