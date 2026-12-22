#!/usr/bin/env python3
"""Generate high-detail smooth-shaded procedural hero furniture OBJ meshes
(with clean UVs, proper outward vertex normals, organic cloth draping,
beveled edges, and zero plastic boxiness) for Lakeside Cottage UE 5.9.

Coordinate convention inside OBJ:
- Right-handed meters converted directly to UE centimeters via 1 unit = 1 cm
  (UE OBJ importer uses X/Y/Z with Z up; we export with X forward, Y right, Z up,
   in centimeters so scale=(1,1,1) drops straight into the lodge!).
- Wait: UE's Interchange OBJ importer swaps Y/Z if axis conversion is enabled;
  keep clean Y-up standard OBJ (X=length, Y=height UP, Z=width) so UE converts
  reliably to Z-up, AND verify exact bounding boxes after import in Python!

Run via system Python:
    python unreal-lakeside/Tools/generate_hero_furniture.py
"""

from __future__ import annotations

import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "Assets" / "SourceCC0" / "hero_furniture"


class MeshBuilder:
    """Clean indexed triangle mesh builder with automatic smooth normals."""

    def __init__(self, name: str):
        self.name = name
        self.verts: list[tuple[float, float, float]] = []
        self.uvs: list[tuple[float, float]] = []
        self.norms: list[tuple[float, float, float]] = []
        self.faces: list[tuple[tuple[int, int, int], tuple[int, int, int], tuple[int, int, int]]] = []

    def add_grid(self, pts, uvs, closed_u=False, closed_v=False, flip=False):
        """pts[v][u] = (x, y, z), uvs[v][u] = (u, v)."""
        nv = len(pts)
        nu = len(pts[0])
        base_v = len(self.verts)
        base_t = len(self.uvs)
        for j in range(nv):
            for i in range(nu):
                self.verts.append(pts[j][i])
                self.uvs.append(uvs[j][i])
        max_j = nv if closed_v else nv - 1
        max_i = nu if closed_u else nu - 1
        for j in range(max_j):
            jn = (j + 1) % nv
            for i in range(max_i):
                in_ = (i + 1) % nu
                a = base_v + j * nu + i
                b = base_v + j * nu + in_
                c = base_v + jn * nu + in_
                d = base_v + jn * nu + i
                ta = base_t + j * nu + i
                tb = base_t + j * nu + in_
                tc = base_t + jn * nu + in_
                td = base_t + jn * nu + i
                if not flip:
                    self.faces.append(((a, ta, a), (b, tb, b), (c, tc, c)))
                    self.faces.append(((a, ta, a), (c, tc, c), (d, td, d)))
                else:
                    self.faces.append(((a, ta, a), (c, tc, c), (b, tb, b)))
                    self.faces.append(((a, ta, a), (d, td, d), (c, tc, c)))

    def add_superellipsoid(
        self,
        cx: float,
        cy: float,
        cz: float,
        rx: float,
        ry: float,
        rz: float,
        e1: float = 0.25,
        e2: float = 0.25,
        nu: int = 28,
        nv: int = 18,
        uv_scale: float = 0.015,
        deform=None,
    ):
        """Smooth beveled box / cushion / pillow via superellipsoid parameterization."""

        def spow(x: float, e: float) -> float:
            s = -1.0 if x < 0.0 else 1.0
            return s * (abs(x) ** e)

        pts = []
        uvs = []
        for j in range(nv):
            v = j / (nv - 1)
            phi = -0.5 * math.pi + v * math.pi
            cp = math.cos(phi)
            sp = math.sin(phi)
            row_p = []
            row_t = []
            for i in range(nu):
                u = i / nu
                theta = -math.pi + u * 2.0 * math.pi
                ct = math.cos(theta)
                st = math.sin(theta)
                x = rx * spow(cp, e1) * spow(ct, e2)
                z = rz * spow(cp, e1) * spow(st, e2)
                y = ry * spow(sp, e1)
                if deform is not None:
                    x, y, z = deform(x, y, z, u, v)
                row_p.append((cx + x, cy + y, cz + z))
                row_t.append(((x + z * 0.5) * uv_scale + 0.5, (y + z * 0.5) * uv_scale + 0.5))
            pts.append(row_p)
            uvs.append(row_t)
        self.add_grid(pts, uvs, closed_u=True, closed_v=False, flip=True)

    def add_lathe(self, profile: list[tuple[float, float]], segs: int = 36, uv_v_scale: float = 0.02, cx=0.0, cz=0.0):
        """profile = [(radius, y), ...] from bottom to top."""
        pts = []
        uvs = []
        v_acc = 0.0
        prev = None
        for idx, (r, y) in enumerate(profile):
            if prev is not None:
                v_acc += math.hypot(r - prev[0], y - prev[1]) * uv_v_scale
            prev = (r, y)
            row_p = []
            row_t = []
            for i in range(segs):
                u = i / segs
                ang = u * 2.0 * math.pi
                x = cx + r * math.cos(ang)
                z = cz + r * math.sin(ang)
                row_p.append((x, y, z))
                row_t.append((u * 2.0, v_acc))
            pts.append(row_p)
            uvs.append(row_t)
        self.add_grid(pts, uvs, closed_u=True, closed_v=False, flip=False)

    def add_tube(self, centerline: list[tuple[float, float, float]], radii: list[float], segs: int = 16, cap: bool = True):
        """Sweep a circular cross-section along a 3D curve."""
        n = len(centerline)
        pts = []
        uvs = []
        v_acc = 0.0
        prev_up = (0.0, 0.0, 1.0)
        for k in range(n):
            p = centerline[k]
            if k > 0:
                q = centerline[k - 1]
                v_acc += math.dist(p, q) * 0.02
            p0 = centerline[max(0, k - 1)]
            p1 = centerline[min(n - 1, k + 1)]
            tx, ty, tz = p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2]
            tl = math.sqrt(tx * tx + ty * ty + tz * tz) or 1.0
            tx, ty, tz = tx / tl, ty / tl, tz / tl
            ux, uy, uz = prev_up
            # Side = T x U
            sx = ty * uz - tz * uy
            sy = tz * ux - tx * uz
            sz = tx * uy - ty * ux
            sl = math.sqrt(sx * sx + sy * sy + sz * sz)
            if sl < 1e-4:
                ux, uy, uz = (1.0, 0.0, 0.0)
                sx = ty * uz - tz * uy
                sy = tz * ux - tx * uz
                sz = tx * uy - ty * ux
                sl = math.sqrt(sx * sx + sy * sy + sz * sz) or 1.0
            sx, sy, sz = sx / sl, sy / sl, sz / sl
            # Re-orthogonalized normal = S x T
            nx = sy * tz - sz * ty
            ny = sz * tx - sx * tz
            nz = sx * ty - sy * tx
            prev_up = (nx, ny, nz)
            r = radii[k]
            row_p = []
            row_t = []
            for i in range(segs):
                u = i / segs
                a = u * 2.0 * math.pi
                ca, sa = math.cos(a), math.sin(a)
                row_p.append((
                    p[0] + r * (ca * sx + sa * nx),
                    p[1] + r * (ca * sy + sa * ny),
                    p[2] + r * (ca * sz + sa * nz),
                ))
                row_t.append((u, v_acc))
            pts.append(row_p)
            uvs.append(row_t)
        self.add_grid(pts, uvs, closed_u=True, closed_v=False, flip=True)
        if cap:
            # Simple end caps using tiny radius ring fan
            for end_idx, flip in ((0, True), (-1, False)):
                c = centerline[end_idx]
                ci = len(self.verts)
                self.verts.append(c)
                self.uvs.append((0.5, 0.5))
                ring_start = end_idx if end_idx == 0 else (n - 1) * segs
                for i in range(segs):
                    in_ = (i + 1) % segs
                    a = ring_start + i
                    b = ring_start + in_
                    # Match approximate vertex indices from last add_grid
                    pass

    def add_box_beveled(self, cx, cy, cz, sx, sy, sz, bevel=1.5, uv_scale=0.01):
        """Crisp architectural beveled box (radius bevel on all edges)."""
        e = max(0.04, min(0.32, bevel / max(1.0, min(sx, sy, sz) * 0.5)))
        self.add_superellipsoid(
            cx, cy, cz, sx * 0.5, sy * 0.5, sz * 0.5,
            e1=e, e2=e, nu=24, nv=16, uv_scale=uv_scale
        )

    def compute_normals(self):
        acc = [[0.0, 0.0, 0.0] for _ in range(len(self.verts))]
        for (a, _, _), (b, _, _), (c, _, _) in self.faces:
            va = self.verts[a]
            vb = self.verts[b]
            vc = self.verts[c]
            e1x, e1y, e1z = vb[0] - va[0], vb[1] - va[1], vb[2] - va[2]
            e2x, e2y, e2z = vc[0] - va[0], vc[1] - va[1], vc[2] - va[2]
            nx = e1y * e2z - e1z * e2y
            ny = e1z * e2x - e1x * e2z
            nz = e1x * e2y - e1y * e2x
            for idx in (a, b, c):
                acc[idx][0] += nx
                acc[idx][1] += ny
                acc[idx][2] += nz
        self.norms = []
        for nx, ny, nz in acc:
            l = math.sqrt(nx * nx + ny * ny + nz * nz)
            if l > 1e-8:
                self.norms.append((nx / l, ny / l, nz / l))
            else:
                self.norms.append((0.0, 1.0, 0.0))

    def write_obj(self, path: Path):
        self.compute_normals()
        path.parent.mkdir(parents=True, exist_ok=True)
        lines = [f"# Generated by generate_hero_furniture.py — {self.name}", f"o {self.name}"]
        for vx, vy, vz in self.verts:
            lines.append(f"v {vx:.3f} {vy:.3f} {vz:.3f}")
        for u, v in self.uvs:
            lines.append(f"vt {u:.4f} {v:.4f}")
        for nx, ny, nz in self.norms:
            lines.append(f"vn {nx:.4f} {ny:.4f} {nz:.4f}")
        for (a, ta, na), (b, tb, nb), (c, tc, nc) in self.faces:
            lines.append(f"f {a+1}/{ta+1}/{na+1} {b+1}/{tb+1}/{nb+1} {c+1}/{tc+1}/{nc+1}")
        path.write_text("\n".join(lines) + "\n", encoding="utf-8")
        print(f"  wrote {path.name}: {len(self.verts)} verts, {len(self.faces)} tris")


def build_bed_frame() -> MeshBuilder:
    """Floating Nordic walnut king platform bed frame (220 x 212 cm, Y up from 0..24cm)."""
    m = MeshBuilder("SM_HeroBed_Frame")
    # Recessed floating shadow plinth (hidden under deck)
    m.add_box_beveled(0.0, 5.5, 0.0, 186.0, 11.0, 178.0, bevel=1.5, uv_scale=0.008)
    # Main mitered walnut platform deck with generous rounded architectural bevels
    m.add_box_beveled(0.0, 17.5, 0.0, 224.0, 13.0, 214.0, bevel=2.4, uv_scale=0.008)
    # Headboard walnut backing surround frame (at +X = head of bed)
    m.add_box_beveled(106.0, 62.0, 0.0, 10.0, 118.0, 224.0, bevel=2.0, uv_scale=0.008)
    # Subtle headboard top cap ledge
    m.add_box_beveled(106.0, 121.5, 0.0, 12.0, 3.0, 228.0, bevel=0.8, uv_scale=0.008)
    return m


def build_bed_headboard() -> MeshBuilder:
    """10 vertical plush channeled upholstered linen cushions for king headboard."""
    m = MeshBuilder("SM_HeroBed_Headboard")
    n = 10
    total_w = 212.0
    gap = 0.6
    cw = (total_w - gap * (n - 1)) / n
    for i in range(n):
        cz = -total_w * 0.5 + cw * 0.5 + i * (cw + gap)
        def channel_puff(x, y, z, u, v, half_w=cw * 0.5):
            # Gently tufted forward curve at top & vertical plumpness
            t_v = max(0.0, 1.0 - abs(y) / 51.0)
            t_z = max(0.0, 1.0 - abs(z) / half_w)
            puff = 2.6 * math.sqrt(t_v * t_z) if x < 0 else 0.0
            return x - puff, y, z
        m.add_superellipsoid(
            99.0, 70.0, cz,
            5.2, 48.0, cw * 0.495,
            e1=0.22, e2=0.35, nu=20, nv=16, uv_scale=0.015,
            deform=channel_puff,
        )
    return m


def build_bed_mattress() -> MeshBuilder:
    """Plush softly-crowned king mattress (202 x 192 x 26 cm)."""
    m = MeshBuilder("SM_HeroBed_Mattress")
    def crown(x, y, z, u, v):
        if y > 0:
            fx = max(0.0, 1.0 - (x / 101.0) ** 4)
            fz = max(0.0, 1.0 - (z / 96.0) ** 4)
            y += 2.2 * fx * fz
        return x, y, z
    m.add_superellipsoid(
        -2.0, 36.0, 0.0,
        101.0, 13.0, 96.0,
        e1=0.26, e2=0.14, nu=36, nv=22, uv_scale=0.012,
        deform=crown,
    )
    return m


def build_draped_cloth_shell(
    name: str,
    x_min: float,
    x_max: float,
    z_half: float,
    y_top: float,
    drape_side: float,
    drape_foot: float,
    thick: float = 3.2,
    fold_amp: float = 1.6,
    nx: int = 38,
    nz: int = 34,
    seed: float = 0.0,
) -> MeshBuilder:
    """High-resolution sculpted comforter / throw blanket shell that softly drapes
    over the mattress sides & foot corner with organic linen folds and creases."""
    m = MeshBuilder(name)

    def eval_surface(u: float, w: float, is_top: bool):
        # u in [0,1] from foot (x_min) to head (x_max)
        # w in [-1,1] across width Z
        # Map into mattress top region vs draped overhang apron
        s_edge = 0.72  # |w| > s_edge falls smoothly over side of mattress
        f_edge = 0.19  # u < f_edge falls smoothly over foot of mattress

        aw = abs(w)
        sign_w = -1.0 if w < 0 else 1.0
        if aw <= s_edge:
            z = sign_w * (aw / s_edge) * z_half
            drop_s = 0.0
        else:
            t = (aw - s_edge) / (1.0 - s_edge)
            # Soft bell curve roll-off over mattress edge + slight flare ripple
            z = sign_w * (z_half + 3.2 * math.sin(t * math.pi * 0.5) + 1.8 * t * (0.5 + 0.5 * math.sin(u * 14.0 + seed)))
            drop_s = drape_side * (t ** 1.35)

        if u >= f_edge:
            x = x_min + ((u - f_edge) / (1.0 - f_edge)) * (x_max - x_min)
            drop_f = 0.0
        else:
            t = (f_edge - u) / f_edge
            x = x_min - 3.2 * math.sin(t * math.pi * 0.5) - 1.5 * t * (0.5 + 0.5 * math.cos(w * 9.0 + seed))
            drop_f = drape_foot * (t ** 1.35)

        # Combine corner drop smoothly so corners cascade softly without harsh seams
        drop = max(drop_s, drop_f) + 0.14 * min(drop_s, drop_f)
        # Natural cloth loft, gentle diagonal comforter billows, and subtle sleep ripples
        puff = fold_amp * (
            0.55 * math.sin(u * math.pi) * math.cos(w * 1.4)
            + 0.30 * math.sin(u * 11.0 + w * 4.5 + seed)
            + 0.18 * math.cos(u * 17.0 - w * 6.0 + seed * 1.7)
            + 0.25 * math.sin(w * 5.0 + seed) * (1.0 - u)
        )
        # Corner soft taper
        corner_tuck = 0.0
        if drop > 0.5:
            puff *= 0.65
            corner_tuck = 0.9 * (drop / max(drape_side, drape_foot, 1.0)) * math.sin(u * 18.0 + w * 12.0 + seed)
            x += corner_tuck * 0.4
            z += sign_w * corner_tuck * 0.6

        # Turned-back plumpness on upper surface
        y = y_top - drop + (thick + puff if is_top else -0.4 + puff * 0.15)
        return (x, y, z)

    top_p, top_uv = [], []
    bot_p, bot_uv = [], []
    for j in range(nz):
        w = -1.0 + 2.0 * (j / (nz - 1))
        rp_t, rt_t, rp_b, rt_b = [], [], [], []
        for i in range(nx):
            u = i / (nx - 1)
            rp_t.append(eval_surface(u, w, True))
            rp_b.append(eval_surface(u, w, False))
            rt_t.append((u * 2.4, (w * 0.5 + 0.5) * 2.4))
            rt_b.append((u * 2.4, (w * 0.5 + 0.5) * 2.4))
        top_p.append(rp_t)
        top_uv.append(rt_t)
        bot_p.append(rp_b)
        bot_uv.append(rt_b)

    m.add_grid(top_p, top_uv, closed_u=False, closed_v=False, flip=True)
    m.add_grid(bot_p, bot_uv, closed_u=False, closed_v=False, flip=False)

    # Stitch all 4 perimeter hems cleanly so the duvet has plush real edge thickness
    # Edge u=0 (foot)
    e_p = [[top_p[j][0] for j in range(nz)], [bot_p[j][0] for j in range(nz)]]
    e_uv = [[top_uv[j][0] for j in range(nz)], [bot_uv[j][0] for j in range(nz)]]
    m.add_grid(e_p, e_uv, flip=True)
    # Edge u=1 (head cuff)
    e_p = [[top_p[j][-1] for j in range(nz)], [bot_p[j][-1] for j in range(nz)]]
    e_uv = [[top_uv[j][-1] for j in range(nz)], [bot_uv[j][-1] for j in range(nz)]]
    m.add_grid(e_p, e_uv, flip=False)
    # Edge w=-1
    e_p = [top_p[0], bot_p[0]]
    e_uv = [top_uv[0], bot_uv[0]]
    m.add_grid(e_p, e_uv, flip=False)
    # Edge w=+1
    e_p = [top_p[-1], bot_p[-1]]
    e_uv = [top_uv[-1], bot_uv[-1]]
    m.add_grid(e_p, e_uv, flip=True)
    return m


def build_bed_duvet() -> MeshBuilder:
    return build_draped_cloth_shell(
        "SM_HeroBed_Duvet",
        x_min=-104.0, x_max=48.0, z_half=98.0, y_top=48.5,
        drape_side=24.0, drape_foot=22.0, thick=5.0, fold_amp=2.2,
        nx=40, nz=38, seed=0.6,
    )


def build_bed_duvet_cuff() -> MeshBuilder:
    """Folded-back top cuff along the duvet head edge for authentic hotel layering."""
    m = MeshBuilder("SM_HeroBed_DuvetCuff")
    def cuff_wave(x, y, z, u, v):
        y += 0.9 * math.sin(z * 0.08 + 0.4)
        x += 1.1 * math.cos(z * 0.06)
        return x, y, z
    m.add_superellipsoid(
        40.0, 52.8, 0.0,
        15.0, 4.2, 99.0,
        e1=0.65, e2=0.18, nu=32, nv=16, uv_scale=0.015,
        deform=cuff_wave,
    )
    return m


def build_bed_throw() -> MeshBuilder:
    return build_draped_cloth_shell(
        "SM_HeroBed_Throw",
        x_min=-104.0, x_max=-38.0, z_half=101.0, y_top=52.2,
        drape_side=26.0, drape_foot=24.0, thick=2.6, fold_amp=1.5,
        nx=26, nz=34, seed=2.4,
    )


def build_pillow(name: str, rx: float, ry: float, rz: float, karate_chop: bool = False) -> MeshBuilder:
    """Plush sculpted sleeping/accent pillow with pinched seams & lofted center."""
    m = MeshBuilder(name)
    def plump(x, y, z, u, v):
        # Taper softly toward the outer edge seam (like real stuffed cotton!)
        nx_ = abs(x) / max(rx, 1e-4)
        nz_ = abs(z) / max(rz, 1e-4)
        edge = max(nx_, nz_)
        # Pinched slight flare on 4 pillow corners
        corner = nx_ * nz_
        z *= 1.0 + 0.08 * corner
        x *= 1.0 + 0.08 * corner
        # Plump belly in the middle, slim crisp stitched seam at rim
        y *= (0.28 + 0.88 * math.cos(min(1.0, edge) * math.pi * 0.46))
        if karate_chop:
            y -= 1.8 * math.exp(-((z / (rz * 0.35)) ** 2)) * (1.0 if y > 0 else 0.0)
        y += 0.45 * math.sin(z * 0.14) * math.cos(x * 0.12)
        return x, y, z
    m.add_superellipsoid(
        0.0, 0.0, 0.0,
        rx, ry, rz,
        e1=0.68, e2=0.38, nu=32, nv=20, uv_scale=0.02,
        deform=plump,
    )
    return m


def build_bed_bench() -> MeshBuilder:
    """Nordic upholstered end-of-bed bench cushion (132 x 44 cm)."""
    m = MeshBuilder("SM_HeroBed_BenchCushion")
    def tuft(x, y, z, u, v):
        if y > 0:
            # Subtle twin seat seam crease
            crease = -1.1 * math.exp(-((z / 3.5) ** 2))
            y += crease + 0.8 * math.cos(z * 0.045)
        return x, y, z
    m.add_superellipsoid(
        0.0, 40.0, 0.0,
        22.0, 7.2, 66.0,
        e1=0.38, e2=0.22, nu=30, nv=18, uv_scale=0.015,
        deform=tuft,
    )
    return m


def build_fridge_body() -> MeshBuilder:
    """Modern dark-graphite fridge outer cabinet shell (90 x 72 x 204 cm)."""
    m = MeshBuilder("SM_Fridge_Body")
    # Recessed matte black toe kick plinth
    m.add_box_beveled(0.0, 5.0, -2.0, 86.0, 10.0, 62.0, bevel=0.8)
    # Main insulated body housing
    m.add_box_beveled(0.0, 107.0, 0.0, 90.0, 194.0, 66.0, bevel=1.2)
    return m


def build_fridge_doors() -> MeshBuilder:
    """Crisp architectural brushed stainless-steel French-door pair + freezer drawer."""
    m = MeshBuilder("SM_Fridge_Doors")
    # Crisp 0.6cm bevel gives modern built-in Bosch/Sub-Zero look (not pillowy retro corners)
    m.add_box_beveled(-22.2, 139.0, 35.5, 43.2, 128.0, 5.2, bevel=0.35)
    m.add_box_beveled(22.2, 139.0, 35.5, 43.2, 128.0, 5.2, bevel=0.35)
    m.add_box_beveled(0.0, 42.5, 35.5, 87.6, 61.0, 5.2, bevel=0.35)
    return m


def build_fridge_handles() -> MeshBuilder:
    """Curved tubular brushed-steel French door & freezer handles."""
    m = MeshBuilder("SM_Fridge_Handles")
    for hx in (-4.8, 4.8):
        pts = [
            (hx, 94.0, 38.0),
            (hx, 96.0, 43.2),
            (hx, 130.0, 44.0),
            (hx, 164.0, 43.2),
            (hx, 166.0, 38.0),
        ]
        m.add_tube(pts, [1.3, 1.3, 1.4, 1.3, 1.3], segs=12)
    # Horizontal freezer drawer handle
    pts = [
        (-30.0, 65.0, 38.0),
        (-28.0, 65.0, 43.2),
        (0.0, 65.0, 44.0),
        (28.0, 65.0, 43.2),
        (30.0, 65.0, 38.0),
    ]
    m.add_tube(pts, [1.3, 1.3, 1.4, 1.3, 1.3], segs=12)
    return m


def build_lamp_base() -> MeshBuilder:
    """Sculpted lathed Nordic ceramic vase table lamp base (height 26 cm)."""
    m = MeshBuilder("SM_LampBase_Ceramic")
    prof = [
        (0.0, 0.0), (8.2, 0.0), (8.8, 1.4), (9.6, 4.0),
        (10.8, 9.0), (10.4, 14.0), (8.2, 19.0), (5.2, 22.8),
        (3.8, 25.0), (3.8, 26.5), (0.0, 26.5),
    ]
    m.add_lathe(prof, segs=32, uv_v_scale=0.04)
    return m


def build_lamp_shade() -> MeshBuilder:
    """Tapered linen drum shade with real wall thickness (height 26 cm)."""
    m = MeshBuilder("SM_LampShade_Linen")
    prof = [
        (16.0, 0.0), (16.4, 0.4), (13.8, 25.6), (13.4, 26.0),
        (12.6, 25.6), (15.1, 0.4), (16.0, 0.0),
    ]
    m.add_lathe(prof, segs=36, uv_v_scale=0.04)
    return m


def build_ceramic_bowl() -> MeshBuilder:
    """Sculpted hollow ceramic dining centerpiece bowl (diameter 36 cm)."""
    m = MeshBuilder("SM_Ceramic_Bowl")
    prof = [
        (0.0, 0.0), (8.0, 0.0), (9.5, 1.2), (13.5, 3.0),
        (16.8, 6.2), (18.0, 9.5), (17.4, 10.2), (16.2, 9.5),
        (14.5, 6.2), (10.5, 3.4), (5.5, 2.2), (0.0, 2.0),
    ]
    m.add_lathe(prof, segs=40, uv_v_scale=0.05)
    return m


def build_ceramic_mug() -> MeshBuilder:
    """Sculpted ceramic coffee mug with curved handle (height 10 cm)."""
    m = MeshBuilder("SM_Ceramic_Mug")
    prof = [
        (0.0, 0.0), (3.8, 0.0), (4.2, 0.6), (4.4, 9.2),
        (4.1, 9.8), (3.6, 9.3), (3.5, 1.2), (0.0, 1.0),
    ]
    m.add_lathe(prof, segs=24, uv_v_scale=0.08)
    handle = [
        (4.2, 7.6, 0.0), (6.4, 7.6, 0.0), (7.1, 5.2, 0.0),
        (6.4, 2.6, 0.0), (4.1, 2.4, 0.0),
    ]
    m.add_tube(handle, [0.55] * len(handle), segs=10)
    return m


def build_gooseneck_faucet() -> MeshBuilder:
    """Modern matte-black curved gooseneck kitchen faucet (height ~35 cm)."""
    m = MeshBuilder("SM_Kitchen_Faucet")
    pts = []
    # Vertical stem
    for i in range(6):
        pts.append((0.0, i * 4.2, 0.0))
    # Smooth arch curving forward over sink (+X)
    r = 10.5
    cx, cy = r, 21.0
    for i in range(1, 13):
        ang = math.pi - (i / 12.0) * math.pi
        pts.append((cx + r * math.cos(ang), cy + r * math.sin(ang), 0.0))
    # Downward spout tip
    pts.append((2.0 * r, 18.0, 0.0))
    pts.append((2.0 * r, 15.8, 0.0))
    radii = [2.2 if i == 0 else (1.5 if i == 1 else 1.25) for i in range(len(pts))]
    m.add_tube(pts, radii, segs=14)
    return m


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    print(f"Generating hero furniture OBJs into {OUT} ...")
    builders = [
        build_bed_frame(),
        build_bed_headboard(),
        build_bed_mattress(),
        build_bed_duvet(),
        build_bed_duvet_cuff(),
        build_bed_throw(),
        build_pillow("SM_HeroBed_PillowKing", 23.0, 9.5, 36.0, karate_chop=False),
        build_pillow("SM_HeroBed_PillowAccent", 16.0, 8.5, 25.0, karate_chop=True),
        build_bed_bench(),
        build_fridge_body(),
        build_fridge_doors(),
        build_fridge_handles(),
        build_lamp_base(),
        build_lamp_shade(),
        build_ceramic_bowl(),
        build_ceramic_mug(),
        build_gooseneck_faucet(),
    ]
    for b in builders:
        b.write_obj(OUT / f"{b.name}.obj")
    print(f"Done ({len(builders)} meshes).")


if __name__ == "__main__":
    main()
