"""Restore the archived dungeon art and build Defold animations from the source frames."""
from pathlib import Path
from zipfile import ZipFile
import re

ROOT = Path(__file__).resolve().parents[1]
ARCHIVE = ROOT / "legacy/quintessence-assets.zip"
ATLAS = ROOT / "assets/art/shapes.atlas"
MARKER = "# Archived elemental animations"

# Stills the room and the spells use as they are.
STILLS = [
    "assets/art/fx/fx_bubble.png",
    "assets/art/fx/fx_scorch.png",
    "assets/art/fx/fx_spark.png",
    "assets/art/fx/fx_swirl.png",
    "assets/art/icons/icon_rune.png",
    "assets/art/vignette.png",
]
# Archived name on the left, the name this project uses on the right.
RESTORE = {
    "assets/art/env/td_floor_a.png": "assets/art/dungeon/tile_floor_a.png",
    "assets/art/env/td_floor_b.png": "assets/art/dungeon/tile_floor_b.png",
    "assets/art/env/td_pillar.png": "assets/art/dungeon/rune_pillar.png",
    "assets/art/env/td_torch.png": "assets/art/dungeon/tile_torch.png",
    "assets/art/env/td_wall_face.png": "assets/art/dungeon/td_wall_face.png",
    "assets/art/env/td_wall_top.png": "assets/art/dungeon/td_wall_top.png",
}


def animation_blocks(atlas):
    """The archived atlas already lists every spell animation with its frame order, speed and playback."""
    return re.findall(r"^animations \{.*?^\}", atlas, re.S | re.M)


def restore(archive, source):
    path = ROOT / source
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(archive.read(source))


def main():
    with ZipFile(ARCHIVE) as archive:
        for source, dest in RESTORE.items():
            (ROOT / dest).write_bytes(archive.read(source))
        for source in archive.namelist():
            if source.startswith("assets/art/actors/") and source.endswith(".png"):
                (ROOT / source).write_bytes(archive.read(source))
        for source in STILLS:
            restore(archive, source)
        blocks = animation_blocks(archive.read("assets/art/shapes.atlas").decode())
        frames = {f for block in blocks for f in re.findall(r'image: "/([^"]+)"', block)}
        for frame in sorted(frames):
            restore(archive, frame)
    stills = [f'images {{ image: "/{source}" }}' for source in STILLS]
    base = ATLAS.read_text().split(MARKER)[0].rstrip()
    ATLAS.write_text("\n".join([base, MARKER, *stills, *blocks]) + "\n")


if __name__ == "__main__":
    main()
