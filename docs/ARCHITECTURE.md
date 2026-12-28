# Architecture

## Layers

```
 ui/ audio/ player_animator     presentation    shows state, never decides rules
 core/ player/                  play            connects input, body, world and time
 world/ survival/ inventory/    simulation      rules and state, usable without a screen
 gathering/ crafting/ stations/
 building/
 persistence/                   storage         turns state into files and back
 platform/                      device          input table, settings, graphics levels, updates
 data/*.tres                    definitions     every item, resource and number
```

Dependencies point downwards. Lower layers report through signals and never look for the interface. For example,
`SurvivalState` emits `died`; the HUD, sound and menus listen.

Four autoloads exist. `Sounds` plays sounds from pooled players, `Settings` holds player preferences,
`Session` knows which game is being played and is the only place that starts, loads or leaves one, and `Updates` looks for a
newer push while the game runs from its Git clone. The main menu starts it, so tests and tools never go online.

## Starting a game

1. `Session.start_new` or `Session.start_saved` changes to `scenes/game.tscn`.
2. `Game` asks `GameWorld` to build the world from the seed and the generator version. The land around the player
   is computed on worker threads and added within a time budget per frame. The rest follows while playing.
3. Saved changes are laid over the generated world, the player is placed, and `ready_to_play` is emitted.

## Main parts

| Part | Job |
| --- | --- |
| `TerrainSampler` | Height, water, cover and life for any point, purely from the seed. Two versions exist |
| `ValleySampler` | Version 1, the 512 m valley of 0.1.0. Frozen: a test compares it with recorded values |
| `IslandSampler`, `IslandPlan` | Version 2. The plan is a 32 m grid with climate, lakes and rivers; the sampler adds detail |
| `LandGenerators` | Which generator versions exist, and which one new games get |
| `BiomeDefinition` | Climate, ground and life of a biome, in `data/biomes/` |
| `TileStreamer` | Loads and unloads square tiles around a point, nearest first, a little per frame |
| `DistantLand` | Coarse land for the whole island and simple trees, beyond the loaded chunks |
| `ResourcePlacer` | Which resource stands where, purely from the seed. Ids are `kind:cell x:cell z` |
| `WorldChanges` | Only what the player changed: harvested, half-chopped, regrowth times |
| `ResourceChunk` | Draws a chunk's resources in batches, gives them colliders near the player |
| `GrassField` | A fixed pool of grass tiles that follows the player |
| `SurvivalState`, `SurvivalRules` | The body as numbers, and the numbers that govern it |
| `Inventory` | All item movement. `exchange` is all or nothing |
| `RecipeBook`, `RecipeDefinition` | Every recipe, from `data/recipes/` |
| `CraftingQueue` | Jobs in order. The same class serves bare hands and stations |
| `StationState`, `Station`, `StationField` | A fire as numbers, its body in the world, and all of them together |
| `BuildingPart` | What a part is, costs and carries, from `data/building/` |
| `Building`, `PlacedPart`, `BuildingGrid` | One building as numbers: what stands where, what holds it, what falls |
| `Shelter` | How well the room around a point is roofed and closed |
| `BuildPlanner`, `BuildPlan` | Where the chosen part would go along the line of sight, and why it does not fit |
| `BuildingField`, `BuildingView`, `BuildPreview` | All buildings in the world, their drawing and colliders, and the preview |
| `PlayerBuilder` | Building and taking down with a mallet in the hand |
| `Sleeper` | Lets a night pass quickly, with needs running on |
| `GroundCover` | Where grass and plants must give way |
| `Equipment` | What is worn, with its warmth and carrying help |
| `Climate` | Air temperature from place and hour, and what it feels like |
| `ScreenCentre` | Centres a screen and makes it fit the window |
| `PlayerInput` | What the player wants, whatever the device. Touch and tests fill in the same fields |
| `SourceUpdate`, `Updates`, `UpdateCard` | Fetching, installing and checking a push; when to look and how to restart; what the player sees |
| `SaveStore`, `SaveCodec`, `SaveMigrator`, `GameSnapshot` | Files, format, versions, and what is saved |

## Crafting and stations

Ingredients leave the backpack when a job is added, and the job remembers what was really paid. Cancelling returns
that, even if the recipe has changed since. A finished job that finds no room waits; nothing is dropped or lost.
A job whose recipe no longer exists is refunded when the save is opened.

Work by hand goes on only while the player can work: not while swimming, chopping or eating. Stations follow the world's
clock instead, however far it jumps, so a fire burns down and food gets done while the player is far away. A fire
keeps a list of the real pieces laid on it, so taking it apart gives back only what has not burnt.

Warmth is worked out in one place. `Game` adds air, clothes, wetness and fires into one felt temperature and hands
it to `SurvivalState`. Shelter is part of that sum already; weather will only have to change it.

## Building

A building is a set of parts on its own grid, without scenes or physics. Support is a distance: ground is 0, each part
adds its own, and what is farther than its reach falls. Placing or removing a part updates only what depends on it, so
asking what would fall is cheap enough to do before it happens. Each part remembers what was paid for it.

`BuildingField` draws a building within 320 m of the player, in batches per model, and gives it colliders within 60 m.
Shelter is found by walking the grid from the player's cell until walls close it in. Chests, benches, racks and beds
are ordinary stations: a chest is a station with storage, a bed one with comfort.

Indoors the picture is brightened and the light from the sky reduced (`DayNight.indoors`), as eyes would do.

## Saves

A save is JSON inside an envelope with a version and a SHA-256 checksum. Writing goes: temporary file, read back and
check, rotate three backups, rename into place. A damaged save is never copied over a good backup. Loading takes
the newest readable copy and tells the player when that was a backup. Saves from a newer version are refused, not
guessed at. The game saves every five minutes, but only when the player stands on the ground.

To change the format: raise `SaveMigrator.CURRENT_VERSION`, add one step that turns the old data into the new, and
add a test with an old save.

## Decisions

| # | Decision | Why | Cost |
| --- | --- | --- | --- |
| 1 | Started from an empty project | No starter project existed in the workspace | None |
| 2 | Forward+ on desktop, Mobile renderer on Android | Best light on desktop, affordable on phones | Two looks to check |
| 3 | Jolt physics, 60 steps per second, with interpolation | Stable character movement and smooth high refresh rates | The world must opt out of interpolation |
| 4 | World as a pure function of the seed | Small saves, threads without locks, testable | Changing the generator changes existing worlds, so each save stores its version |
| 5 | Height map terrain | Fast and simple collision | No overhangs. Caves will be separate scenes |
| 6 | Resources as data, drawn in batches | Thousands of trees for a few hundred draw calls | Single trees are not nodes |
| 7 | Colliders only within 60 m | Physics stays cheap | Far animals cannot rely on tree collision |
| 8 | JSON saves, not Godot resources | Loading a resource can run code; JSON cannot, and it can be migrated | Slightly larger files |
| 9 | Survival uses in-game hours and small steps | The same result at any frame rate and for long absences | None |
| 10 | Assets built by scripts | Traceable licences, can be made again | Python is needed to change them |
| 11 | Skeleton uses Godot's humanoid bone names | Better animation can be added without changing code | None |
| 12 | Docker for all tools | The same result on every machine | Software drawing cannot measure frame rates |
| 13 | Rivers and lakes are planned once on a coarse grid | Water needs to know the whole island to run downhill | About a third of a second when a world opens |
| 14 | Changes in one list for the world, not per chunk | Ids are unique; regrowth works for places that are not loaded | The list is copied for worker threads on each change |
| 15 | The shaders hide distant land inside the loaded circle | No gaps and nothing drawn twice, without rebuilding tiles | One global shader value, `near_ground` |
| 16 | Walking and running from motion capture, legs solved again so feet stay planted | Formulas looked like a robot | Two sources to credit |
| 17 | Ingredients are paid when a job starts | Nothing can be spent twice, and a queue can be saved | Material is locked while a job waits |
| 18 | Stations run on the clock, hands on the player | Fires and pots behave the same near and far | Two ways of advancing one queue class |
| 19 | Clothes are parts of the survivor's model, shown and hidden | They bend with the body without extra skeletons | Each new garment needs the character script |
| 20 | Building parts on a grid per building, support as a sum | Exact, testable without a scene, the same on every computer. Physics would let houses wobble | No free placing or slanted walls |
| 21 | Taking down gives everything back | Trying things out should cost only time | Material is never lost, so balance must come from gathering |
| 22 | Chests, beds and benches are stations | Placing, saving, packing up and reach exist once | `StationDefinition` has fields many stations leave empty |
| 23 | Updates come through the player's own Git, into a side folder first | The repository is private, so no key may be in the game; a broken push never reaches the running game | Only for games run from a clone. A second copy of the project on disk |

## Adding things

- **An item:** a new `ItemDefinition` in `data/items/`. It is found automatically.
- **A recipe:** a new `RecipeDefinition` in `data/recipes/`. A test fails if it cannot be reached from the start.
- **A station:** a new `StationDefinition` in `data/stations/`, and an item whose `places` points to it.
- **A building part:** a new `BuildingPart` in `data/building/`, its model in `tools/assets/build_building.py`.
- **A resource:** a new `ResourceDefinition` in `data/resources/` with models, density, work and yields.
- **A biome:** a new `BiomeDefinition` in `data/biomes/`. After a release this needs a new generator version.
- **A difficulty:** a new `SurvivalRules` in `data/rules/`, and its id in `Session.rule_ids()`.

`unit/test_project` and `unit/test_harvest_rules` check every definition.

## Code standards

Static types everywhere. One job per script. Definitions are resources, running state is plain objects. Names say
what a thing is; comments say why. Fixed numbers have a name. Nothing in `scripts/` depends on `tests/`.
