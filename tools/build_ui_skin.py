"""Draw the interface skin (slice-9 frames, bars, keycap, backdrop) from the colours in design-system/MASTER.md."""
from pathlib import Path
import struct
import zlib

OUT = Path(__file__).resolve().parents[1] / "assets/ui/skin"
PIXEL = 2  # artboard pixels for each pixel of the drawing


def rgba(value, alpha=255):
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4)) + (alpha,)


INK, SURFACE, RAISED = "0F0B1F", "1A1333", "2A2050"
GOLD, BRONZE, SHADOW, BRIGHT, RIM = "D9A441", "8A5A1F", "0A0716", "F7D774", "6F5BB0"
CLEAR = (0, 0, 0, 0)


def save(name, rows, pixel=PIXEL):
    rows = [[c for c in row for _ in range(pixel)] for row in rows for _ in range(pixel)]
    raw = b"".join(b"\0" + bytes(v for c in row for v in c) for row in rows)

    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    header = struct.pack(">IIBBBBB", len(rows[0]), len(rows), 8, 6, 0, 0, 0)
    (OUT / (name + ".png")).write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
                                       + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def mix(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def frame(name, size, border, top, bottom=None, stud=None, cut=2):
    """Chamfered corners, one colour for each border step, then a two-tone fill."""
    rows = []
    for y in range(size):
        row = []
        for x in range(size):
            dx, dy = min(x, size - 1 - x), min(y, size - 1 - y)
            depth = min(dx, dy, dx + dy - cut)
            if depth < 0:
                row.append(CLEAR)
            elif depth < len(border):
                row.append(border[depth])
            elif stud and dx == dy == len(border):
                row.append(stud)
            else:
                row.append(top if y < size // 2 or not bottom else bottom)
        rows.append(row)
    save(name, rows)


def backdrop():
    """A dim brick wall with a violet glow, drawn at a quarter of the artboard."""
    rows = []
    for y in range(160):
        row = []
        for x in range(240):
            course = y // 8
            joint = y % 8 == 0 or (x + course % 2 * 8) % 16 == 0
            brick = ((x + course % 2 * 8) // 16 * 7 + course * 13) % 5
            glow = max(0, 1 - ((x - 120) / 135) ** 2 - ((y - 72) / 95) ** 2)
            glow = int(glow * 6) / 6
            c = mix(rgba("0B0817"), rgba("1C1440"), glow)
            row.append(mix(c, rgba("080512"), 0.45) if joint else mix(c, rgba("2A2050"), brick * 0.025))
        rows.append(row)
    save("backdrop", rows, 1)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    dark = rgba(SHADOW)
    frame("panel", 24, [dark, rgba(GOLD), rgba(BRONZE)], rgba(SURFACE), stud=rgba(BRIGHT))
    frame("panel_hot", 24, [dark, rgba(BRIGHT), rgba(GOLD)], rgba(RAISED), stud=rgba("FFFFFF"))
    frame("panel_quiet", 24, [dark, rgba(RIM)], rgba(SURFACE))
    frame("button", 24, [dark, rgba(GOLD), rgba("4A2394")], rgba("6D3BD1"), rgba("6031BE"))
    frame("button_hot", 24, [dark, rgba(BRIGHT), rgba("8F5BEE")], rgba("7C46DD"), rgba("6D3BD1"))
    frame("button_quiet", 24, [dark, rgba(RIM)], rgba(RAISED), rgba("241B46"))
    frame("button_quiet_hot", 24, [dark, rgba(BRIGHT), rgba("55428F")], rgba("3B2D70"), rgba("33275F"))
    frame("plate", 16, [rgba(SHADOW, 235), rgba(RIM, 150)], rgba(INK, 214), cut=1)
    frame("bar_back", 12, [dark], rgba("251C40"), cut=1)
    # white, so the node colour tints it
    frame("bar_fill", 12, [rgba("FFFFFF")], rgba("F0F0F0"), rgba("D8D8D8"), cut=0)
    key = [[CLEAR] * 12 for _ in range(12)]
    for y in range(12):
        for x in range(12):
            dx, dy = min(x, 11 - x), min(y, 11 - y)
            if dx + dy > 0:
                key[y][x] = dark if not dx or not dy else rgba("B3A684") if y >= 9 else rgba("FFF9E8") if y == 1 else rgba("E9DFC4")
    save("keycap", key)
    save("gem", [[CLEAR if abs(x - 4) + abs(y - 4) > 4 else rgba(BRONZE) if abs(x - 4) + abs(y - 4) == 4
                  else rgba(BRIGHT) if x + y < 8 else rgba(GOLD) for x in range(9)] for y in range(9)])
    backdrop()


if __name__ == "__main__":
    main()
