# Quintessence interface colors

The interface keeps the layout it has on `main`. The exceptions are the cauldron page, which is a workshop scene drawn by [draw_workshop.py](../tools/draw_workshop.py), and the relic names, which sit under the ingredient counts. Elsewhere only the palette is themed: soft twilight lavender. The interface stays pale and low in saturation so that the four elements are the strongest colors on the screen. The values are at the top of [interface.lua](../src/view/interface.lua).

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

All text is at least 4.5:1 on the ground, the surface and the health bar. Element icons are at least 5:1 on the ground and 4:1 on the surface.
