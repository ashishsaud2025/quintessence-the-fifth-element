# Interface audit, December 2026

What was weak before the redesign, and what was done. The rules are in [MASTER.md](MASTER.md).

`main/hud.gui` had no nodes. `main/hud.gui_script` builds every screen in Lua through `src/view/interface.lua`, so there were no node IDs to keep. The template nodes were added to `hud.gui`, and the script now clones them.

| Area | Found | Change |
|---|---|---|
| Hierarchy | Flat teal rectangles with no texture, unlike the pixel-art rooms. A token called "gold" was teal | Violet and gold slice-9 frames after the previous game's art |
| Hierarchy | Titles, values and labels had similar weight | Fixed type steps, gold headings with a rule, one primary button |
| Readability | Pale text on a pale coral health bar | Darker bar and outlined text, 5.1:1 |
| Readability | HUD text at 13 and 14 px | 16 px minimum |
| Readability | Keys were written into the text, such as "Continue [Enter]" | Drawn as keycaps |
| Alignment | The relic list ran into the Dash slot | Moved under the ingredients, two to a line |
| Alignment | Key binding rows were 2 px apart, and volume was only a number | 44 px rows on a 48 px pitch, and volume bars |
| Alignment | The boss bar sat over the top door | Moved under the wall, with a name |
| Alignment | Corner HUD stayed on the artboard on wide and tall windows | Anchored to the window corners |
| Feedback | No hover, pressed or disabled state | All three, see States |
| Feedback | Screens swapped in one frame | Fade and slide, conversations rise from below |
| Feedback | Lost health, a returning spell and a new ingredient changed without notice | Trailing health strip, pops, low health pulse |
| Atlas | Icons and portraits only | Frames, bars, keycap, gem and two backdrops added |
| Fonts | No outline, so text on the room had no edge | Outline added to both |

`game.script` and the messages between it and the interface (`state`, `menu_input`, `menu_action`, `banner`, `combat_text`, `name_text`) are unchanged.
