# Quintessence interface colors

The interface keeps the layout it has on `main`. The exceptions are the cauldron page, which is a rune circle drawn over the dimmed room, and the HUD during play: a portrait, health bar and room pips at the top left with relics under them, the spell tiles at the bottom left, the room name at the top right and the ingredients at the bottom right. Its pixel art is drawn by [draw_hud.py](../tools/draw_hud.py) at two screen pixels for each of its own, and a spell's mark takes the colors of its two elements. Elsewhere only the palette is themed: soft twilight lavender. The interface stays pale and low in saturation so that the four elements are the strongest colors on the screen. The values are at the top of [interface.lua](../src/view/interface.lua).

| Role | Name in code | Hex | Use |
|---|---|---|---|
| Ground | `ink` | `#2B2A47` | Backgrounds, HUD plates (82% opaque), text on the accent |
| Surface | `panel` | `#3A3960` | Panels, cards, buttons |
| Inset | `inset` | `#4C4A78` | Inner lines, empty bars |
| Border | `brass` | `#8A86BD` | Panel and button edges |
| Accent | `gold` | `#D8CBFF` | Main button, headings, keys |
| Text | `ivory` | `#FAF7FF` | |
| Secondary text | `muted` | `#CBC6E6` | |
| Warnings | `red` | `#FF9DB4` | |
| Health | `health` | `#C2416B` | Player and boss bars |

Elements: fire `#FF7A4D`, water `#6AABFF`, wind `#D6F0E6`, earth `#E0A850`. Do not use orange, blue or gold for anything else in the interface.

The first page joins the four element icons in a ring. The ten elements they make have emblems in the same thin lines, colored from one parent to the other, made by [draw_compounds.py](../tools/draw_compounds.py) and drawn with the `smooth` material.

The typeface is Pixelify Sans, baked to its own pixel grid by [bake_font.py](../tools/bake_font.py). `label` rounds every size to a whole step of that grid (about 17, 23, 34, 45 pixels and up), so no text is smaller than 17.

All text is at least 4.5:1 on the ground, the surface and the health bar. Element icons are at least 5:1 on the ground and 4:1 on the surface.
