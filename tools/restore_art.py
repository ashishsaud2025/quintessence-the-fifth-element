"""Restore the archived dungeon art and build Defold animations from the source frames."""
from pathlib import Path
from zipfile import ZipFile
import re

ROOT = Path(__file__).resolve().parents[1]
ARCHIVE = ROOT / "legacy/quintessence-assets.zip"
ATLAS = ROOT / "assets/art/shapes.atlas"
MARKER = "# Archived elemental animations"

# Source animation groups chosen from the archived frames for each spell shape.
GROUPS = {
    "cast": ["cast13_earth", "cast13_fire", "cast13_water", "cast13_wind"],
    "bolt": ["headflame_earth", "orbflame_fire", "orbflame_water", "orbflame_wind"],
    "puddle": ["pool3_earth", "pool16_fire", "pool26_water", "pool26_wind"],
    "cone": ["spray114_earth", "spray123_fire", "spray114_water", "spray123_wind"],
    "burst": ["nova115_earth", "nova125_fire", "nova1114_water", "nova115_wind"],
    "orbit": ["orbflame_earth", "orbflame_fire", "orbflame_water", "orbflame_wind"],
    "hit": ["hit1033_earth", "hit1033_fire", "hit232_water", "hit232_wind"],
}
RESTORE = {
    "assets/art/env/td_floor_a.png": "assets/art/dungeon/tile_floor_a.png",
    "assets/art/env/td_floor_b.png": "assets/art/dungeon/tile_floor_b.png",
    "assets/art/env/td_pillar.png": "assets/art/dungeon/rune_pillar.png",
    "assets/art/env/td_torch.png": "assets/art/dungeon/tile_torch.png",
    "assets/art/env/td_wall_face.png": "assets/art/dungeon/td_wall_face.png",
    "assets/art/env/td_wall_top.png": "assets/art/dungeon/td_wall_top.png",
}
ELEMENTS = ["earth", "fire", "water", "wind"]


def main():
    animations = []
    with ZipFile(ARCHIVE) as archive:
        names = archive.namelist()
        for source, dest in RESTORE.items():
            (ROOT / dest).write_bytes(archive.read(source))
        for source in names:
            if source.startswith("assets/art/actors/") and source.endswith(".png"):
                (ROOT / source).write_bytes(archive.read(source))
        for shape, groups in GROUPS.items():
            for element, group in zip(ELEMENTS, groups):
                prefix = "assets/art/fxa/fxa_" + group + "_"
                frames = sorted(n for n in names if n.startswith(prefix) and re.search(r"_\d+\.png$", n))
                if not frames:
                    raise ValueError("Missing frames for " + prefix)
                paths = []
                for index, frame in enumerate(frames):
                    dest = f"assets/art/spells/{group}_{index:02}.png"
                    path = ROOT / dest
                    path.parent.mkdir(parents=True, exist_ok=True)
                    path.write_bytes(archive.read(frame))
                    paths.append(dest)
                playback = "PLAYBACK_ONCE_FORWARD" if shape in ("cast", "hit", "cone", "burst") else "PLAYBACK_LOOP_FORWARD"
                images = "\n".join('  images { image: "/' + path + '" }' for path in paths)
                animations.append(f'animations {{\n  id: "spell_{shape}_{element}"\n{images}\n  playback: {playback}\n  fps: 14\n}}')
    base = ATLAS.read_text().split(MARKER)[0].rstrip()
    ATLAS.write_text(base + "\n" + MARKER + "\n" + "\n".join(animations) + "\n")


if __name__ == "__main__":
    main()
