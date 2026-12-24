# Quintessence — The Fifth Element

Open `game.project` in Defold and choose **Project → Build**. Begin the Descent opens the wizard name field and primary element choice, followed by the conversation with Valerie in the Lantern Hall. In the Lantern Hall, approach the altar to edit your spells or use the north door to start the run. Training Arena on the title screen opens a practice room with the same altar.

Move with WASD, aim with the mouse, hold the left button to fire, use Q/R for spells, Space to dash and E to interact. Escape pauses the run. Settings lets you rebind gameplay controls and adjust master, music and effects volume. On Android, drag on the left to move and hold on the right to aim and fire. Tap the spell slots, Dash, Use or Pause to activate them.

Clear twelve rooms, choose rewards and use the cauldron when you have ingredients. The last four hold tougher enemies. Defeat the guardian in the sanctum beyond them, hear it out, open the chest and leave through the north door to complete the story.

## Building a bundle

In Defold choose **Project → Bundle** and select your platform. With Bob, run the following from the repository root, replacing the platform and output path as needed.

```sh
bob --platform arm64-macos --variant release --archive --bundle-output /tmp/quintessence build bundle
```

Other targets include `x86_64-linux`, `x86_64-win32`, `wasm-web` and `arm64-android`. For a single-architecture bundle pass the same value to `--architectures`. For Android distribution configure your release keystore and signing credentials in the bundle dialog.

## Checking progression

Run the regression with a matching Bob executable and desktop dmengine. It builds a temporary copy, runs the project's mechanics checks, loads practice, tests pause and the altar, advances every campaign encounter, claims the chest, exits, dies and starts again. It accelerates time and defeats enemies automatically.

```sh
python3 tools/smoke.py --bob /absolute/path/to/bob --engine /absolute/path/to/dmengine --platform arm64-macos
```

For a playtest, enter a name with the target platform's keyboard, choose an element, move and cast together in practice, and resize the window while aiming. Check touch input and the soft keyboard on physical Android hardware before distributing the mobile build. The camera slides from room to room as you walk through a door, and leans toward the player without losing sight of a door. The room fills the screen and the HUD sits on the corner walls, clear of the doors. Each compound uses its own archived spell animations, and a banner names every reaction, combo and infusion. The interface follows [the design system](design-system/MASTER.md): its template nodes are in `main/hud.gui`, its colours and timings in `src/view/theme.lua`, and `python3 tools/build_ui_skin.py` redraws the frames. Set `reduced_motion = 1` under `[quintessence]` in `game.project` to turn the interface animations off. See [asset credits](CREDITS.md) for attribution and outstanding asset licence checks.
