# Known limitations of version 0.4.1

Everything that is limited, missing or unproven today. A number in brackets, such as (6), is the
[milestone](MILESTONES.md) that is meant to change it. Points without a number have no date yet.

## Not proven yet

- Frame rate on a real graphics card, on any platform. The development machine draws in software.
- Windows and macOS builds have been exported but never started. Android has not been exported (9).
- Real controllers, high refresh rate screens and very wide screens.
- Nobody has listened to the sounds or their balance; the development machine has no speakers.
- No person has played it yet. Feel, pace and difficulty need real play.

## World

- One island per world, about 7 km across, with five kinds of country. No ruins, camps or caves yet (7).
- There are no overhangs, arches or natural caves in the land, because the ground is a height map. Caves will be
  separate places (7).
- The sea holds nothing. There are no boats or rafts, so the island cannot be left.
- No weather or seasons (6). Every day is dry and has the same length; temperature follows only place, height and hour.
- No animals, fish or insects (5). Birds and crickets are only heard.
- Felled trees, boulders and loose stones never come back. Bushes, nettles, reeds and fallen branches do, after 3 to 6 days.
- The land cannot be dug, raised or flattened, and nothing can be planted (planting: 6).
- Games begun in version 0.1.0 stay in their old 512 m valley. They do not move to an island.

## Survival

- No injuries, illness, poisoning or spoilage, and no balance between kinds of food (6).
- Fresh water is always safe, so hot water only warms and quenches better. Clean and unsafe water come later (6).
- Sleep is possible only in a bed or on a mat, at night or when tired, and only while not very hungry, thirsty or cold.
- Nothing dangerous comes at night or while asleep, apart from cold, hunger and thirst (5).
- Swimming is on the surface only. There is no diving.
- There is no climbing. Ledges up to 45 cm are stepped onto, higher ones need a jump.
- After death, the only way on is an earlier save or a new game.
- Difficulty is chosen when a game begins, from three levels, and cannot be changed or adjusted in detail later.

## Items, crafting and cooking

- Meat comes only from the starting pack until there is hunting (5), so the stew cannot be made again after that.
- No weapons and no combat (5). Tools cannot be used against anything but trees and boulders.
- Tools break for good. They cannot be repaired.
- Clothes do not wear out. There are three pieces: hat, cape and pack basket. Nothing for hands, legs or feet yet.
- All recipes are open from the start. There are no skills, discoveries or unlocks (7).
- Cooked food is always the same quality and never burns.
- No metal, clay, leather or cloth.
- The backpack always has 32 places. Only the weight that can be carried grows, with the pack basket.
- A torch gives light only in the hand. There are no lamps or torches for walls.

## Building and storage

- Seventeen parts in two materials, timber and stone, with one roof of thatch. Doors, floors, stairs and roofs exist in one kind only.
- Each building has its own grid. Two buildings cannot be joined, and there are no curved or slanted walls.
- A foundation can stand at most 1.8 m above falling ground. On steeper slopes nothing can be built.
- Buildings never wear out, and nothing attacks them.
- Doors have no locks, and windows cannot be closed.
- Shelter is one number for a room. A single hole matters little, and draughts have no direction.
- Only rooms up to 80 cells, about 460 m², count as rooms.
- Fires cannot spread, and a fire on a timber floor does no harm. Smoke passes through roofs; there are no chimneys or hearths.
- Three kinds of workplace: campfire, workbench and drying rack.
- A chest, bench or fire has to be emptied before it can be packed up. Chests cannot be named or searched.

## Look and animation

- One survivor. Looks, body and voice cannot be chosen.
- Standing, walking, running, sprinting and the crouched walk are recorded from people. Chopping, breaking stone,
  gathering, eating, jumping, swimming and falling are made by hand and look plainer (8).
- Building uses the movement of chopping. Crafting has no movement at all.
- Asleep, the screen goes dark and the survivor is not seen lying down.
- Feet do not adapt to slopes or stairs yet (8).
- Bowls are eaten from without a spoon or a visible change of what is inside.
- Close up, fir branches look stylised. Trees change to their simpler model without a blend.
- Rivers narrower than about 16 m cannot be seen from afar. They appear when the land around them loads.
- Steep rock stretches its surface picture a little.
- Clouds drift but cast no shadows. At night, water has only a faint, even sheen and mirrors no stars, moon or fires.
- Light in a room is an estimate. In software drawing, thin lines of daylight show at some wall joints.

## Sound

- No music (8). The settings show no music control, because it would do nothing.
- All sounds are made by the computer; there are no recordings. The survivor has no voice.
- Rooms do not change how things sound: wind and water are as loud inside as outside.

## Controls and interface

- Keys and buttons cannot be changed, and there is no list of controls in the game (8). They are in [CONTROLS.md](CONTROLS.md).
- Touch controls do not exist (9).
- There is no introduction beyond a few hints.
- No map, compass or markers, and no way to write notes (7).
- The camera always looks from behind the survivor. There is no first-person view or photo mode.
- English only.
- No screen reader support, colour options, or choice of toggling instead of holding a button (8).
- No credits screen yet. Godot's licence notice, the font licences and the two motion libraries must be named in one before a
  public release (8).

## Saves

- Five places for games, with three backups each. Saves stay on the computer; there is no cloud copy.
- The game saves itself every five minutes and on waking, but never while swimming, falling or asleep. Saving by hand has no such check
  for swimming and falling.
- Replacing a save file has not been tested on Windows, where it may work differently. Backups protect
  against a loss there.
- Saves from a newer version of the game do not open in an older one.
- Changing the island generator or a biome changes existing worlds. After a release that needs a new generator
  version (`LandGenerators`).

## Release and technical

- The Windows build is not signed and the macOS build is not notarised by Apple. Both systems will warn before opening them (9).
- There is no installer or store page (9).
- Only a game run from its Git clone updates itself. Exported builds cannot: the repository is private, and a key to it must not be in
  the game. They need a public place to download from (9).
- Updating has been tried on Linux only, not on Windows or macOS.
- While an update installs, a second Godot runs without a window. This can cost some smoothness on small computers, and
  needs disk space for a second copy of the project in `.cache/update`.
- An update cannot be undone from the game, only with Git. Saves have their usual backups.
- The repository has no licence file. It is private today; before making it public, the terms for others have to be chosen.
- Tests run on the development machine only, not automatically when code is pushed.
- When a test run quits, the engine reports a few leaked objects. They appear only at exit. The cause has not been
  found.
- Once, the physics engine warned that it had run out of job slots during a test. It has not come back.
- One player, offline. Multiplayer, accounts, purchases, ads and online services are not planned.
