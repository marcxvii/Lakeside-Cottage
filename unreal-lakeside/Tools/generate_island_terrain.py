#!/usr/bin/env python3
"""Generate deterministic Lakeside island terrain mesh (.obj) + scatter/trail metadata.

Pure Python (no Unreal dependency). Can be imported by Editor Python scripts
so every rock, tree, lamp, pier, plane, and PlayerStart snaps exactly to the
same mathematical surface island_height(x, y).

Coordinate convention (UE centimeters, Z-up):
  - Outer ocean lies to the West (X < -20000), sea level WATER_Z = -180.
  - Coastal plane landing pad: (-20200, -4500) -> PlayerStart (-19000, -4200).
  - Hiking trail climbs gently East/South-East (~185m), crosses a TidewatchLite
    boardwalk ravine around (-10100, -6200), then opens at the high Reveal
    overlook (-5600, -4800, Z~760) looking down NE across the inland lake to
    the player's cabin (0, 0, 158) and Lao Gu's pier shed (-2600, 6200).
  - Player cabin terrace stays flat at Z = 0 inside R = 1150cm for full M0 C++
    interactable compatibility.
"""

from __future__ import annotations

import json
import math
import random
from pathlib import Path

WATER_Z = -180.0

# World bounding box (cm): 520m x 440m
X_MIN, X_MAX = -28000.0, 24000.0
Y_MIN, Y_MAX = -22000.0, 22000.0
NX, NY = 181, 153  # ~2.9m grid spacing

TRAIL_POINTS = [
    (-19000.0, -4200.0, -25.0),  # P0: coastal arrival spawn (plane behind at -X)
    (-17200.0, -5000.0, 165.0),  # P1: coastal pebble rise
    (-14600.0, -5900.0, 410.0),  # P2: pine bend
    (-11600.0, -6400.0, 580.0),  # P3: boardwalk west head
    (-8600.0, -6000.0, 690.0),   # P4: boardwalk east head (spans ravine)
    (-5600.0, -4800.0, 760.0),   # P5: high Reveal overlook
    (-3200.0, -2800.0, 390.0),   # P6: descent bend
    (-1700.0, -1100.0, 105.0),   # P7: terrace approach
    (-1050.0, 0.0, 0.0),         # P8: cabin terrace step
]

PLANE_POS = (-20250.0, -4550.0)
SPAWN_POS = (-19000.0, -4200.0)
REVEAL_POS = (-5600.0, -4800.0)
SHED_POS = (-2600.0, 6200.0)
LAKE_CENTER = (-4200.0, 1900.0)
LAKE_RX, LAKE_RY = 3100.0, 5100.0


def _smoothstep(edge0: float, edge1: float, x: float) -> float:
    if edge1 == edge0:
        return 0.0
    t = max(0.0, min(1.0, (x - edge0) / (edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def _lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def _hash2(ix: int, iy: int) -> float:
    n = ix * 374761393 + iy * 668265263
    n = (n ^ (n >> 13)) * 1274126177
    n = n ^ (n >> 16)
    return (n & 0xFFFFFF) / float(0xFFFFFF)


def _value_noise(x: float, y: float) -> float:
    ix = math.floor(x)
    iy = math.floor(y)
    fx = x - ix
    fy = y - iy
    ux = fx * fx * (3.0 - 2.0 * fx)
    uy = fy * fy * (3.0 - 2.0 * fy)
    a = _hash2(ix, iy)
    b = _hash2(ix + 1, iy)
    c = _hash2(ix, iy + 1)
    d = _hash2(ix + 1, iy + 1)
    return _lerp(_lerp(a, b, ux), _lerp(c, d, ux), uy)


def fbm(x: float, y: float, octaves: int = 4) -> float:
    val = 0.0
    amp = 0.5
    freq = 1.0
    norm = 0.0
    for _ in range(octaves):
        val += amp * (_value_noise(x * freq, y * freq) * 2.0 - 1.0)
        norm += amp
        amp *= 0.5
        freq *= 2.03
    return val / norm if norm else 0.0


def _dist_to_polyline(x: float, y: float, pts: list[tuple[float, float, float]]):
    best_d2 = 1e30
    best_z = 0.0
    best_seg = 0
    best_t = 0.0
    for i in range(len(pts) - 1):
        ax, ay, az = pts[i]
        bx, by, bz = pts[i + 1]
        vx, vy = bx - ax, by - ay
        len2 = vx * vx + vy * vy
        t = 0.0 if len2 < 1e-6 else max(0.0, min(1.0, ((x - ax) * vx + (y - ay) * vy) / len2))
        px, py = ax + vx * t, ay + vy * t
        d2 = (x - px) ** 2 + (y - py) ** 2
        if d2 < best_d2:
            best_d2 = d2
            best_z = _lerp(az, bz, t)
            best_seg = i
            best_t = t
    return math.sqrt(best_d2), best_z, best_seg, best_t


def _lake_sdf(x: float, y: float) -> float:
    """Negative inside inland lake, positive on shore."""
    dx = (x - LAKE_CENTER[0]) / LAKE_RX
    dy = (y - LAKE_CENTER[1]) / LAKE_RY
    warp = 0.14 * fbm(x * 0.00022 + 3.1, y * 0.00022 - 1.7, 3)
    return math.sqrt(dx * dx + dy * dy) - 1.0 + warp


def island_height(x: float, y: float) -> float:
    """Deterministic world terrain height in cm."""
    # Base coastal rise moving east (+X)
    coast_edge = -20500.0 + 1800.0 * fbm(0.5, y * 0.00014 + 2.3, 3)
    coast_t = _smoothstep(coast_edge - 4200.0, coast_edge + 3800.0, x)
    h = _lerp(-620.0, 220.0, coast_t)

    # Gentle rolling forested hills across the island interior
    h += 240.0 * fbm(x * 0.00011 + 1.4, y * 0.00011 - 0.8, 4) * coast_t
    h += 65.0 * fbm(x * 0.00038 - 2.1, y * 0.00038 + 4.2, 3) * coast_t

    # Coastal pine ridge south of the inland lake (holds the hiking trail & Reveal)
    ridge_d = math.sqrt(((x + 9200.0) / 8600.0) ** 2 + ((y + 6200.0) / 4800.0) ** 2)
    h += 620.0 * math.exp(-ridge_d * ridge_d * 1.45)

    # Ravine under the Tidewatch boardwalk (segment 3: (-11600,-6400) -> (-8600,-6000))
    ravine_dx = (x + 10100.0) / 1150.0
    ravine_dy = (y + 6200.0) / 3600.0
    h -= 320.0 * math.exp(-(ravine_dx * ravine_dx * 1.8 + ravine_dy * ravine_dy * 0.9))

    # Distant Nordic mountain backdrop (East, North-East, South-East, North)
    back_e = _smoothstep(4500.0, 22000.0, x)
    back_n = _smoothstep(8500.0, 21000.0, y)
    back_s = _smoothstep(-9500.0, -21000.0, y)
    mtn_mask = max(back_e, back_n * 0.72, back_s * 0.65)
    mtn_shape = 0.55 + 0.45 * abs(fbm(x * 0.00010 + 7.2, y * 0.00010 + 1.1, 4))
    h += 3900.0 * (mtn_mask ** 1.45) * mtn_shape * coast_t

    # Far headland across the bay to the NW for scenic ocean framing
    head_d = math.sqrt(((x + 23500.0) / 5500.0) ** 2 + ((y - 12500.0) / 9000.0) ** 2)
    h += 1450.0 * math.exp(-head_d * head_d * 1.3)

    # Carve inland lake basin
    lsdf = _lake_sdf(x, y)
    if lsdf < 0.35:
        lake_blend = 1.0 - _smoothstep(-0.35, 0.32, lsdf)
        lake_floor = -520.0 + 40.0 * fbm(x * 0.0004, y * 0.0004, 2)
        h = _lerp(h, lake_floor, lake_blend)

    # Flatten coastal plane landing pad (keeps Cessna 172 and spawn flush)
    d_plane = math.sqrt((x - PLANE_POS[0]) ** 2 + (y - PLANE_POS[1]) ** 2)
    if d_plane < 2600.0:
        w_plane = 1.0 - _smoothstep(950.0, 2500.0, d_plane)
        h = _lerp(h, -42.0, w_plane)

    # Carve smooth hiking trail bed (skip ravine segment 3 where boardwalk spans)
    dt, tz, seg, _ = _dist_to_polyline(x, y, TRAIL_POINTS)
    if seg != 3 and dt < 920.0:
        wt = 1.0 - _smoothstep(230.0, 880.0, dt)
        h = _lerp(h, tz, wt * 0.94)
    elif seg == 3 and dt < 520.0:
        # Leave ravine carved underneath the elevated boardwalk
        pass

    # Reveal overlook small flat viewpoint shelf
    d_rev = math.sqrt((x - REVEAL_POS[0]) ** 2 + (y - REVEAL_POS[1]) ** 2)
    if d_rev < 1200.0:
        w_rev = 1.0 - _smoothstep(420.0, 1180.0, d_rev)
        h = _lerp(h, 760.0, w_rev)

    # Flatten player cabin terrace at Z = 0 (preserves M0 C++ actors)
    d_cab = math.sqrt(x * x + y * y)
    if d_cab < 2100.0:
        w_cab = 1.0 - _smoothstep(1150.0, 2050.0, d_cab)
        h = _lerp(h, 0.0, w_cab)

    # Flatten Lao Gu pier shed terrace at Z = 10
    d_shed = math.sqrt((x - SHED_POS[0]) ** 2 + (y - SHED_POS[1]) ** 2)
    if d_shed < 1800.0:
        w_shed = 1.0 - _smoothstep(850.0, 1750.0, d_shed)
        h = _lerp(h, 10.0, w_shed)

    return h


def surface_kind(x: float, y: float, z: float, slope_z: float) -> str:
    """Classify terrain vertex/point for vertex colors & PCG exclusion."""
    dt, _, seg, _ = _dist_to_polyline(x, y, TRAIL_POINTS)
    if seg != 3 and dt < 290.0 and z > WATER_Z + 10.0:
        return "trail"
    if math.sqrt((x - PLANE_POS[0]) ** 2 + (y - PLANE_POS[1]) ** 2) < 1300.0:
        return "gravel"
    if z < WATER_Z + 55.0:
        return "beach"
    if slope_z < 0.80 or z > 1550.0:
        return "rock"
    return "grass"


def build_obj_and_meta(out_dir: Path):
    out_dir.mkdir(parents=True, exist_ok=True)
    obj_path = out_dir / "SM_IslandTerrain.obj"
    meta_path = out_dir / "island_meta.json"

    dx = (X_MAX - X_MIN) / (NX - 1)
    dy = (Y_MAX - Y_MIN) / (NY - 1)

    heights = [[0.0] * NX for _ in range(NY)]
    for j in range(NY):
        y = Y_MIN + j * dy
        for i in range(NX):
            x = X_MIN + i * dx
            heights[j][i] = island_height(x, y)

    # UE 5.9 Interchange OBJ importer maps OBJ (x, y, z) -> UE (x, -y, z).
    # Writing (x, -y, z) restores exact UE Z-up (x, y, z) matching island_height(x, y).
    with obj_path.open("w", encoding="utf-8") as f:
        f.write("# Lakeside Cottage M1 Island Terrain (cm, OBJ (x,-y,z) -> UE (x,y,z))\n")
        for j in range(NY):
            y = Y_MIN + j * dy
            for i in range(NX):
                x = X_MIN + i * dx
                z = heights[j][i]
                f.write(f"v {x:.2f} {-y:.2f} {z:.2f}\n")
        # Macro tiling UVs (1 tile per 12m = 1200cm)
        for j in range(NY):
            y = Y_MIN + j * dy
            for i in range(NX):
                x = X_MIN + i * dx
                f.write(f"vt {(x - X_MIN) / 1200.0:.4f} {(y - Y_MIN) / 1200.0:.4f}\n")
        # Smooth normals (matching UE (x, -y, z) flip)
        for j in range(NY):
            jm = max(0, j - 1)
            jp = min(NY - 1, j + 1)
            for i in range(NX):
                im = max(0, i - 1)
                ip = min(NX - 1, i + 1)
                dhdx = (heights[j][ip] - heights[j][im]) / ((ip - im) * dx)
                dhdy = (heights[jp][i] - heights[jm][i]) / ((jp - jm) * dy)
                nx, ny, nz = -dhdx, dhdy, 1.0
                ln = math.sqrt(nx * nx + ny * ny + nz * nz)
                f.write(f"vn {nx / ln:.4f} {ny / ln:.4f} {nz / ln:.4f}\n")
        for j in range(NY - 1):
            row0 = j * NX
            row1 = (j + 1) * NX
            for i in range(NX - 1):
                a = row0 + i + 1
                b = row0 + i + 2
                c = row1 + i + 2
                d = row1 + i + 1
                # Flipping y -> -y mirrors handedness across XZ, so reverse winding
                # to (a, c, b) and (a, d, c) so geometric face normals point +Z (upward).
                f.write(f"f {a}/{a}/{a} {c}/{c}/{c} {b}/{b}/{b}\n")
                f.write(f"f {a}/{a}/{a} {d}/{d}/{d} {c}/{c}/{c}\n")

    # Deterministic vegetation/rock/lamp scatter avoiding trail, lake, cabins, and Reveal sightline
    rng = random.Random(20261222)
    trees = []
    ferns = []
    shrubs = []
    rocks = []
    reeds = []

    def is_sightline_corridor(x: float, y: float) -> bool:
        # Keep the Reveal view corridor from (-5600, -4800) to cabin (0, 0) & lake center clear
        d_cab, _, _, _ = _dist_to_polyline(x, y, [(-5600.0, -4800.0, 0.0), (0.0, 0.0, 0.0)])
        if d_cab < 1250.0:
            return True
        d_lake, _, _, _ = _dist_to_polyline(x, y, [(-5600.0, -4800.0, 0.0), (-4200.0, 1900.0, 0.0)])
        if d_lake < 1550.0:
            return True
        # Keep cabin hero front window looking out over lake clear
        if -4800.0 < x < 1100.0 and -1200.0 < y < 1200.0:
            return True
        return False

    for _ in range(950):
        x = rng.uniform(-19500.0, 12500.0)
        y = rng.uniform(-14500.0, 15500.0)
        z = island_height(x, y)
        if z < WATER_Z + 95.0 or z > 1850.0:
            continue
        if math.sqrt(x * x + y * y) < 1450.0:
            continue
        if math.sqrt((x - SHED_POS[0]) ** 2 + (y - SHED_POS[1]) ** 2) < 1250.0:
            continue
        if math.sqrt((x - PLANE_POS[0]) ** 2 + (y - PLANE_POS[1]) ** 2) < 2200.0:
            continue
        dt, _, _, _ = _dist_to_polyline(x, y, TRAIL_POINTS)
        if dt < 520.0:
            continue
        if is_sightline_corridor(x, y):
            continue
        if len(trees) < 310:
            trees.append([round(x, 1), round(y, 1), round(z, 1), round(rng.uniform(0.8, 1.35), 2), round(rng.uniform(0, 360), 1)])

    # Ferns & shrubs near the hiking trail and clearing edges (natural depth)
    for _ in range(700):
        x = rng.uniform(-19500.0, 4500.0)
        y = rng.uniform(-9800.0, 9500.0)
        z = island_height(x, y)
        if z < WATER_Z + 55.0 or z > 1150.0:
            continue
        dt, _, seg, _ = _dist_to_polyline(x, y, TRAIL_POINTS)
        near_trail = 310.0 < dt < 1600.0
        if not near_trail and rng.random() > 0.25:
            continue
        if math.sqrt(x * x + y * y) < 1100.0:
            continue
        if math.sqrt((x - SHED_POS[0]) ** 2 + (y - SHED_POS[1]) ** 2) < 950.0:
            continue
        if math.sqrt((x - PLANE_POS[0]) ** 2 + (y - PLANE_POS[1]) ** 2) < 1400.0:
            continue
        if rng.random() < 0.62 and len(ferns) < 220:
            ferns.append([round(x, 1), round(y, 1), round(z, 1), round(rng.uniform(0.85, 1.65), 2), round(rng.uniform(0, 360), 1)])
        elif len(shrubs) < 140:
            shrubs.append([round(x, 1), round(y, 1), round(z, 1), round(rng.uniform(0.9, 1.8), 2), round(rng.uniform(0, 360), 1)])

    # Coastal & lakeshore boulders / mossy rocks
    for _ in range(520):
        x = rng.uniform(-22200.0, 6500.0)
        y = rng.uniform(-12500.0, 13000.0)
        z = island_height(x, y)
        lsdf = _lake_sdf(x, y)
        on_coast = -22200.0 < x < -17000.0 and WATER_Z - 90.0 < z < WATER_Z + 280.0
        on_lake = -0.18 < lsdf < 0.28
        if not (on_coast or on_lake) and rng.random() > 0.14:
            continue
        dt, _, _, _ = _dist_to_polyline(x, y, TRAIL_POINTS)
        if dt < 650.0:
            continue
        if math.sqrt((x - PLANE_POS[0]) ** 2 + (y - PLANE_POS[1]) ** 2) < 1550.0:
            continue
        if math.sqrt(x * x + y * y) < 1550.0:
            continue
        if math.sqrt((x - SHED_POS[0]) ** 2 + (y - SHED_POS[1]) ** 2) < 1200.0:
            continue
        if math.sqrt((x + 2950.0) ** 2 + (y + 2100.0) ** 2) < 900.0:
            continue
        if len(trees) >= 0 and len(rocks) < 120:
            rocks.append([round(x, 1), round(y, 1), round(z, 1), round(rng.uniform(0.75, 1.9), 2), round(rng.uniform(0, 360), 1)])

    # Lakeshore reeds / bulrush
    for _ in range(420):
        ang = rng.uniform(0, math.tau)
        rad = rng.uniform(0.88, 1.06)
        x = LAKE_CENTER[0] + math.cos(ang) * LAKE_RX * rad
        y = LAKE_CENTER[1] + math.sin(ang) * LAKE_RY * rad
        z = island_height(x, y)
        if WATER_Z - 65.0 < z < WATER_Z + 55.0:
            if math.sqrt(x * x + y * y) < 1100.0:
                continue
            if len(reeds) < 110:
                reeds.append([round(x, 1), round(y, 1), round(z, 1), round(rng.uniform(0.9, 1.5), 2), round(rng.uniform(0, 360), 1)])

    # Trail marker lamps (subtle warm knee-height wooden posts)
    lamps = []
    for i in range(len(TRAIL_POINTS) - 1):
        ax, ay, _ = TRAIL_POINTS[i]
        bx, by, _ = TRAIL_POINTS[i + 1]
        seg_len = math.hypot(bx - ax, by - ay)
        steps = max(1, int(seg_len // 1700))
        dxn = -(by - ay) / max(seg_len, 1.0)
        dyn = (bx - ax) / max(seg_len, 1.0)
        for s in range(steps):
            t = (s + 0.5) / steps
            side = 1.0 if (i + s) % 2 == 0 else -1.0
            lx = _lerp(ax, bx, t) + dxn * side * 240.0
            ly = _lerp(ay, by, t) + dyn * side * 240.0
            lz = island_height(lx, ly) if i != 3 else _lerp(TRAIL_POINTS[i][2], TRAIL_POINTS[i + 1][2], t)
            lamps.append([round(lx, 1), round(ly, 1), round(lz, 1), i])

    # Gravel trail stepping ribbons (flat surface markers along trail bed)
    trail_samples = []
    for i in range(len(TRAIL_POINTS) - 1):
        if i == 3:
            continue  # boardwalk segment
        ax, ay, az = TRAIL_POINTS[i]
        bx, by, bz = TRAIL_POINTS[i + 1]
        seg_len = math.hypot(bx - ax, by - ay)
        yaw = math.degrees(math.atan2(by - ay, bx - ax))
        n = max(2, int(seg_len // 420))
        for k in range(n):
            t = (k + 0.5) / n
            sx, sy = _lerp(ax, bx, t), _lerp(ay, by, t)
            sz = island_height(sx, sy)
            t2 = min(1.0, t + 0.05)
            sz2 = island_height(_lerp(ax, bx, t2), _lerp(ay, by, t2))
            ds = max(1.0, seg_len * max(0.01, t2 - t))
            pitch = math.degrees(math.atan2(sz2 - sz, ds))
            trail_samples.append([round(sx, 1), round(sy, 1), round(sz + 3.0, 1), round(pitch, 2), round(yaw, 2)])

    meta = {
        "water_z": WATER_Z,
        "bounds": [X_MIN, X_MAX, Y_MIN, Y_MAX],
        "trail_points": TRAIL_POINTS,
        "plane_pos": [PLANE_POS[0], PLANE_POS[1], island_height(*PLANE_POS)],
        "spawn_pos": [SPAWN_POS[0], SPAWN_POS[1], island_height(*SPAWN_POS)],
        "reveal_pos": [REVEAL_POS[0], REVEAL_POS[1], island_height(*REVEAL_POS)],
        "shed_pos": [SHED_POS[0], SHED_POS[1], island_height(*SHED_POS)],
        "trees": trees,
        "ferns": ferns,
        "shrubs": shrubs,
        "rocks": rocks,
        "reeds": reeds,
        "lamps": lamps,
        "trail_samples": trail_samples,
    }
    meta_path.write_text(json.dumps(meta, indent=2), encoding="utf-8")
    print(f"Wrote {obj_path} ({NX}x{NY} verts) and {meta_path}: "
          f"trees={len(trees)} ferns={len(ferns)} shrubs={len(shrubs)} "
          f"rocks={len(rocks)} reeds={len(reeds)} lamps={len(lamps)}")


if __name__ == "__main__":
    out = Path(__file__).resolve().parent.parent / "Saved" / "M1Island"
    build_obj_and_meta(out)
