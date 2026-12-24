"""Draw the cauldron page's vials, rune stones, parchment and workbench, four artboard pixels to each pixel."""
import math
from pathlib import Path
import struct
import zlib

OUT = Path(__file__).resolve().parents[1] / "assets/ui/workshop"
SCALE = 4
CLEAR = (0, 0, 0, 0)


def rgb(value):
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


LINE = rgb("1B1630")
ELEMENTS = {
    "fire": ("FF7A4D", "FFC08A", "C4472B"), "water": ("6AABFF", "B8DCFF", "3B6FC4"),
    "wind": ("D6F0E6", "FFFFFF", "9CC4B6"), "earth": ("E0A850", "F7D695", "9C6A2C"),
}
VIAL = """
...kkkk...
...kcck...
...kkkk...
..kgggGk..
...kggk...
...kggk...
..kgggGk..
.kgggggGk.
kgwlllllGk
kgwlllllGk
kgwlllldGk
kglllllddk
.kllllddk.
..kkkkkk..
"""
RUNES = {
    "projectile": ["......x", ".....xx", "x...xx.", ".x.xx..", "..xx...", ".x.x...", "x...x.."],
    "puddle":     [".......", "..xxx..", ".x...x.", "x..x..x", ".x...x.", "..xxx..", "......."],
    "orbit":      ["..xxx..", ".x...x.", "x.....x", "x..x..x", "x.....x", ".x...x.", "..xxx.."],
    "cone":       ["x..x..x", ".x.x.x.", "x.....x", ".x.x.x.", "...x...", "..xxx..", "...x..."],
    "burst":      ["x..x..x", ".x.x.x.", "..xxx..", "xxx.xxx", "..xxx..", ".x.x.x.", "x..x..x"],
}


def save(name, rows):
    rows = [[c for c in row for _ in range(SCALE)] for row in rows for _ in range(SCALE)]
    raw = b"".join(b"\0" + bytes(v for c in row for v in c) for row in rows)

    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    header = struct.pack(">IIBBBBB", len(rows[0]), len(rows), 8, 6, 0, 0, 0)
    (OUT / (name + ".png")).write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
                                       + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def vial(name, colors):
    main, light, dark = map(rgb, colors)
    key = {".": CLEAR, "k": LINE, "c": rgb("A9774A"), "g": rgb("8E95C2"), "G": rgb("6A70A0"),
           "w": light, "l": main, "d": dark}
    rows = [[key[c] for c in line] for line in VIAL.split()]
    save("vial_" + name, rows)
    # the same vial without its cork, tipped to pour to the right
    size, angle = 18, math.radians(118)
    tipped = []
    for y in range(size):
        row = []
        for x in range(size):
            dx, dy = x - 8.5, y - 8.5
            sx = round(dx * math.cos(angle) + dy * math.sin(angle) + 4.5)
            sy = round(-dx * math.sin(angle) + dy * math.cos(angle) + 7.5)
            row.append(rows[sy][sx] if 3 <= sy < 14 and 0 <= sx < 10 else CLEAR)
        tipped.append(row)
    save("pour_" + name, tipped)


def rune(name, mark):
    size, rows = 13, []
    for y in range(size):
        row = []
        for x in range(size):
            dx, dy = min(x, size - 1 - x), min(y, size - 1 - y)
            depth = min(dx, dy, dx + dy - 2)
            if depth < 0:
                row.append(CLEAR)
            elif depth == 0:
                row.append(LINE)
            elif 3 <= x < 10 and 3 <= y < 10 and mark[y - 3][x - 3] == "x":
                row.append(rgb("F1EAFF"))
            elif depth == 1:
                row.append(rgb("9A98BC") if x + y < size else rgb("55537A"))
            else:
                row.append(rgb("6E6C93") if (x * 5 + y * 3) % 11 else rgb("65638A"))
        rows.append(row)
    save("rune_" + name, rows)


def parchment():
    paper, light, shade, edge = rgb("E6D8B5"), rgb("F1E7CB"), rgb("C9B385"), rgb("5E4630")
    # a loose note with a worn edge; slices of 16
    size, rows = 16, []
    for y in range(size):
        row = []
        for x in range(size):
            dx, dy = min(x, size - 1 - x), min(y, size - 1 - y)
            if dx + dy == 0 or (x, y) in ((1, 0), (15, 13), (0, 14)):
                row.append(CLEAR)
            elif dx == 0 or dy == 0 or dx + dy == 1:
                row.append(edge)
            else:
                row.append(shade if y == size - 2 or x == size - 2 else light if y == 1 else paper)
        rows.append(row)
    save("note", rows)
    # a scroll held open by a roll at each end; slices of 24 and 12
    width, height, rows = 20, 14, []
    for y in range(height):
        row = []
        for x in range(width):
            dx = min(x, width - 1 - x)
            if dx < 5:
                end = y in (0, height - 1)
                row.append(CLEAR if end and dx in (0, 4) else edge if end or dx in (0, 4)
                           else light if dx == 1 else paper if dx == 2 else shade)
            elif y in (0, height - 1):
                row.append(CLEAR)
            elif y in (1, height - 2):
                row.append(edge)
            else:
                row.append(shade if y == height - 3 or dx == 5 else paper)
        rows.append(row)
    save("scroll", rows)


def bench():
    rows = []
    for y in range(26):
        row = []
        for x in range(240):
            plank = (y - 3) // 8
            seam = (x + plank * 37) % 80 == 0
            grain = (x * 3 + y * 17 + (x // 9) * 5) % 23 == 0
            if y == 0:
                c = rgb("8D6A58")
            elif y == 1:
                c = rgb("6B4C46")
            elif y == 2 or (y - 3) % 8 == 7 or seam:
                c = rgb("241A2B")
            else:
                c = rgb("3A2A38") if grain else rgb("45323F")
            row.append(c)
        rows.append(row)
    save("bench", rows)


def main():
    for name, colors in ELEMENTS.items():
        vial(name, colors)
    for name, mark in RUNES.items():
        rune(name, mark)
    parchment()
    bench()


if __name__ == "__main__":
    main()
