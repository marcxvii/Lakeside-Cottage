#!/usr/bin/env python3
"""Generate deterministic Lakeside island terrain mesh (.obj) + dense forest/bay metadata.

Pure Python (no Unreal dependency). Can be imported by Editor Python scripts
so every rock, tree, lamp, pier, plane, and PlayerStart snaps exactly to the
same mathematical surface island_height(x, y).

Coordinate convention (UE centimeters, Z-up):
  - Outer open ocean lies to the West (X < -20000), sea level WATER_Z = -180.
  - A wide crescent arrival bay wraps right behind the landing beach so turning
    around at spawn immediately reveals the parked Cessna 172 and the sparkling sea.
  - Coastal plane landing pad: (-19600, -4250) -> PlayerStart (-18850, -4200).
  - Hiking trail enters a dense, towering coastal pine forest right off the beach,
    climbs East/South-East (~185m), crosses a TidewatchLite boardwalk ravine around
    (-10100, -6200), then opens at the high Reveal overlook (-5600, -4800, Z~760)
    looking down across the inland lake to the spacious 100 m² lakeside lodge (0, 0)
    and Lao Gu's pier shed (-2600, 6200).
  - Player lodge terrace stays strictly flat at Z = 0 inside R = 1400cm so the
    12.0m x 8.4m house + wrap-around deck + 18cm gentle stairs sit completely flush.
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
    (-18850.0, -4200.0, 15.0),   # P0: coastal arrival spawn (plane + ocean directly behind at -X)
    (-17200.0, -4950.0, 165.0),  # P1: coastal forest threshold
    (-14600.0, -5900.0, 410.0),  # P2: deep pine tunnel bend
    (-11600.0, -6400.0, 580.0),  # P3: boardwalk west head
    (-8600.0, -6000.0, 690.0),   # P4: boardwalk east head (spans ravine)
    (-5600.0, -4800.0, 760.0),   # P5: high Reveal overlook
    (-3200.0, -2800.0, 390.0),   # P6: descent bend
    (-1850.0, -1100.0, 105.0),   # P7: terrace approach
    (-1050.0, -180.0, 0.0),      # P8: right in front of wide lodge entry stairs
]

PLANE_POS = (-19620.0, -4240.0)
SPAWN_POS = (-18850.0, -4200.0)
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
    # Curved coastal bay opening right behind the landing beach (centered near Y=-4200)
    bay_indent = 1650.0 * math.exp(-((y + 4200.0) / 3800.0) ** 2)
    coast_edge = -20500.0 + bay_indent + 1350.0 * fbm(0.5, y * 0.00014 + 2.3, 3)
    # Smooth natural beach slope from sea floor (-640) up onto the island (+210)
    coast_t = _smoothstep(coast_edge - 3600.0, coast_edge + 2600.0, x)
    h = _lerp(-640.0, 210.0, coast_t)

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

    # Framing headlands flanking the arrival ocean cove (NW and SW far shores)
    head_nw = math.sqrt(((x + 24200.0) / 5200.0) ** 2 + ((y - 12200.0) / 7600.0) ** 2)
    h += 1550.0 * math.exp(-head_nw * head_nw * 1.35)
    head_sw = math.sqrt(((x + 24600.0) / 4800.0) ** 2 + ((y + 15800.0) / 6800.0) ** 2)
    h += 1180.0 * math.exp(-head_sw * head_sw * 1.35)

    # Carve inland lake basin
    lsdf = _lake_sdf(x, y)
    if lsdf < 0.35:
        lake_blend = 1.0 - _smoothstep(-0.35, 0.32, lsdf)
        lake_floor = -520.0 + 40.0 * fbm(x * 0.0004, y * 0.0004, 2)
        h = _lerp(h, lake_floor, lake_blend)

    # Flatten coastal plane landing pad smoothly (slopes straight into ocean to the West!)
    d_plane = math.sqrt((x - PLANE_POS[0]) ** 2 + (y - PLANE_POS[1]) ** 2)
    if d_plane < 1950.0 and x > -20550.0:
        w_plane = (1.0 - _smoothstep(650.0, 1850.0, d_plane)) * _smoothstep(-20550.0, -19850.0, x)
        h = _lerp(h, -15.0, w_plane)

    # Carve a gentle wide view-slope directly west of the Cessna so sea level is crystal clear
    if x < -19900.0 and abs(y + 4250.0) < 3800.0:
        bay_w = (1.0 - _smoothstep(1800.0, 3800.0, abs(y + 4250.0)))
        sea_t = _smoothstep(-19900.0, -21600.0, x)
        target_sea = _lerp(-60.0, -560.0, sea_t)
        h = _lerp(h, target_sea, bay_w * sea_t * 0.92)

    # Carve smooth hiking trail bed (skip ravine segment 3 where boardwalk spans)
    dt, tz, seg, _ = _dist_to_polyline(x, y, TRAIL_POINTS)
    if seg != 3 and dt < 860.0:
        wt = 1.0 - _smoothstep(200.0, 820.0, dt)
        h = _lerp(h, tz, wt * 0.94)

    # Reveal overlook small flat viewpoint shelf
    d_rev = math.sqrt((x - REVEAL_POS[0]) ** 2 + (y - REVEAL_POS[1]) ** 2)
    if d_rev < 1200.0:
        w_rev = 1.0 - _smoothstep(420.0, 1180.0, d_rev)
        h = _lerp(h, 760.0, w_rev)

    # Flatten spacious player lodge terrace at Z = 0 (supports 12.0m x 8.4m house + wrap deck + wide steps)
    d_cab = math.sqrt((x + 120.0) ** 2 + y * y)
    if d_cab < 2500.0:
        w_cab = 1.0 - _smoothstep(1400.0, 2450.0, d_cab)
        h = _lerp(h, 0.0, w_cab)

    # Flatten Lao Gu pier shed terrace at Z = 10
    d_shed = math.sqrt((x - SHED_POS[0]) ** 2 + (y - SHED_POS[1]) ** 2)
    if d_shed < 1800.0:
        w_shed = 1.0 - _smoothstep(850.0, 1750.0, d_shed)
        h = _lerp(h, 10.0, w_shed)

    return h


def surface_kind(x: float, y: float, z: float, slope_z: float) -> str:
    dt, _, seg, _ = _dist_to_polyline(x, y, TRAIL_POINTS)
    if seg != 3 and dt < 260.0 and z > WATER_Z + 10.0:
        return "trail"
    if math.sqrt((x - PLANE_POS[0]) ** 2 + (y - PLANE_POS[1]) ** 2) < 980.0:
        return "gravel"
    if z < WATER_Z + 105.0:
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
    with obj_path.open("w", encoding="utf-8") as f:
        f.write("# Lakeside Cottage Island Terrain (cm, OBJ (x,-y,z) -> UE (x,y,z))\n")
        for j in range(NY):
            y = Y_MIN + j * dy
            for i in range(NX):
                x = X_MIN + i * dx
                z = heights[j][i]
                f.write(f"v {x:.2f} {-y:.2f} {z:.2f}\n")
        for j in range(NY):
            y = Y_MIN + j * dy
            for i in range(NX):
                x = X_MIN + i * dx
                f.write(f"vt {(x - X_MIN) / 1200.0:.4f} {(y - Y_MIN) / 1200.0:.4f}\n")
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
                f.write(f"f {a}/{a}/{a} {c}/{c}/{c} {b}/{b}/{b}\n")
                f.write(f"f {a}/{a}/{a} {d}/{d}/{d} {c}/{c}/{c}\n")

    # Deterministic dense forest, understory, boulder, and reed scatter
    rng = random.Random(20261223)
    trees = []
    hero_pines = []
    ferns = []
    shrubs = []
    grass = []
    rocks = []
    logs = []
    reeds = []

    def is_lodge_clear(x: float, y: float, pad: float = 0.0) -> bool:
        # Lodge X in [-420, 420], Y in [-600, 600], front deck X in [-760, -420], Y in [-760, 680]
        return (-1080.0 - pad < x < 720.0 + pad) and (-980.0 - pad < y < 900.0 + pad)

    def is_ocean_view_clear(x: float, y: float) -> bool:
        # Keep the strip right behind the Cessna straight out to the western ocean open!
        return x < -19050.0 and abs(y + 4240.0) < 2300.0

    def is_sightline_corridor(x: float, y: float) -> bool:
        # Keep the Reveal view corridor open so the forest dramatically breaks onto the lake & lodge
        d_cab, _, _, _ = _dist_to_polyline(x, y, [(-5600.0, -4800.0, 0.0), (-300.0, 0.0, 0.0)])
        if d_cab < 920.0:
            return True
        d_lake, _, _, _ = _dist_to_polyline(x, y, [(-5600.0, -4800.0, 0.0), (-4200.0, 1900.0, 0.0)])
        if d_lake < 1150.0:
            return True
        # Keep immediate view straight out the lodge's panoramic West lake glass unobstructed
        if -4600.0 < x < -650.0 and -650.0 < y < 950.0:
            return True
        return False

    # 1. Lush dense forest canopy right around the trailhead, hiking trail, ridge & lodge flanks!
    #    First pass: curated dense ring hugging the trail & arrival clearing (creates canopy tunnel!)
    for i in range(len(TRAIL_POINTS) - 1):
        ax, ay, _ = TRAIL_POINTS[i]
        bx, by, _ = TRAIL_POINTS[i + 1]
        seg_len = math.hypot(bx - ax, by - ay)
        nx = -(by - ay) / max(seg_len, 1.0)
        ny = (bx - ax) / max(seg_len, 1.0)
        n_steps = max(4, int(seg_len // 310))
        for k in range(n_steps):
            t = (k + rng.uniform(0.15, 0.85)) / n_steps
            cx, cy = _lerp(ax, bx, t), _lerp(ay, by, t)
            for side in (-1.0, 1.0):
                for ring in (0, 1, 2):
                    off = (330.0 + ring * 340.0 + rng.uniform(-70.0, 140.0)) * side
                    tx = cx + nx * off + rng.uniform(-110.0, 110.0)
                    ty = cy + ny * off + rng.uniform(-110.0, 110.0)
                    tz = island_height(tx, ty)
                    if tz < WATER_Z + 85.0 or tz > 1950.0:
                        continue
                    if is_lodge_clear(tx, ty, 240.0) or is_ocean_view_clear(tx, ty):
                        continue
                    if math.sqrt((tx - PLANE_POS[0]) ** 2 + (ty - PLANE_POS[1]) ** 2) < 920.0:
                        continue
                    if math.sqrt((tx - SHED_POS[0]) ** 2 + (ty - SHED_POS[1]) ** 2) < 900.0:
                        continue
                    dt, _, _, _ = _dist_to_polyline(tx, ty, TRAIL_POINTS)
                    if dt < 280.0:
                        continue
                    if is_sightline_corridor(tx, ty):
                        continue
                    # Don't block right in front of the Reveal viewpoint itself
                    if math.sqrt((tx - REVEAL_POS[0]) ** 2 + (ty - REVEAL_POS[1]) ** 2) < 620.0:
                        continue
                    sc = round(rng.uniform(0.95, 1.62), 2)
                    yaw = round(rng.uniform(0, 360), 1)
                    if i <= 1 and ring == 0 and len(hero_pines) < 28:
                        hero_pines.append([round(tx, 1), round(ty, 1), round(tz, 1), sc, yaw])
                    trees.append([round(tx, 1), round(ty, 1), round(tz, 1), sc, yaw])

    #    Second pass: broad dense island old-growth forest (fills hillsides & lake backdrop!)
    for _ in range(4600):
        if len(trees) >= 1750:
            break
        x = rng.uniform(-19800.0, 14000.0)
        y = rng.uniform(-15500.0, 16000.0)
        z = island_height(x, y)
        if z < WATER_Z + 85.0 or z > 2050.0:
            continue
        if is_lodge_clear(x, y, 220.0) or is_ocean_view_clear(x, y):
            continue
        if math.sqrt((x - SHED_POS[0]) ** 2 + (y - SHED_POS[1]) ** 2) < 920.0:
            continue
        if math.sqrt((x - PLANE_POS[0]) ** 2 + (y - PLANE_POS[1]) ** 2) < 920.0:
            continue
        dt, _, _, _ = _dist_to_polyline(x, y, TRAIL_POINTS)
        if dt < 290.0:
            continue
        if is_sightline_corridor(x, y):
            continue
        if math.sqrt((x - REVEAL_POS[0]) ** 2 + (y - REVEAL_POS[1]) ** 2) < 620.0:
            continue
        trees.append([round(x, 1), round(y, 1), round(z, 1), round(rng.uniform(0.82, 1.58), 2), round(rng.uniform(0, 360), 1)])

    #    Third pass: curated lush pine frame tightly behind & beside the lodge (refs 05, 06, 07, 08)
    lodge_frame_angles = [
        -135, -118, -102, -88, -72, -55, -38, -22, -6, 10, 26, 42, 58, 76, 94, 112, 128,
    ]
    for idx, ang_deg in enumerate(lodge_frame_angles):
        ang = math.radians(ang_deg)
        rad = rng.uniform(1180.0, 1520.0)
        tx = 80.0 + math.cos(ang) * rad
        ty = math.sin(ang) * (rad * 1.15)
        tz = island_height(tx, ty)
        if tz > WATER_Z + 70.0 and not is_lodge_clear(tx, ty, 120.0):
            sc = round(rng.uniform(1.12, 1.58), 2)
            yaw = round(rng.uniform(0, 360), 1)
            trees.append([round(tx, 1), round(ty, 1), round(tz, 1), sc, yaw])
            if idx % 3 == 0 and len(hero_pines) < 38:
                hero_pines.append([round(tx, 1), round(ty, 1), round(tz, 1), sc, yaw])

    # 2. Dense Understory: Grass tufts, Ferns & Shrubs hugging trail, clearing rim & forest floor
    for _ in range(3600):
        if len(grass) >= 1500 and len(ferns) >= 850 and len(shrubs) >= 460:
            break
        # Bias 60% close to the hiking trail & lodge/coast for maximum visual richness
        if rng.random() < 0.62:
            seg_i = rng.randrange(len(TRAIL_POINTS) - 1)
            ax, ay, _ = TRAIL_POINTS[seg_i]
            bx, by, _ = TRAIL_POINTS[seg_i + 1]
            t = rng.random()
            off = rng.choice((-1.0, 1.0)) * rng.uniform(220.0, 1550.0)
            seg_len = max(1.0, math.hypot(bx - ax, by - ay))
            nx, ny = -(by - ay) / seg_len, (bx - ax) / seg_len
            x = _lerp(ax, bx, t) + nx * off + rng.uniform(-140.0, 140.0)
            y = _lerp(ay, by, t) + ny * off + rng.uniform(-140.0, 140.0)
        else:
            x = rng.uniform(-19600.0, 6500.0)
            y = rng.uniform(-10800.0, 10500.0)
        z = island_height(x, y)
        if z < WATER_Z + 55.0 or z > 1250.0:
            continue
        dt, _, _, _ = _dist_to_polyline(x, y, TRAIL_POINTS)
        if dt < 195.0:
            continue
        if is_lodge_clear(x, y, -40.0):
            continue
        if math.sqrt((x - SHED_POS[0]) ** 2 + (y - SHED_POS[1]) ** 2) < 680.0:
            continue
        if math.sqrt((x - PLANE_POS[0]) ** 2 + (y - PLANE_POS[1]) ** 2) < 760.0:
            continue
        if is_ocean_view_clear(x, y) and x < -19400.0:
            continue
        r = rng.random()
        if r < 0.52 and len(grass) < 1500:
            grass.append([round(x, 1), round(y, 1), round(z, 1), round(rng.uniform(0.85, 1.7), 2), round(rng.uniform(0, 360), 1)])
        elif r < 0.82 and len(ferns) < 850:
            ferns.append([round(x, 1), round(y, 1), round(z, 1), round(rng.uniform(0.75, 1.5), 2), round(rng.uniform(0, 360), 1)])
        elif len(shrubs) < 460:
            shrubs.append([round(x, 1), round(y, 1), round(z, 1), round(rng.uniform(0.85, 1.75), 2), round(rng.uniform(0, 360), 1)])

    # 3. Coastal & lakeshore boulders / mossy rocks + forest fallen logs/stumps
    for _ in range(950):
        x = rng.uniform(-22400.0, 6500.0)
        y = rng.uniform(-12500.0, 13000.0)
        z = island_height(x, y)
        lsdf = _lake_sdf(x, y)
        on_coast = -22400.0 < x < -17600.0 and WATER_Z - 90.0 < z < WATER_Z + 290.0
        on_lake = -0.18 < lsdf < 0.28
        if not (on_coast or on_lake) and rng.random() > 0.16:
            continue
        dt, _, _, _ = _dist_to_polyline(x, y, TRAIL_POINTS)
        if dt < 420.0:
            continue
        if math.sqrt((x - PLANE_POS[0]) ** 2 + (y - PLANE_POS[1]) ** 2) < 1150.0:
            continue
        if is_lodge_clear(x, y, 220.0):
            continue
        if math.sqrt((x - SHED_POS[0]) ** 2 + (y - SHED_POS[1]) ** 2) < 1050.0:
            continue
        if is_ocean_view_clear(x, y) and abs(y + 4240.0) < 950.0:
            continue
        if len(rocks) < 220 and (on_coast or on_lake or rng.random() < 0.65):
            rocks.append([round(x, 1), round(y, 1), round(z, 1), round(rng.uniform(0.65, 1.85), 2), round(rng.uniform(0, 360), 1)])
        elif len(logs) < 130 and z > WATER_Z + 70.0:
            logs.append([round(x, 1), round(y, 1), round(z, 1), round(rng.uniform(0.85, 1.45), 2), round(rng.uniform(0, 360), 1)])

    # 4. Lakeshore reeds / bulrush
    for _ in range(520):
        ang = rng.uniform(0, math.tau)
        rad = rng.uniform(0.88, 1.07)
        x = LAKE_CENTER[0] + math.cos(ang) * LAKE_RX * rad
        y = LAKE_CENTER[1] + math.sin(ang) * LAKE_RY * rad
        z = island_height(x, y)
        if WATER_Z - 65.0 < z < WATER_Z + 55.0:
            if is_lodge_clear(x, y, 100.0):
                continue
            if len(reeds) < 180:
                reeds.append([round(x, 1), round(y, 1), round(z, 1), round(rng.uniform(0.9, 1.55), 2), round(rng.uniform(0, 360), 1)])

    # 5. Subtle warm trail marker lamps (knee-height wood posts)
    lamps = []
    for i in range(len(TRAIL_POINTS) - 1):
        ax, ay, _ = TRAIL_POINTS[i]
        bx, by, _ = TRAIL_POINTS[i + 1]
        seg_len = math.hypot(bx - ax, by - ay)
        steps = max(1, int(seg_len // 1550))
        dxn = -(by - ay) / max(seg_len, 1.0)
        dyn = (bx - ax) / max(seg_len, 1.0)
        for s in range(steps):
            t = (s + 0.5) / steps
            side = 1.0 if (i + s) % 2 == 0 else -1.0
            lx = _lerp(ax, bx, t) + dxn * side * 215.0
            ly = _lerp(ay, by, t) + dyn * side * 215.0
            lz = island_height(lx, ly) if i != 3 else _lerp(TRAIL_POINTS[i][2], TRAIL_POINTS[i + 1][2], t)
            lamps.append([round(lx, 1), round(ly, 1), round(lz, 1), i])

    # 6. Gravel trail stepping ribbons (slightly narrower & organic, hugged by ferns!)
    trail_samples = []
    for i in range(len(TRAIL_POINTS) - 1):
        if i == 3:
            continue
        ax, ay, _ = TRAIL_POINTS[i]
        bx, by, _ = TRAIL_POINTS[i + 1]
        seg_len = math.hypot(bx - ax, by - ay)
        yaw = math.degrees(math.atan2(by - ay, bx - ax))
        n = max(2, int(seg_len // 380))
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
        "hero_pines": hero_pines,
        "ferns": ferns,
        "shrubs": shrubs,
        "grass": grass,
        "rocks": rocks,
        "logs": logs,
        "reeds": reeds,
        "lamps": lamps,
        "trail_samples": trail_samples,
    }
    meta_path.write_text(json.dumps(meta, indent=2), encoding="utf-8")
    print(f"Wrote {obj_path} ({NX}x{NY} verts) and {meta_path}: "
          f"trees={len(trees)} hero_pines={len(hero_pines)} grass={len(grass)} "
          f"ferns={len(ferns)} shrubs={len(shrubs)} rocks={len(rocks)} "
          f"logs={len(logs)} reeds={len(reeds)} lamps={len(lamps)}")


if __name__ == "__main__":
    out = Path(__file__).resolve().parent.parent / "Saved" / "M1Island"
    build_obj_and_meta(out)
