"""Offline triage, not a physics simulation or art approval. Units: UE cm."""
import argparse
import json
import math
from pathlib import Path
import re
import sys

PLAYER = Path(__file__).resolve().parents[1] / "Source/LakesideCottageUE"


def metrics():
    cpp = (PLAYER / "Private/Player/LakesideCharacter.cpp").read_text(encoding="utf8")
    header = (PLAYER / "Public/Player/LakesideCharacter.h").read_text(encoding="utf8")
    capsule = re.search(r"->InitCapsuleSize\(\s*([\d.]+)f?,\s*([\d.]+)f?\s*\)", cpp)
    speed = re.search(r"\bfloat\s+WalkSpeed\s*=\s*([\d.]+)f?\s*;", header)
    if not capsule or not speed:
        raise ValueError("Check player defaults manually: source layout changed")
    return tuple(map(float, (*capsule.groups(), speed[1])))


def box(actor):
    center, half = actor["center"], actor["half"]
    if (len(center) != 3 or len(half) != 3 or min(half) <= 0
            or not all(math.isfinite(n) for n in center + half)):
        raise ValueError(f"Invalid or flat bounds: {actor['label']}")
    return [(c - h, c + h) for c, h in zip(center, half)]


def overlap(a, b):
    return [min(x[1], y[1]) - max(x[0], y[0]) for x, y in zip(a, b)]


def choose(actors, name):
    found = [a for a in actors if name == a["label"] or name == a["id"]]
    if len(found) != 1:
        raise ValueError(f"{name}: {len(found)} matches. Use find and unique id")
    return found[0]


def placement(actors, item, support, obstacles, tol):
    target = choose(actors, item)
    base = choose(actors, support)
    if target is base:
        raise ValueError("Item cannot support itself")
    a, b = box(target), box(base)
    gap = a[2][0] - b[2][1]
    flags = []
    if min(overlap(a, b)[:2]) <= 0:
        flags.append("no XY support")
    if abs(gap) > tol:
        flags.append("floating" if gap > 0 else "below support top")
    for name in obstacles:
        obj = choose(actors, name)
        if obj is target or obj is base:
            raise ValueError("Select a distinct obstacle")
        depth = overlap(a, box(obj))
        if min(depth) > tol:
            flags.append(f"possible overlap {name}: {depth}")
    return dict(gap_cm=round(gap, 3), pivot=target["pivot"], bounds=a,
                obstacles_checked=len(obstacles), review=flags)


def route(points, width, height):
    radius, half, speed = metrics()
    if not all(math.isfinite(v) and v > 0 for v in [radius, half, speed, width, height]):
        raise ValueError("Need positive finite dimensions")
    if len(points) < 2 or any(len(p) != 3 or not all(map(math.isfinite, p)) for p in points):
        raise ValueError("Provide at least two measured XYZ waypoints")
    distance = sum(math.dist(a, b) for a, b in zip(points, points[1:]))
    if not distance:
        raise ValueError("Zero length route")
    return dict(length_m=round(distance / 100, 2), nominal_seconds=round(distance / speed, 2),
                spare_width_cm=width - 2 * radius, spare_height_cm=height - 2 * half,
                review=["check standing clearance"] if width <= 2*radius or height <= 2*half else [])


def frame(path):
    from PIL import Image
    with Image.open(path) as image:
        hist = image.convert("L").histogram()
        count = sum(hist)
        low, high = sum(hist[:6]) / count, sum(hist[250:]) / count
        return dict(size=image.size, dark_pct=round(low*100, 2), bright_pct=round(high*100, 2),
                    review=["check near-blank frame"] if max(low, high) > .95 else [])


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    sub = cli.add_subparsers(dest="mode", required=True)
    for mode in ("find", "place"):
        p = sub.add_parser(mode)
        p.add_argument("snapshot", type=Path)
        if mode == "find":
            p.add_argument("query")
        else:
            p.add_argument("item")
            p.add_argument("support")
            p.add_argument("obstacles", nargs="*")
            p.add_argument("--tol", type=float, default=1.0)
    p = sub.add_parser("route")
    p.add_argument("--point", nargs=3, action="append", type=float, required=True)
    p.add_argument("--width", type=float, required=True)
    p.add_argument("--height", type=float, required=True)
    sub.add_parser("frame").add_argument("image", type=Path)
    args = cli.parse_args()
    if args.mode == "route":
        result = route(args.point, args.width, args.height)
    elif args.mode == "frame":
        result = frame(args.image)
    else:
        actors = json.loads(args.snapshot.read_text(encoding="utf8"))["actors"]
        if args.mode == "find":
            result = dict(matches=[a for a in actors if any(args.query.casefold() in
                          a[k].casefold() for k in ("id", "label", "kind"))])
            if not result["matches"]:
                raise ValueError("No match in snapshot")
        else:
            if not math.isfinite(args.tol) or args.tol < 0:
                raise ValueError("Invalid tolerance")
            result = placement(actors, args.item, args.support, args.obstacles, args.tol)
    print(json.dumps(result, ensure_ascii=False, indent=2, allow_nan=False))
    return 1 if result.get("review") else 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (OSError, ImportError, KeyError, TypeError, ValueError) as error:
        print(f"Cannot evaluate: {error}", file=sys.stderr)
        raise SystemExit(2) from error
