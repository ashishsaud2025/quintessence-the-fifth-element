#!/usr/bin/env python3
"""Paints the four elements of the first page: a flame, a drop, a gust and a rock.

Unlike the pixel art of the HUD these are smooth and shaded. Each is painted at SCALE times its
size and averaged down. Run from the project root: python3 tools/draw_elements.py
"""
import math
import random
import struct
import zlib
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "assets/ui/elements"
SIZE, SCALE = 160, 2
N = SIZE * SCALE


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def ramp(stops, t):
    for (t0, a), (t1, b) in zip(stops, stops[1:]):
        if t <= t1:
            return mix(a, b, (t - t0) / (t1 - t0))
    return stops[-1][1]


def smooth(a, b, t):
    t = max(0.0, min(1.0, (t - a) / (b - a)))
    return t * t * (3 - 2 * t)


def curve(points, closed=True, steps=14):
    """A smooth line through the points (Catmull-Rom)."""
    n, out = len(points), []
    for i in range(n if closed else n - 1):
        at = lambda k: points[k % n] if closed else points[max(0, min(n - 1, k))]
        a, b, c, d = at(i - 1), at(i), at(i + 1), at(i + 2)
        for s in range(steps):
            t = s / steps
            out.append(tuple(0.5 * (2 * b[k] + (c[k] - a[k]) * t + (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k]) * t * t
                                    + (3 * b[k] - a[k] - 3 * c[k] + d[k]) * t ** 3) for k in range(len(b))))
    return out if closed else out + [points[-1]]


def depth(outline):
    """For every pixel, how far inside the outline it is (0 outside), in units of the picture."""
    rows = []
    for y in range(N):
        cy, cuts = (y + 0.5) / N, []
        for (x0, y0), (x1, y1) in zip(outline, outline[1:] + outline[:1]):
            if (y0 <= cy) != (y1 <= cy):
                cuts.append(x0 + (cy - y0) * (x1 - x0) / (y1 - y0))
        cuts.sort()
        row = [0.0] * N
        for a, b in zip(cuts[::2], cuts[1::2]):
            for x in range(max(0, math.ceil(a * N - 0.5)), min(N, math.ceil(b * N - 0.5))):
                row[x] = 1e9
        rows.append(row)
    d1, d2 = 1.0, math.sqrt(2)
    for ys, xs, s in ((range(1, N), range(1, N - 1), -1), (range(N - 2, -1, -1), range(N - 2, 0, -1), 1)):
        for y in ys:
            row, near = rows[y], rows[y + s]
            for x in xs:
                if row[x]:
                    row[x] = min(row[x], row[x + s] + d1, near[x] + d1, near[x - 1] + d2, near[x + 1] + d2)
    return [[v / N for v in row] for row in rows]


def noise(seed, cells):
    """Soft random bumps between 0 and 1."""
    rng = random.Random(seed)
    g = [[rng.random() for _ in range(cells + 2)] for _ in range(cells + 2)]

    def at(u, v):
        u, v = max(0, min(0.9999, u)) * cells, max(0, min(0.9999, v)) * cells
        i, j = int(u), int(v)
        s, t = smooth(0, 1, u - i), smooth(0, 1, v - j)
        return (g[j][i] * (1 - s) + g[j][i + 1] * s) * (1 - t) + (g[j + 1][i] * (1 - s) + g[j + 1][i + 1] * s) * t
    return at


def over(base, color, alpha):
    a = alpha + base[3] * (1 - alpha)
    if a <= 0:
        return (0, 0, 0, 0)
    return tuple((color[k] * alpha + base[k] * base[3] * (1 - alpha)) / a for k in range(3)) + (a,)


def canvas():
    return [[(0, 0, 0, 0)] * N for _ in range(N)]


def fire():
    outer = curve([(0.50, 0.97), (0.29, 0.92), (0.17, 0.76), (0.18, 0.58), (0.27, 0.43), (0.30, 0.29), (0.37, 0.41),
                   (0.45, 0.30), (0.47, 0.15), (0.43, 0.03), (0.58, 0.13), (0.67, 0.29), (0.68, 0.42), (0.75, 0.32),
                   (0.83, 0.52), (0.85, 0.71), (0.75, 0.90)])
    middle = curve([(0.50, 0.95), (0.33, 0.89), (0.26, 0.75), (0.31, 0.60), (0.38, 0.53), (0.47, 0.44), (0.51, 0.29),
                    (0.60, 0.42), (0.63, 0.55), (0.71, 0.55), (0.75, 0.70), (0.68, 0.88)])
    core = curve([(0.50, 0.93), (0.40, 0.88), (0.36, 0.77), (0.42, 0.67), (0.50, 0.55), (0.56, 0.66), (0.63, 0.76), (0.60, 0.88)])
    out, wave = canvas(), noise(3, 7)
    layers = ((depth(outer), 0.030, ((0, (205, 40, 22)), (0.45, (240, 84, 28)), (1, (255, 128, 40)))),
              (depth(middle), 0.050, ((0, (255, 122, 30)), (0.5, (255, 168, 48)), (1, (255, 196, 70)))),
              (depth(core), 0.060, ((0, (255, 204, 84)), (0.6, (255, 236, 150)), (1, (255, 250, 222)))))
    for y in range(N):
        for x in range(N):
            u, v = (x + 0.5) / N, (y + 0.5) / N
            for d, soft, stops in layers:
                if d[y][x] > 0:
                    color = ramp(stops, d[y][x] / 0.11 + 0.35 * (wave(u, v * 0.6) - 0.5) + 0.25 * (v - 0.5))
                    out[y][x] = over(out[y][x], color, smooth(0, soft if d is not layers[0][0] else 0.012, d[y][x]))
    for ex, ey, r in ((0.20, 0.27, 0.017), (0.74, 0.17, 0.021), (0.63, 0.05, 0.012)):
        dot(out, ex, ey, r, (255, 176, 72))
    return out


def dot(out, cx, cy, r, color, alpha=1.0, soft=0.4, ry=None):
    ry = ry or r
    for y in range(max(0, int((cy - ry) * N)), min(N, int((cy + ry) * N) + 2)):
        for x in range(max(0, int((cx - r) * N)), min(N, int((cx + r) * N) + 2)):
            q = math.hypot(((x + 0.5) / N - cx) / r, ((y + 0.5) / N - cy) / ry)
            if q < 1:
                out[y][x] = over(out[y][x], color, alpha * smooth(1, 1 - soft, q))


def water():
    d = depth(curve([(0.50, 0.03), (0.56, 0.17), (0.67, 0.33), (0.78, 0.50), (0.82, 0.66), (0.76, 0.82), (0.64, 0.93),
                     (0.50, 0.965), (0.36, 0.93), (0.24, 0.82), (0.18, 0.66), (0.22, 0.50), (0.33, 0.33), (0.44, 0.17)]))
    out = canvas()
    for y in range(N):
        for x in range(N):
            if d[y][x] <= 0:
                continue
            u, v = (x + 0.5) / N, (y + 0.5) / N
            # dark where the light enters at the upper left, bright where it gathers at the lower right
            light = 0.5 + 0.75 * ((u - 0.5) * 0.55 + (v - 0.62) * 0.85)
            color = ramp(((0, (24, 78, 178)), (0.45, (52, 130, 232)), (0.8, (112, 190, 255)), (1, (178, 226, 255))), light)
            color = mix((18, 62, 150), color, smooth(0, 0.07, d[y][x]) * 0.75 + 0.25)
            glow = math.hypot((u - 0.58) / 0.24, (v - 0.80) / 0.12)
            color = mix(color, (196, 238, 255), 0.65 * (1 - smooth(0, 1, glow)))
            out[y][x] = over(out[y][x], color, smooth(0, 0.010, d[y][x]))
    # the reflection of a window, and its echo below
    shine = depth(curve([(0.44, 0.31), (0.47, 0.35), (0.37, 0.50), (0.32, 0.65), (0.28, 0.66), (0.28, 0.55), (0.35, 0.42)]))
    for y in range(N):
        for x in range(N):
            if shine[y][x] > 0:
                out[y][x] = over(out[y][x], (240, 250, 255), 0.85 * smooth(0, 0.022, shine[y][x]))
    dot(out, 0.325, 0.745, 0.028, (240, 250, 255), 0.8, 0.6)
    return out


def wind():
    out = canvas()
    # each gust runs in from the left and curls up (or down) around a center at its end
    def gust(start, cx, cy, radius, up, width):
        points = list(start)
        for i in range(12):
            a, r = i * 0.45, radius * (1 - i * 0.05)
            points.append((cx + r * math.sin(a), cy + up * r * math.cos(a)))
        line = curve(points, closed=False, steps=24)
        for i, (px, py) in enumerate(line):
            t = i / (len(line) - 1)
            yield px, py, width * (0.3 + 0.7 * smooth(0, 0.4, t)) * (1 - 0.5 * smooth(0.6, 1, t)), smooth(0, 0.22, t)

    gusts = [
        list(gust([(0.04, 0.45), (0.24, 0.415), (0.44, 0.43)], 0.59, 0.265, 0.155, 1, 0.044)),
        list(gust([(0.12, 0.60), (0.36, 0.57), (0.62, 0.59)], 0.81, 0.470, 0.118, 1, 0.037)),
        list(gust([(0.03, 0.73), (0.20, 0.71), (0.38, 0.70)], 0.55, 0.825, 0.125, -1, 0.040)),
    ]
    for line in gusts:
        cover = [[(0.0, 0.0)] * N for _ in range(N)]
        for px, py, w, alpha in line:
            for y in range(max(0, int((py - w) * N)), min(N, int((py + w) * N) + 2)):
                for x in range(max(0, int((px - w) * N)), min(N, int((px + w) * N) + 2)):
                    dx, dy = (x + 0.5) / N - px, (y + 0.5) / N - py
                    q = math.hypot(dx, dy) / w
                    if q < 1:
                        a = alpha * smooth(1, 0.72, q)
                        if a > cover[y][x][0]:
                            cover[y][x] = (a, 0.5 - 0.5 * (dx + 1.6 * dy) / (1.9 * w))
        for y in range(N):
            for x in range(N):
                a, light = cover[y][x]
                if a > 0:
                    color = ramp(((0, (112, 168, 170)), (0.45, (186, 224, 216)), (1, (250, 255, 252))), light)
                    out[y][x] = over(out[y][x], color, a)
    return out


def earth():
    d = depth([(0.10, 0.66), (0.17, 0.42), (0.33, 0.21), (0.52, 0.12), (0.71, 0.20), (0.86, 0.42), (0.92, 0.64),
               (0.83, 0.82), (0.62, 0.91), (0.34, 0.90), (0.17, 0.82)])
    # flat faces, each with its own tilt toward the light at the upper left
    faces = [(0.40, 0.26, 0.98), (0.20, 0.52, 0.80), (0.50, 0.55, 0.64), (0.78, 0.36, 0.46), (0.30, 0.90, 0.38),
             (0.70, 0.86, 0.16)]
    grain, coarse, bend = noise(5, 60), noise(8, 14), noise(11, 6)
    out = canvas()
    for y in range(N):
        for x in range(N):
            if d[y][x] <= 0:
                continue
            u, v = (x + 0.5) / N, (y + 0.5) / N
            a, b = u + 0.07 * (bend(u, v) - 0.5), v + 0.07 * (bend(v, u) - 0.5)
            (d0, light), (d1, _) = sorted((math.hypot(a - fx, b - fy), l) for fx, fy, l in faces)[:2]
            edge = d1 - d0
            light += 0.30 * (coarse(u, v) - 0.5) + 0.16 * (grain(u, v) - 0.5)
            light += 0.10 * (1 - smooth(0, 0.020, abs(edge - 0.016)))
            light -= 0.12 * (1 - smooth(0, 0.010, edge))
            light -= 0.18 * (1 - smooth(0, 0.05, d[y][x])) * smooth(0.45, 0.9, v)
            color = ramp(((0, (66, 42, 28)), (0.35, (128, 84, 46)), (0.7, (196, 142, 78)), (1, (240, 202, 138))), light)
            out[y][x] = over(out[y][x], color, smooth(0, 0.008, d[y][x]))
    return out


def save(paint):
    big, rows = paint(), []
    for y in range(0, N, SCALE):
        row = bytearray(b"\0")
        for x in range(0, N, SCALE):
            group = [big[y + j][x + i] for j in range(SCALE) for i in range(SCALE)]
            alpha = sum(p[3] for p in group)
            row += bytes(round(sum(p[k] * p[3] for p in group) / alpha) if alpha else 0 for k in range(3))
            row.append(round(255 * alpha / len(group)))
        rows.append(bytes(row))
    chunk = lambda kind, data: struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / ("painted_%s.png" % paint.__name__)).write_bytes(
        b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(b"".join(rows), 9)) + chunk(b"IEND", b""))


if __name__ == "__main__":
    with ProcessPoolExecutor(4) as pool:
        list(pool.map(save, (fire, water, wind, earth)))
