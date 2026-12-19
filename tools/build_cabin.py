"""Rebuild the cabin kit with Python 3.11, bpy==4.3.0 and numpy<2.

Dimensions are metres in Godot XYZ. Each object is one material batch with
its own local origin. The runtime assigns the existing biome PBR textures.
"""
from pathlib import Path
from random import Random
from math import cos, sin
import bpy
import bmesh

bpy.ops.wm.read_factory_settings(use_empty=True)
rng = Random(29)
bm = bmesh.new()


def timber(w, h, d, x=0, y=0, z=0, bevel=.009, angle=0, taper=0):
    verts = bmesh.ops.create_cube(bm, size=1)["verts"]
    for v in verts:
        u, t, a = v.co
        u *= w - (a + .5) * taper
        a *= h
        v.co = (x + u*cos(angle) - a*sin(angle), t*d - z, y + a*cos(angle) + u*sin(angle))
    edges = list({e for v in verts for e in v.link_edges})
    bmesh.ops.bevel(bm, geom=edges, offset=min(bevel, min(w, h, d)*.24),
                    segments=2, affect='EDGES', profile=.55)


def finish(name):
    bm.normal_update()
    uv = bm.loops.layers.uv.new()
    for face in bm.faces:
        axis = max(range(3), key=lambda i: abs(face.normal[i]))
        center = face.calc_center_median()
        for loop in face.loops:
            x, y, z = loop.vert.co
            u, v = ((-y, z), (x, z), (x, y))[axis]
            if name == "Pane" and axis == 1:
                u, v = x / 4 + .5, z / 2.2 + .5
            elif axis == 1 and (name.startswith("Boards") or name == "Door"):
                # Keep the scanned plank seams out of each bevel. The exporter
                # flips V, and the game's wood material tiles 0.46 times/m.
                edges = [0, 139, 256, 380, 484, 589, 713, 817, 922, 1024]
                if name == "Door":
                    row = round(center.x / .1685) + 3
                    fraction = .5 + (x - (row - 3) * .1685) / .169
                    u = z + 1.09
                else:
                    middle = (int(name[6:]) - 1) / 2
                    row = round(center.z / .242 + middle)
                    fraction = .5 - (z / .242 + middle - row)
                    u = x + 1.26
                i = row % 9
                v = (edges[i] + 6 + fraction*(edges[i+1]-edges[i]-12)) / 1024
                v = 1 - v / .46
            loop[uv].uv = (u, v)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm.clear()


timber(.18, 2.9, .18, bevel=.013)
finish("Post")
timber(3, .16, .18, bevel=.012)
finish("Rail")
timber(6, .12, 5)
finish("Slab")
timber(4, 2.2, .03, bevel=.004)
finish("Pane")
timber(2.5, 2.9, .16)
finish("Panel")
for count in (1, 2, 3, 12):
    for i in range(count):
        timber(2.52, .242, rng.uniform(.164, .187), 0, (i-(count-1)/2)*.242, bevel=.014)
    finish("Boards%d" % count)

for i in range(7):
    timber(.169, 2.18, .08, (i-3)*.1685, bevel=.007)
finish("Door")
for y in (-.64, .66):
    for x in (-.49, .49):
        timber(.047, .047, .13, x, y, bevel=.01)
timber(.085, .29, .098, .43, -.05)
finish("Hardware")
for i in range(11):
    timber(6.4, .14, .223, z=(i-5)*2.45/11)
finish("Deck")
for i in range(2):
    for n, span, depth, side in [(12, 6.72, 5.52, False), (10, 5.52, 6.72, True)]:
        step = span/n
        for j in range(n+i):
            left = max(0, j-i*.5)*step
            right = min(n, j+1-i*.5)*step
            mid = (left+right-span)/2
            for sign in (-1, 1):
                edge = sign*(depth/2-rng.uniform(.087,.10))
                length = right-left
                timber(.2 if side else length, .175, length if side else .2,
                       edge if side else mid, (i-.5)*.175, mid if side else edge, .019)
timber(6.55, .34, 5.36)
finish("Masonry")
for i in range(7):
    timber(.68, .2, .68, y=-.675+.2*i, bevel=.017)
    for sign in (-1, 1):
        timber(.35, .2, .69, sign*.17, -.675+.2*i, bevel=.012)
timber(.82, .11, .82, y=.68)
timber(.61, .045, .61, y=.75)
finish("Chimney")

# Horizontal courses meet the underside of the rake boards.
for i in range(6):
    timber(6.49-i*1.06, .217, .17, y=.108+i*.217, taper=1.055)
finish("Gable")
timber(.16, 1.29, .23, y=.645)
for side in (-1, 1):
    timber(1.45, .115, .21, side*.64, .42, angle=-side*.53)
finish("Truss")

# Continuous decking beneath staggered slate courses. Positive X points uphill.
timber(3.86, .125, 6.45)
for i in range(15):
    for j in range(20+i%2):
        a, b = max(0, j-i%2*.5), min(20, j+1-i%2*.5)
        timber(.269, .042, (b-a)*.3225-.003, (i-7)*3.86/15,
               rng.uniform(.079,.088), (a+b-20)*.16125, .005, -.052)
finish("Slate")
for j in range(16):
    timber(.29, .13, .405, z=(j-7.5)*.403125, bevel=.03)
finish("Ridge")
for sign in (-1, 1):
    timber(.025, .133, 6.5, x=sign*.086, bevel=.006)
timber(.19, .024, 6.5, y=-.059)
for j in range(9):
    timber(.215, .032, .048, y=-.08, z=(j-4)*.77)
for sign in (-1, 1):
    timber(.196, .14, .025, z=sign*3.25, bevel=.005)
finish("Gutter")
for sign in (-1, 1):
    timber(.58, .115, .13, sign*1.055, -.205, angle=-sign*.78)
timber(2.9, .14, .18)
timber(3.08, .06, .27, y=.09)
finish("Arch")
# Front elevation details are batched by finish, including tenons and stops.
for side in (-1, 1):
    for i in range(8):
        timber(.046, 2.75, .102, side*(2.21+i*.112), 1.75, .115)
finish("Fins")
for side in (-1, 1):
    for i in range(6):
        timber(.035, 2.32, .062, side*(1.56+i*.246), 1.75, .11)
    for i in range(5):
        timber(1.34, .036, .06, side*2.175, .6+i*.575, .142)
finish("Lattice")
for side in (-1, 1):
    timber(.24, 2.58, .29, side*.83, 1.64)
    for y, width, height in [(.47, .36, .24), (.64, .31, .1), (2.63, .32, .13), (2.74, .38, .1)]:
        timber(width, height, width, side*.83, y)
finish("Portico")
for side in (-1, 1):
    timber(.13, .56, .18, side*.875, 2.62, .13)
    timber(.15, .14, .84, side*.875, 2.93, .4)
    # Stepped corbel under the cantilever.
    timber(.15, .18, .38, side*.875, 2.77, .26)
timber(2.22, .095, .94, 0, 3.04, .424)
finish("Porch")
bm.free()
out = Path(__file__).resolve().parents[1]/"godot-lakeside/assets/architecture/cabin.glb"
out.parent.mkdir(exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(out), export_format='GLB', export_materials='NONE')
