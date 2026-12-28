# Known limitations of version 0.4.0

## Not proven yet

- Frame rate on a real graphics card, on any platform.
- Windows and macOS builds have been exported but never started. Android has not been exported.
- Real controllers and high refresh rate screens.
- Nobody has listened to the sounds or their balance; the development machine has no speakers.
- No person has played it yet. Feel, pace and difficulty need real play.

## Game

- One island per world, about 7 km across. No ruins, camps or caves yet, so exploring brings landscapes only.
- The sea holds nothing yet.
- Games begun in version 0.1.0 stay in their old 512 m valley. They do not move to an island.
- Cooked food is always the same quality and never burns.
- Meat comes only from the starting pack until there is hunting, so the stew cannot be made again after that.
- Known recipes are all open from the start. Learning them comes with milestone 7.
- No injuries, nutrition or spoilage yet. Lake water is always safe, so hot water only warms and quenches better.
- Fires cannot spread, and rain does not exist yet to put them out. A fire on a timber floor does no harm.
- Clothes do not wear out. There are three pieces: hat, cape and pack basket.
- Felled trees never grow back.
- No animals, weather or seasons yet. Birds and crickets are only heard.
- One character appearance.

- Buildings never wear out, and nothing attacks them.
- Buildings follow one grid each. Two buildings cannot be joined, and there are no curved or slanted walls.
- A foundation lifts its floor at most 1.8 m above falling ground. On steeper slopes nothing can be built.
- Shelter is one number for a room. A single hole matters little, and draughts have no direction.

## Look and sound

- Asleep, the screen goes dark and the survivor is not seen lying down.
- Building uses the movement of chopping, and no hammer blows are seen on the part itself.
- Smoke passes through roofs. There are no chimneys or hearths yet.
- Light in a room is an estimate. In software drawing, thin lines of daylight show at some wall joints.

- Standing, walking, running and sprinting are recorded from people. Chopping, breaking stone, gathering, eating, jumping,
  swimming and falling are still made by hand and look plainer. Feet do not adapt to slopes yet.
- Water has only an even, faint sheen at night. It does not mirror stars, moon or fires.
- There is no crafting movement: the hands stay still while something is being made.
- Bowls are eaten from without a spoon or a visible change of what is inside.
- Rivers narrower than about 16 m cannot be seen from afar. They appear when the land around them loads.
- Steep rock stretches its surface picture a little.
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
- Changing the island generator or a biome changes existing worlds. After a release that needs a new generator
  version (`LandGenerators`).
- Replacing a save file has not been tested on Windows, where it may work differently. Backups protect
  against a loss there.
