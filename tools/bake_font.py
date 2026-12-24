"""Bake Pixelify Sans to a bitmap font on its own pixel grid, so every edge of the game's text is crisp.

Defold would smooth the outlines at most sizes. Here each pixel of the typeface becomes a block of texels."""
from pathlib import Path
import struct
import zlib

FOLDER = Path(__file__).resolve().parents[1] / "assets/ui/font"
CHARS = range(32, 127)
# the typeface's grid, in font units, and the texels for each of its pixels
PITCH_X, PITCH_Y, LEFT, BASE, TEXELS = 90, 88.8, 60, -12, 4
TOP, BOTTOM = 9, -3
COLUMNS = 16
SPACE = 5
# The typeface's own forms of these are easily read as other letters at this size (B as G, 2 as 8,
# H as M), so they are redrawn plainly. Rows run from the top down to the line the text stands on.
PLAIN = {
    "B": "####. #...# #...# ####. #...# #...# ####.",
    "C": ".#### #.... #.... #.... #.... #.... .####",
    "L": "#.... #.... #.... #.... #.... #.... #####",
    "w": "#...# #...# #.#.# #.#.# .#.#.",
    "E": "##### #.... #.... ####. #.... #.... #####",
    "F": "##### #.... #.... ####. #.... #.... #....",
    "H": "#...# #...# #...# ##### #...# #...# #...#",
    "T": "##### ..#.. ..#.. ..#.. ..#.. ..#.. ..#..",
    "Z": "##### ....# ...#. ..#.. .#... #.... #####",
    "2": ".###. #...# ....# ...#. ..#.. .#... #####",
    "3": ".###. #...# ....# ..##. ....# #...# .###.",
    "5": "##### #.... ####. ....# ....# #...# .###.",
    "7": "##### ....# ...#. ..#.. ..#.. ..#.. ..#..",
    "e": ".###. #...# ##### #.... .###.",
    "z": "##### ...#. ..#.. .#... #####",
}


class Font:
    def __init__(self, path):
        self.data = path.read_bytes()
        self.tables = {}
        for i in range(self.get("H", 4)):
            tag, _, offset, _ = struct.unpack_from(">4sIII", self.data, 12 + 16 * i)
            self.tables[tag.decode()] = offset
        self.long_offsets = self.get("h", self.tables["head"] + 50)
        self.metrics = self.get("H", self.tables["hhea"] + 34)
        self.glyphs = self.read_cmap()

    def get(self, kind, at):
        return struct.unpack_from(">" + kind, self.data, at)[0]

    def read_cmap(self):
        start, found = self.tables["cmap"], {}
        for i in range(self.get("H", start + 2)):
            table = start + self.get("I", start + 8 + 8 * i)
            if self.get("H", table) != 4:
                continue
            size = self.get("H", table + 6)
            ends = table + 14
            for s in range(0, size, 2):
                end, first = self.get("H", ends + s), self.get("H", ends + size + 2 + s)
                delta, where = self.get("H", ends + 2 * size + 2 + s), ends + 3 * size + 2 + s
                offset = self.get("H", where)
                for code in range(first, min(end, 126) + 1):
                    glyph = self.get("H", where + offset + 2 * (code - first)) if offset else code
                    found[code] = (glyph + delta) % 65536 if glyph or not offset else 0
        return found

    def advance(self, glyph):
        return self.get("H", self.tables["hmtx"] + 4 * min(glyph, self.metrics - 1))

    def contours(self, glyph):
        loca = self.tables["loca"]
        if self.long_offsets:
            at, end = self.get("I", loca + 4 * glyph), self.get("I", loca + 4 * glyph + 4)
        else:
            at, end = 2 * self.get("H", loca + 2 * glyph), 2 * self.get("H", loca + 2 * glyph + 2)
        if at == end:
            return []
        at += self.tables["glyf"]
        count = self.get("h", at)
        at += 10
        if count < 0:
            return self.compound(at)
        ends = [self.get("H", at + 2 * i) for i in range(count)]
        at += 2 * count
        at += 2 + self.get("H", at)
        flags = []
        while len(flags) <= ends[-1]:
            flag = self.data[at]
            at += 1
            flags.append(flag)
            if flag & 8:
                flags += [flag] * self.data[at]
                at += 1
        axes = []
        for short, same in ((2, 16), (4, 32)):
            value, axis = 0, []
            for flag in flags:
                if flag & short:
                    value += self.data[at] if flag & same else -self.data[at]
                    at += 1
                elif not flag & same:
                    value += self.get("h", at)
                    at += 2
                axis.append(value)
            axes.append(axis)
        points = list(zip(*axes))
        return [points[a:b + 1] for a, b in zip([0] + [e + 1 for e in ends], ends)]

    def compound(self, at):
        found, flags = [], 32
        while flags & 32:
            flags, glyph = self.get("H", at), self.get("H", at + 2)
            wide = flags & 1
            dx, dy = struct.unpack_from(">hh" if wide else ">bb", self.data, at + 4)
            assert flags & 2 and not flags & (8 | 64 | 128), "only plain offsets are supported"
            at += 8 if wide else 6
            found += [[(x + dx, y + dy) for x, y in c] for c in self.contours(glyph)]
        return found


def inside(contours, x, y):
    winding = 0
    for points in contours:
        for (x0, y0), (x1, y1) in zip(points, points[1:] + points[:1]):
            if (y0 <= y) != (y1 <= y) and x0 + (y - y0) * (x1 - x0) / (y1 - y0) > x:
                winding += 1 if y1 > y0 else -1
    return winding != 0


def bake(font, code):
    if chr(code) in PLAIN:
        drawn = PLAIN[chr(code)].split()
        width = len(drawn[0]) + 2
        blank = [False] * (width + 1)
        rows = [[False, *(c == "#" for c in row), False, False] for row in drawn]
        return width - 1, [blank] * (TOP - len(rows)) + rows + [blank] * -BOTTOM
    glyph = font.glyphs[code]
    contours = font.contours(glyph)
    # the typeface's own space is too narrow to part words at this size
    advance = SPACE if code == 32 else round(font.advance(glyph) / PITCH_X)
    rows = [[inside(contours, LEFT + (c + 0.5) * PITCH_X, BASE + (r + 0.5) * PITCH_Y) for c in range(-1, advance + 1)]
            for r in range(TOP - 1, BOTTOM - 1, -1)]
    return advance, rows


def save_png(path, rows):
    raw = b"".join(b"\0" + bytes(v for on in row for v in ((255,) * 4 if on else (0,) * 4)) for row in rows)

    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    header = struct.pack(">IIBBBBB", len(rows[0]), len(rows), 8, 6, 0, 0, 0)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
                     + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def main():
    font = Font(FOLDER / "PixelifySans-Medium.ttf")
    glyphs = {code: bake(font, code) for code in CHARS}
    height = TOP - BOTTOM
    cell_w, cell_h = max(len(rows[0]) for _, rows in glyphs.values()) + 1, height + 1
    sheet = [[False] * (COLUMNS * cell_w) for _ in range(-(-len(glyphs) // COLUMNS) * cell_h)]
    lines = []
    for i, (code, (advance, rows)) in enumerate(glyphs.items()):
        x, y = i % COLUMNS * cell_w, i // COLUMNS * cell_h
        for r, row in enumerate(rows):
            sheet[y + r][x:x + len(row)] = row
        numbers = [n * TEXELS for n in (x, y, len(rows[0]), height, -1, 0, advance)]
        lines.append("char id=%d x=%d y=%d width=%d height=%d xoffset=%d yoffset=%d xadvance=%d page=0 chnl=15"
                     % (code, *numbers))
    big = [[on for on in row for _ in range(TEXELS)] for row in sheet for _ in range(TEXELS)]
    save_png(FOLDER / "pixel.png", big)
    head = ['info face="Pixelify Sans" size=%d bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 '
            'padding=0,0,0,0 spacing=1,1 outline=0' % (height * TEXELS),
            "common lineHeight=%d base=%d scaleW=%d scaleH=%d pages=1 packed=0"
            % (height * TEXELS, TOP * TEXELS, len(big[0]), len(big)),
            'page id=0 file="pixel.png"', "chars count=%d" % len(lines)]
    (FOLDER / "pixel.fnt").write_text("\n".join(head + lines) + "\n")
    return glyphs


if __name__ == "__main__":
    main()
