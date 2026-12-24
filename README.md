# Quintessence: The Fifth Element

A top-down **elemental roguelite** made with [Defold](https://defold.com/), featuring pixel art, spell combinations, and dungeon exploration.

Combine elements, experiment with different spell effects, and fight your way through the Dungeon of Lucas. Your goal? Find a cure for your dying wife and make it back alive.

- 🎬 **Trailer:** https://youtu.be/fpe1YKIdLOA
- 🎮 **Rate the game on itch.io:** https://itch.io/jam/mxdgf/rate/5346816

## The Story

Valerie is seriously ill, and ordinary remedies are no longer enough. According to old books and forgotten tales, the ingredients needed to save her can be found somewhere inside the Dungeon of Lucas, a place that has claimed everyone who has entered it.

You play as Valerie's husband, a self-taught wizard with little experience but a reason to keep going. Armed with magic and the determination to save her, you'll explore the dungeon, discover new spell combinations, and face whatever waits inside.

How far will you make it?

## Gameplay

Magic is at the heart of Quintessence. Rather than relying on a fixed set of spells, you can combine elements and experiment with different ways of casting them.

### Elements and Spell Combinations

The game features four basic elements:

- Fire
- Water
- Wind
- Earth

Combining two elements creates a compound spell. There are **10 compound spells** to discover: Ember, Magma, Steam, Inferno, Tide, Gale, Quake, Mist, Mud, and Dust.

Combining an element with itself produces a stronger version of its effect.

### Spell Delivery

Each spell can be cast in five different ways:

- **Bolt** – Send magic directly towards your target.
- **Pool** – Create an area of effect on the ground.
- **Orbit** – Surround yourself with magical effects.
- **Spray** – Spread magic across an area.
- **Nova** – Release magic in an outward burst.

With 10 spells and 5 delivery styles, there are **50 different spell variations** to experiment with.

### Status Effects and Interactions

Spells do more than deal damage. They can inflict burn, slow, stun, root, blind, confuse, push, and pull effects.

Some effects can also interact with each other, creating additional combinations such as Burning Mud and Fire Cyclone.

### Relics

Throughout your run, you can discover four special relics that change how you approach combat:

- Inferno Heart
- Echoing Crystal
- Ancient Catalyst
- Orbital Crown

### Explore the World

There are several areas to discover, each serving a different purpose:

- **Lantern Hall:** Your home and starting point.
- **Training Hall:** A place to practise and get familiar with your spells.
- **The Dungeon:** The main challenge, filled with enemies and dangers.
- **The Archmage's Sanctum:** The final destination.

## Controls

### Desktop

| Key | Action |
|---|---|
| `W A S D` | Move |
| Mouse | Aim |
| `LMB` | Cast basic spell |
| `Q` | Cast spell in slot 1 |
| `R` | Cast spell in slot 2 |
| `E` | Interact |
| `Space` | Dash |

### Mobile (Android)

Move by dragging on the left half of the screen, which works like an analog joystick.

The buttons along the right edge let you cast spells and dash. You can also drag away from a spell button to aim before casting.

## Built With

- **Engine:** Defold 1.14.1
- **Language:** Lua + LuaJIT
- **Art:** Nearest-neighbour pixel art
- **Rendering:** Custom letterboxed renderer
- **Update rate:** 60 Hz

The project uses LuaJIT-compatible Lua without `goto` or Lua 5.2-specific syntax.

## Releases

Versions `v0.1` and `v0.2` include builds for five platforms:

- Windows
- Linux
- macOS (universal, unsigned)
- Android (debug APK)
- HTML5 (WASM)

## Getting Started

The game is available as source code in this repository. If you'd like to explore the project or build it yourself:

1. Install [Defold 1.14.1](https://defold.com/).
2. Clone or download this repository.
3. Open the project folder in Defold.
4. Select **Project → Build**.

For a more detailed explanation of the project and its systems, check out [`docs.md`](docs.md).

### Development Tools

A few scripts are included to help validate the project and test gameplay:

```bash
python tools/validate_rooms.py
```
Validates the room data and level configuration.

```bash
python tools/run_smoke_test.py
```
Runs a headless gameplay simulation to check basic game functionality.

You can also explore the asset pipeline, room structure, and artwork directly in the repository.

## Credits

- **Code and Game Design:** Ashish Saud and Avinash Joshi
- **Art and Third-Party Assets:** Defold asset packs and fonts. See [`CREDITS.md`](CREDITS.md) for individual credits and licenses.
- **Trailer:** https://youtu.be/fpe1YKIdLOA

## Development History

For a record of changes and improvements across versions, see [`CHANGES.md`](CHANGES.md).

## License

The source code is available for browsing, but all rights are reserved.

Third-party assets are distributed under their respective licenses, primarily CC0 and CC BY 3.0. See [`CREDITS.md`](CREDITS.md) for details.
