# Quintessence interface design system

Dark fantasy pixel-art action RPG, built in Defold on a 960 x 640 artboard. This file is the reference for every screen. The values live in [theme.lua](../src/view/theme.lua), the frame art in [build_ui_skin.py](../tools/build_ui_skin.py) and the template nodes in [hud.gui](../main/hud.gui). Change them together.

## Where it comes from

The ui-ux-pro-max generator was run twice, for "dark fantasy RPG game" and "gaming pixel art". The first run returned a web SaaS look (Swiss minimalism, felt green) and was rejected. What was kept:

| Source | Used for |
|---|---|
| Generator, style "Pixel Art" | Blocky frames, sharp nearest-filtered edges, a limited palette |
| Palette search, "Gaming" (`#7C3AED` on `#0F0F23`) | Violet actions on a near-black violet ground |
| The previous game's cauldron screen | Gold double borders with chamfered corners, the workshop backdrop, keycaps |
| UX search | 4.5:1 text, press feedback, shared timings, no decorative loops, a reduced motion switch |

The generator also suggested Press Start 2P with VT323. The project keeps IM FELL and Alegreya Sans, which are already bundled and stay legible in the long dialogue lines.

## Colour

| Role | Token | Hex | Use |
|---|---|---|---|
| Primary | frame art | `#6D3BD1` | The one main action on a screen, the selected tab |
| Primary, hover | frame art | `#7C46DD` | |
| Secondary | `raised` | `#2A2050` | Other buttons, hovered cards |
| Surface | `surface` | `#1A1333` | Panels and cards |
| Ground | `ink` | `#0F0B1F` | Backdrop, HUD plates (84% opaque), outline of text on the room |
| Accent | `gold` | `#F2C14E` | Headings, counts, ready spells. Never a button fill |
| Border | frame art | `#D9A441`, `#8A5A1F` | Panels and the primary button |
| Quiet border | `rim` | `#6F5BB0` | Secondary buttons, dividers |
| Text | `ivory` | `#F4ECD8` | |
| Secondary text | `muted` | `#BDB2D6` | |
| Danger text | `red` | `#FF8A7A` | |
| Health | `health` | `#B82F40` | Player and boss bars |
| Keycap | frame art | `#E9DFC4` | With `ink` text |

Elements: fire `#FF6A3D`, water `#5B9DFF`, wind `#D6F0E6`, earth `#D39A4A`. Pair the colour with its icon or name, never colour alone.

Contrast ratios, calculated with the WCAG formula:

| Text | On | Ratio |
|---|---|---|
| Ivory | surface / raised | 15.1 / 12.6 |
| Ivory | primary / primary hover | 5.6 / 4.7 |
| Ivory | health bar | 5.1 |
| Muted | surface / raised | 8.9 / 7.4 |
| Gold | surface / raised | 10.6 / 8.8 |
| Danger | surface | 7.7 |
| Ink | keycap | 14.5 |

Disabled controls are exempt, but a disabled spell slot keeps its text at full strength because the player still needs to read it.

## Type

| Step | Size | Font | Use |
|---|---|---|---|
| Hero | 64 to 72 | display | Game title, Victory, You Fell |
| Heading | 48 | display | Screen title, with a gold rule under it |
| Title | 24 | display | Panel titles, card and speaker names |
| Button | 22 | display | |
| Body | 21 | body | Sentences and dialogue |
| Label | 18 | either | Rows, HUD names, counts |
| Caption | 16 | body | Keycaps, cooldowns, hints. Nothing is smaller |

`display` is IM FELL small caps, `body` is Alegreya Sans. Both are distance field fonts with an outline channel. Text that sits straight on the room, such as damage numbers, banners and relics, uses `ui.outline`.

## Space and layout

- Work on an 8 px grid. Use 4 px only inside a control.
- Buttons are 48 high, 56 for the title action and 44 for the key binding rows. Keep at least 4 px between rows and 8 px between other controls.
- One primary button to a screen. Enter always triggers it, and its keycap says so (not on touch).
- The HUD stays in the four corners, clear of the doors in the middle of each wall. A centred element goes under the wall, not on it.
- Conversations keep the speaker's portrait on the left and their name on a tab above the text.

## Defold rules

- Frames are slice-9 clones of the templates in `hud.gui`: 12 px slices for panels and buttons, 8 px for plates and keycaps, 4 px for bars.
- `backdrop` uses `ADJUST_MODE_STRETCH`, so menus fill the window. Everything else uses `FIT` and stays square.
- `hud_top_left`, `hud_top_right`, `hud_bottom_left` and `hud_bottom_right` are anchored to their window corners. On touch they are not, because the touch areas are measured on the artboard.
- Meters and left-aligned text use `PIVOT_W`. Set `size.x` to fill a meter.
- Put the contents of a control inside it with `ui.within`, so they scale and fade with it.
- Do not use GUI layers. They would draw a leaving screen's text over the arriving one.

## States

| State | Look |
|---|---|
| Normal | The frame as drawn |
| Hover | The `_hot` drawing (bright gold border, lighter fill) and scale 1.02 over 0.10 s. Pointer only |
| Pressed | Scale 0.94 back to 1 with `EASING_OUTBACK`, and a dark tint clearing, over 0.18 s |
| Disabled | Dark tint at 55%. Pressing it gives a short sideways shake |
| Selected | The primary frame |

## Motion

| Token | Seconds | Use |
|---|---|---|
| `press` | 0.18 | Button bounce, count and slot pops |
| `hover` | 0.10 | |
| `enter` | 0.22 | A screen fades and slides in, `EASING_OUTCUBIC` |
| `exit` | 0.12 | Always shorter than `enter` |
| `stagger` | 0.05 | Between cards |
| `bar` | 0.35 | The pale strip that shows lost health |

- A press acts at once. Animation never delays input.
- A screen animates when it opens, not when a value on it changes.
- Only one thing loops: the health bar pulses at a quarter health or less.
- `reduced_motion = 1` under `[quintessence]` in `game.project` sets every token to 0.
