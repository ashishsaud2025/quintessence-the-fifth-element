#!/usr/bin/env python3
"""Draws an emblem for each of the ten elements that two others make: steam, magma, mist...

They are thin lines like the four element icons, colored from the one parent to the other. Each
is drawn large for the middle of the ring and small for the ring itself.
Run from the project root: python3 tools/draw_compounds.py
"""
import math
import struct
import zlib
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "assets/ui/elements"
# name, side in pixels, width of a line as a share of the side
SIZES = (("large", 168, 0.052), ("small", 60, 0.078))
FIRE, WATER, WIND, EARTH = (255, 122, 77), (106, 171, 255), (214, 240, 230), (224, 168, 80)


def curve(*points, closed=False, steps=8):
    """A smooth line through the points (Catmull-Rom)."""
    n, out = len(points), []
    for i in range(n if closed else n - 1):
        at = lambda k: points[k % n] if closed else points[max(0, min(n - 1, k))]
        a, b, c, d = at(i - 1), at(i), at(i + 1), at(i + 2)
        for s in range(steps):
            t = s / steps
            out.append(tuple(0.5 * (2 * b[k] + (c[k] - a[k]) * t + (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k]) * t * t
                                    + (3 * b[k] - a[k] - 3 * c[k] + d[k]) * t ** 3) for k in (0, 1)))
    return out + [points[0] if closed else points[-1]]


def wave(x0, x1, y, high, bumps, upright=False):
    n = bumps * 8
    line = [(x0 + (x1 - x0) * i / n, y + high * math.sin(math.pi * bumps * i / n)) for i in range(n + 1)]
    return [(b, a) for a, b in line] if upright else line


def spiral(cx, cy, radius, start, turns, shrink):
    """Curls inward from an angle in degrees; positive turns go clockwise on the screen."""
    n = 72
    return [(cx + radius * (1 - shrink * i / n) * math.cos(math.radians(start + 360 * turns * i / n)),
             cy + radius * (1 - shrink * i / n) * math.sin(math.radians(start + 360 * turns * i / n))) for i in range(n + 1)]


def ring(cx, cy, r):
    return spiral(cx, cy, r, 0, 1, 0)


def dot(x, y):
    return [(x, y), (x + 0.001, y)]


FLAME = curve((0.50, 0.90), (0.28, 0.82), (0.20, 0.62), (0.30, 0.43), (0.36, 0.52), (0.44, 0.34), (0.45, 0.10),
              (0.62, 0.28), (0.67, 0.45), (0.73, 0.38), (0.80, 0.60), (0.72, 0.82), closed=True)
EMBLEMS = {
    # vapour rising off a surface
    "steam": (FIRE, WATER, [wave(0.12, 0.70, x, 0.055, 3, True) for x in (0.28, 0.50, 0.72)] + [[(0.18, 0.86), (0.82, 0.86)]]),
    # a spark thrown on the wind
    "ember": (FIRE, WIND, [[(0.50, 0.12), (0.58, 0.42), (0.88, 0.50), (0.58, 0.58), (0.50, 0.88), (0.42, 0.58), (0.12, 0.50),
                            (0.42, 0.42), (0.50, 0.12)], dot(0.78, 0.22), dot(0.22, 0.78), dot(0.80, 0.78), dot(0.20, 0.22)]),
    # a mountain with fire in it
    "magma": (EARTH, FIRE, [[(0.38, 0.36), (0.10, 0.86), (0.90, 0.86), (0.62, 0.36)],
                            curve((0.38, 0.36), (0.43, 0.56), (0.49, 0.45), (0.55, 0.66), (0.62, 0.36)),
                            [(0.50, 0.10), (0.50, 0.24)], [(0.32, 0.15), (0.37, 0.25)], [(0.68, 0.15), (0.63, 0.25)]]),
    # low banks of fog
    "mist": (WATER, WIND, [wave(0.24, 0.76, 0.22, 0.045, 2), wave(0.10, 0.66, 0.41, 0.045, 2),
                           wave(0.34, 0.90, 0.60, 0.045, 2), wave(0.20, 0.74, 0.79, 0.045, 2)]),
    # thick ground with bubbles in it
    "mud": (EARTH, WATER, [curve((0.08, 0.60), (0.22, 0.52), (0.36, 0.62), (0.50, 0.54), (0.64, 0.62), (0.78, 0.52), (0.92, 0.60)),
                           [(0.18, 0.76), (0.60, 0.76)], [(0.40, 0.90), (0.80, 0.90)], ring(0.36, 0.34, 0.095), ring(0.62, 0.23, 0.065)]),
    # grit in a whirl
    "dust": (EARTH, WIND, [spiral(0.50, 0.50, 0.34, 150, 1.55, 0.86), dot(0.14, 0.20), dot(0.84, 0.16), dot(0.88, 0.82),
                           dot(0.28, 0.90)]),
    # a flame within a flame
    "inferno": (FIRE, FIRE, [FLAME, curve((0.50, 0.78), (0.40, 0.72), (0.40, 0.62), (0.51, 0.48), (0.60, 0.63), (0.59, 0.73), closed=True)]),
    # a wave about to break
    "tide": (WATER, WATER, [curve((0.08, 0.72), (0.24, 0.62), (0.34, 0.36), (0.56, 0.20), (0.78, 0.30), (0.84, 0.48), (0.72, 0.56),
                                  (0.62, 0.47)), wave(0.40, 0.92, 0.70, 0.035, 2), wave(0.08, 0.92, 0.86, 0.035, 4)]),
    # two gusts
    "gale": (WIND, WIND, [curve((0.08, 0.42), (0.36, 0.42)) + spiral(0.62, 0.27, 0.15, 90, -0.75, 0.25),
                          curve((0.08, 0.58), (0.44, 0.58)) + spiral(0.70, 0.73, 0.15, -90, 0.75, 0.25), [(0.16, 0.74), (0.42, 0.74)]]),
    # ground split by a crack
    "quake": (EARTH, EARTH, [[(0.08, 0.40), (0.40, 0.40)], [(0.62, 0.40), (0.92, 0.40)], [(0.54, 0.10), (0.40, 0.40), (0.60, 0.55), (0.42, 0.90)],
                             [(0.14, 0.60), (0.36, 0.60)], [(0.70, 0.60), (0.86, 0.60)], [(0.24, 0.78), (0.32, 0.78)], [(0.62, 0.78), (0.76, 0.78)]]),
}


def distance(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    long = dx * dx + dy * dy
    t = max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / long)) if long else 0
    return math.hypot(px - ax - t * dx, py - ay - t * dy)


def draw(job):
    name, (label, size, thick) = job
    first, second, lines = EMBLEMS[name]
    segments = [(a, b) for line in lines for a, b in zip(line, line[1:])]
    near = [[9.0] * size for _ in range(size)]
    reach = thick / 2 + 1.5 / size
    for (ax, ay), (bx, by) in segments:
        for y in range(max(0, int((min(ay, by) - reach) * size)), min(size, int((max(ay, by) + reach) * size) + 1)):
            for x in range(max(0, int((min(ax, bx) - reach) * size)), min(size, int((max(ax, bx) + reach) * size) + 1)):
                near[y][x] = min(near[y][x], distance((x + 0.5) / size, (y + 0.5) / size, ax, ay, bx, by))
    rows = []
    for y in range(size):
        row = bytearray(b"\0")
        for x in range(size):
            t = max(0, min(1, ((x + y) / (2 * size) - 0.25) * 2))
            alpha = max(0, min(1, 0.5 + (thick / 2 - near[y][x]) * size))
            row += bytes(round(a + (b - a) * t) for a, b in zip(first, second)) + bytes([round(255 * alpha)])
        rows.append(bytes(row))
    chunk = lambda kind, data: struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    (OUT / ("%s_%s.png" % (name, label))).write_bytes(
        b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(b"".join(rows), 9)) + chunk(b"IEND", b""))


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor(4) as pool:
        list(pool.map(draw, [(name, size) for name in EMBLEMS for size in SIZES]))
    (OUT / "elements.atlas").write_text("".join(
        'images { image: "/assets/ui/elements/%s_%s.png" }\n' % (name, size[0]) for name in EMBLEMS for size in SIZES) + "extrude_borders: 2\n")
