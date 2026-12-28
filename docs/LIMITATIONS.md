# Known limitations of version 0.1.0

## Not proven yet

- Frame rate on a real graphics card, on any platform.
- Windows and macOS builds have been exported but never started. Android has not been exported.
- Real controllers and high refresh rate screens.
- Nobody has listened to the sounds or their balance; the development machine has no speakers.
- No person has played it yet. Feel, pace and difficulty need real play.

## Game

- The world is one 512 m valley. It is fully loaded, not streamed, and has one biome.
- Only one tool, no crafting. Logs, sticks, stones and fibre can be gathered but have no use yet.
- No sleep, temperature, injuries, nutrition, spoilage or water quality yet. Lake water is always safe.
- Felled trees never grow back.
- No animals, weather, seasons or building yet. Birds and crickets are only heard.
- One character appearance.

## Look and sound

- Animations are generated, not captured. They are clean but plain, and will be replaced in milestone 8.
- Close up, fir branches look stylised. Trees change to their simpler model without a blend.
- Rainless sky: clouds drift but do not cast shadows.
- No music yet. The settings show no music control, because it would do nothing.

## Interface

- Keys cannot be changed in the game yet. There is no list of controls in the game.
- No credits screen yet. Godot's licence notice and the font licences must be shown before a public release.
- English only. No screen reader support or colour options.

## Technical

- When a test run quits, the engine reports a few leaked objects. They appear only at exit. The cause has not been
  found.
- Once, the physics engine warned that it had run out of job slots during a test. It has not come back.
- The world generator has no version number yet. Until it has one, changing it would move trees in existing saves.
- Replacing a save file has not been tested on Windows, where it may work differently. Backups protect
  against a loss there.
