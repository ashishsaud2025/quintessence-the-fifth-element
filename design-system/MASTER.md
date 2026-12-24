# Quintessence interface colors

The interface keeps the layout it has on `main`. Only the palette is themed: arcane violet with gold light. The values are at the top of [interface.lua](../src/view/interface.lua).

| Role | Name in code | Hex | Use |
|---|---|---|---|
| Ground | `ink` | `#120B26` | Backgrounds, HUD plates (82% opaque), text on gold |
| Surface | `panel` | `#231645` | Panels, cards, buttons |
| Inset | `inset` | `#3A2670` | Inner lines, empty bars |
| Border | `brass` | `#7A5BD0` | Panel and button edges |
| Accent | `gold` | `#F2C862` | Main button, headings, keys |
| Text | `ivory` | `#F6EFFF` | |
| Secondary text | `muted` | `#C3B4E3` | |
| Health and danger | `red` | `#E4567D` | Health bars, warnings |

Elements: fire `#FF6A3D`, water `#5B9DFF`, wind `#D6F0E6`, earth `#D39A4A`.

Text, secondary text and accent are all at least 8:1 on the ground and the surface.
