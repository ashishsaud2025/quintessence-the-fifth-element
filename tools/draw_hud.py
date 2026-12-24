"""Draw the in-game HUD's pixel art: spell tiles, the spell and relic marks on them, and the portrait frame.

Marks are drawn in greys. The HUD tints the `_a` layer with a spell's first element and `_b` with its second."""
import math
from pathlib import Path
import struct
import zlib

OUT = Path(__file__).resolve().parents[1] / "assets/ui/hud"
CLEAR, WHITE, SHADE, DEEP = (0, 0, 0, 0), (255,) * 4, (176, 176, 176, 255), (118, 118, 118, 255)
KEY = {".": CLEAR, "#": WHITE, "+": SHADE, "-": DEEP}


def save(name, rows):
    raw = b"".join(b"\0" + bytes(v for c in row for v in c) for row in rows)

    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    header = struct.pack(">IIBBBBB", len(rows[0]), len(rows), 8, 6, 0, 0, 0)
    (OUT / (name + ".png")).write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
                                       + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def tile(size):
    """The body of a tile and the rim that lights up when its spell is ready, both with clipped corners."""
    body, rim = [], []
    for y in range(size):
        a, b = [], []
        for x in range(size):
            dx, dy = min(x, size - 1 - x), min(y, size - 1 - y)
            edge = min(dx, dy, dx + dy - 1)
            corner = dx + dy <= 6 and max(dx, dy) <= 4
            a.append(CLEAR if edge < 0 else WHITE)
            b.append(WHITE if edge == 1 else SHADE if edge == 2 and corner else CLEAR)
        body.append(a)
        rim.append(b)
    save("tile", body)
    save("rim", rim)


# Each shape is a function from a point, measured from the middle, to (layer, tone).
def bolt(x, y):
    hx, hy = x - 2.5, y + 2.5
    if math.hypot(hx, hy) <= 2.2:
        return "b", "#"
    if math.hypot(hx, hy) <= 4.3:
        return "a", "#" if hx - hy < 3 else "+"
    along, across = (y - x + 5) / math.sqrt(2), abs(x + y) / math.sqrt(2)
    if 0 < along < 12 and across < 3.6 * (1 - along / 12):
        return "a", "+" if along < 7 else "-"


def pool(x, y):
    d = math.hypot(x / 7.6, (y - 2) / 4.3)
    if d <= 0.42:
        return "b", "#"
    if d <= 1:
        return "a", "#" if d > 0.76 else "-"
    if (x, y) in ((-3.5, -4.5), (2.5, -5.5), (3.5, -5.5), (2.5, -6.5), (3.5, -6.5)):
        return "a", "+"


def orbit(x, y):
    for i in range(3):
        a = math.radians(90 + 120 * i)
        if math.hypot(x - 5.4 * math.cos(a), y + 5.4 * math.sin(a)) <= 2.2:
            return "a", "#"
    d = math.hypot(x, y)
    if d <= 1.7:
        return "b", "#"
    if 5 <= d <= 6:
        return "a", "-"


def spray(x, y):
    d, a = math.hypot(x + 7.5, y), abs(math.degrees(math.atan2(y, x + 7.5)))
    if a > 38 or d < 1.5:
        return None
    if d <= 4:
        return "a", "#"
    if 5.4 <= d <= 8.4:
        return "b", "#"
    if 10 <= d <= 14.6:
        return "a", "#" if d < 12.5 else "+"


def nova(x, y):
    d = math.hypot(x, y)
    if d <= 2.6:
        return "b", "#"
    if min(abs(x), abs(y)) < 1 and 3.8 < d <= 8:
        return "a", "#"
    if abs(abs(x) - abs(y)) < 1.2 and 4 < d <= 7.6:
        return "a", "+"


def spark(x, y):
    if math.hypot(x, y) <= 1.8:
        return "b", "#"
    if math.sqrt(abs(x)) + math.sqrt(abs(y)) <= 3.25:
        return "a", "#" if x + y < 1 else "+"


SHAPES = {"projectile": bolt, "puddle": pool, "orbit": orbit, "cone": spray, "burst": nova, "basic": spark}

DASH = """
................
................
.##....##.......
.+##...+##......
..+##...+##.....
...+##...+##....
....+##...+##...
.....+##...+##..
.....+##...+##..
....+##...+##...
...+##...+##....
..+##...+##.....
.+##...+##......
.##....##.......
................
................
"""
MOUSE = """
...-----...
..-LL-RR-..
.-LLL-RRR-.
.-LLL-RRR-.
.-LLL-RRR-.
.-LLL-RRR-.
.---------.
.-#######-.
.-#######-.
.-#######-.
.-######+-.
..-####+-..
...-----...
"""
RELICS = {
    "inferno_heart": """
.....#......
....##..#...
..#.###.##..
.##########.
.####++####.
.###+--+###.
.###+--+###.
..###++###..
...######...
....####....
.....##.....
............
""",
    "echoing_crystal": """
.....##.....
....#++#....
...##++##...
#..##+-##..#
#..##+-##..#
#..##+-##..#
#..##+-##..#
#..##+-##..#
...##+-##...
....#+-#....
.....##.....
............
""",
    "ancient_catalyst": """
....####....
.....++.....
.....##.....
.....##.....
....#..#....
...#....#...
..#..+...#..
.#++#++++##.
.#+--+++-##.
.##-+++-###.
..########..
............
""",
    "orbital_crown": """
.....##.....
.....##.....
#....##....#
##..####..##
##.##++##.##
####+--+####
###++--++###
.##########.
............
.++++++++++.
.##########.
............
""",
}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    tile(24)
    for name, shape in SHAPES.items():
        for layer in "ab":
            rows = []
            for y in range(16):
                points = [shape(x - 7.5, y - 7.5) for x in range(16)]
                rows.append([KEY[p[1]] if p and p[0] == layer else CLEAR for p in points])
            save("mark_%s_%s" % (name, layer), rows)
    for name, art in {"mark_dash": DASH, **{"relic_" + k: v for k, v in RELICS.items()}}.items():
        save(name, [[KEY[c] for c in row] for row in art.split()])
    for name, pressed in (("left", "L"), ("right", "R")):
        # the button to press is lit in rose
        colors = {".": CLEAR, "-": (43, 42, 71, 255), "#": (203, 198, 230, 255), "+": (138, 134, 189, 255)}
        colors.update({c: (255, 157, 180, 255) if c == pressed else (138, 134, 189, 255) for c in "LR"})
        save("mouse_" + name, [[colors[c] for c in row] for row in MOUSE.split()])


if __name__ == "__main__":
    main()
