# Architecture

## Layers

```
 ui/ audio/ player_animator     presentation    shows state, never decides rules
 core/ player/                  play            connects input, body, world and time
 world/ survival/ inventory/    simulation      rules and state, usable without a screen
 gathering/ crafting/ stations/
 building/ wildlife/ hunting/
 map/ places/ progress/
 persistence/                   storage         turns state into files and back
 platform/                      device          input table, settings, graphics levels, updates
 data/*.tres                    definitions     every item, resource and number
```

Dependencies point downwards. Lower layers report through signals and never look for the interface. For example,
`SurvivalState` emits `died`; the HUD, sound and menus listen.

Five autoloads exist. `Sounds` plays sounds from pooled players, `Settings` holds player preferences, `Comfort` lays help for the eyes over every screen,
`Session` knows which game is being played and is the only place that starts, loads or leaves one, and `Updates` looks for a
newer version while the game runs. The main menu starts it, so tests and tools never go online.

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
| `TreeSteps` | Which of its models each tree needs from where the eyes are |
| `Clouds`, `CloudShadow` | Where clouds are, for sky, sun and land; their shadows |
| `WaterLights` | Tells the water which flames to mirror |
| `Daylight`, `RoomLight`, `WallFilling` | Light in rooms: worked out, shown, and kept out of the joints of walls |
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
| `RoofForm`, `RoofPlan` | One piece of roof as a number that says from which sides it rises; the roof of a whole house worked out from its walls. `RoofSurvey` keeps the plans until the house changes |
| `PlayerBuilder`, `Removal` | Building with a mallet in the hand; taking away again what the player made, furniture as well |
| `Barrier` | An outline that stops only people, so that nobody climbs a chest or a fire |
| `Sleeper` | Lets a night pass quickly, with needs running on |
| `SpeciesDefinition` | What an animal is, does, eats and gives, from `data/species/` |
| `Habitat`, `Population` | How many of each kind a square of the island can feed, and how many live there, day by day |
| `Wildlife`, `Herd` | Turns numbers near the player into herds with bodies, and back |
| `Animal`, `AnimalMind` | One body; which state follows from what it knows, as a pure function |
| `Presence`, `PlayerPresence` | The player as animals notice them |
| `Footing` | Where a body may step, between trees, walls and water |
| `TrailField` | Tracks and blood, drawn in one batch |
| `Raft`, `PlayerSailor`, `Ledge` | A raft on the water; paddling it; pulling oneself up out of the water |
| `PlayerWeapons`, `MissileField`, `PlayerAngler`, `TrapKeeper` | Aiming and striking; arrows in flight; the rod; traps |
| `ExploredLand`, `MapMarkers` | What the player has seen, as bits, and what they marked |
| `MapSurvey` | Measures the whole land once in the background and keeps it in `user://maps` |
| `RouteFinder`, `Traveller` | The easiest known way, and walking it quickly at the full price |
| `Atlas` | Holds these together for the game, the save and the screens |
| `MapView`, `MapPanel`, `CompassBar`, `WayPin` | The sheet, the screen around it, the strip at the top and the sign in the world |
| `GroundCover` | Where grass and plants must give way |
| `PlaceDefinition`, `PlacePiece`, `PlaceFind`, `LootTable` | What a kind of place looks like, where it may lie and what it holds, from `data/places/` |
| `PlacePlan`, `WayFinder`, `Place` | Where the places of an island lie, purely from the seed, and whether one can walk there |
| `CaveShape` | A cave as a grid of floor and roof heights, made together with its model |
| `PlaceField`, `PlaceView` | Shows places near the player, makes them solid, answers what can be found |
| `Discoveries`, `JournalPage` | What was found, searched and read |
| `Skills`, `Practice`, `Knowledge` | Points and levels; what counts as practice; which recipes are known and why |
| `JournalPanel`, `NoticeCard` | The journal, and the card that says what is new, one thing after the other |
| `Equipment` | What is worn, with its warmth and carrying help |
| `Climate` | Air temperature from place and hour, and what it feels like |
| `ScreenCentre` | Centres a screen and makes it fit the window |
| `InputActions`, `KeysPage` | Every action with its usual and its own keys; where they are changed. Sentences name keys as `{sprint}` and are filled in when shown |
| `PlayerInput` | What the player wants, whatever the device. Also turns one press into holding. Tests fill in the same fields |
| `TouchControls`, `TouchArranger` | Stick, view and buttons for fingers, which press the same actions as keys; moving the buttons about |
| `GraphicsQuality`, `SmoothKeeper` | What each level means for plants, view, shadows and effects; fewer pixels while the device cannot keep up |
| `Difficulty`, `DifficultyPanel` | Ten dials that multiply numbers of the rules; a changed copy, never the file |
| `Music` | Which piece fits, when it plays and when it stays silent |
| `Ambience` | Nature around the listener, and how rooms and caves change it |
| `CaptionList`, `Comfort`, `WildTheme` | Sounds in words; colours; sizes and contrast of text |
| `Earthwork`, `LandShaper` | Which points of the land were dug, how high and how long ago; making the land anew there |
| `Levelling`, `PlayerDigger`, `DigPreview` | What one stroke of the spade would change and why not; the spade in the hand; the ground as it will be |
| `BridgePlanner` | From which edge to which other edge or piece of ground a bridge leads, and why not |
| `FootPlant` | Puts the feet of the finished pose onto slopes and stairs |
| `GameUpdate`: `SourceUpdate`, `DownloadUpdate` | The two ways of getting a new version ready: a push through Git, a release from GitHub |
| `PackPieces` | A game file as a list of pieces with checksums, so that an update only downloads the missing ones |
| `Updates`, `UpdateCard` | When to look and how to restart; what the player sees |
| `SaveStore`, `SaveCodec`, `SaveMigrator`, `GameSnapshot` | Files, format, versions, and what is saved |

## Crafting and stations

Ingredients leave the backpack when a job is added, and the job remembers what was really paid. Cancelling returns
that, even if the recipe has changed since. A finished job that finds no room waits; nothing is dropped or lost.
A job whose recipe no longer exists is refunded when the save is opened.

`CraftingPlan` works out everything a recipe takes, parts of parts included, against what is in the backpack and not yet promised to other
jobs (`CraftingQueue.reserved`). A plan becomes jobs in order; those whose parts are still being made are *owed* and paid when their turn
comes. Stopping a part also removes what only waited for it. `ItemSources` reads from the data of plants, animals, crops and recipes where a
thing comes from, so new ones explain themselves.

`WorldClock` keeps two times. The clock moves sun, seasons, weather and fires; a day of it takes two real hours. Lived time (`lived_minutes`,
`hour_lived`) is what bodies, plants, animals and work go by, one minute per second awake. Sleep and jumps move both alike.

What a body goes through is plain state: `SurvivalState` holds the needs, taint, illness, what was eaten and a list of `Injury`, and
`SurvivalRules` the numbers per difficulty. `Larder` lets food age wherever it lies, by lived time and by the temperature of the place (`Spoiling`).
A stack carries its staleness through every exchange, and one that spoils is replaced in its place by what its definition names.
`counts_as` in an item lets it stand in for another in recipes, so clean water serves wherever water does, and the plainer one is used first.

Big things are not jobs of the queue. `PlayerSites` looks for a place with the same `StationSpot` as everything that is set up, `StationField.begin` lays down a `BuildSite` with what was paid, and work on it
adds minutes to its progress until `StationField.complete` puts the station there. The time comes from the same recipe and skill as before. Sites are saved among the stations, with recipe, progress and payment.

Work by hand goes on only while the player can work: not while swimming, chopping or eating. Stations follow the world's
clock instead, however far it jumps, so a fire burns down and food gets done while the player is far away. A fire
keeps a list of the real pieces laid on it, so taking it apart gives back only what has not burnt.

Warmth is worked out in one place. `Game` adds air, clothes, wetness and fires into one felt temperature and hands
it to `SurvivalState`. Shelter is part of that sum already; weather will only have to change it.

## What is solid

| Layer | Holds | Stops |
| --- | --- | --- |
| 1 Terrain | Ground, floors of caves | Everything |
| 2 Scenery | Trees, rocks, buildings, furniture, places | Everything |
| 3 Player | The survivor | |
| 4 Barrier | A high, steep outline around furniture and chests | Only the survivor |

What is solid is meant to be what one sees: `test_outlines` compares every model with its outline, and `test_solid` walks against walls, furniture and fences from all
sides. Animals have no physics. They keep away by numbers (`Footing`) from walls, furniture, trees and the survivor, and whoever is pushed by one steps aside.

## Building

A building is a set of parts on its own grid, without scenes or physics. Support is a distance: ground is 0, each part
adds its own, and what is farther than its reach falls. Placing or removing a part updates only what depends on it, so
asking what would fall is cheap enough to do before it happens. Each part remembers what was paid for it.

`BuildingField` draws a building within 320 m of the player, in batches per model, and gives it colliders within 60 m.
A roof is not planned piece by piece. `RoofPlan` takes the cells inside the outer walls and gives each its distance from the eaves in the chosen style; the four sides and
four corners of a cell then name its shape in `RoofForm`, 14 of them apart from turns, each with a model from `build_building.py`. Every piece remembers its style, so the plan can go on from what stands.

Weather works on buildings in `Weathering`, one whole hour of the clock after the other. What stands open to the sky follows from the parts alone and is kept until something is built. The slow loss of all hours is summed up,
storms are gone through one by one, each part with dice made from the seed, the hour and its place. So sleeping, travelling, being away and loading come to the same as waiting. The rules are in `Wear`, without scenes. A part keeps one number,
`PlacedPart.sound`. `Building.worn` tells who has to look again: the view for every step of 4 %, shelter, fires and light only when a part does noticeably less. `PlayerMender` is the mallet for it.
What is seen comes from `shaders/wear.gdshaderinc`: every board, shingle and slab has a number in its second picture coordinates, and pieces whose number is up are left out. `Storms` shows lightning and tells the player.

Shelter is found by walking the grid from the player's cell until walls close it in. Chests, benches, racks and beds
are ordinary stations: a chest is a station with storage, a bed one with comfort.

Indoors the picture is brightened and the light from the sky reduced (`DayNight.indoors`), as eyes would do. `Daylight` works out how much of the sky each spot of a storey sees through windows, doors
and gaps, and how far that creeps around corners; `RoomLight` lays it over the picture of the house, fades it when a door opens, and adds the glow of fires.

## Animals

Two levels, one truth. `Population` counts every kind per 512 m square of the island and moves these numbers once a day. Near the
player, `Wildlife` takes herds out of the numbers and gives them bodies; out of sight they go back. A herd's place follows
from the seed, the square and the day, so the same herd stands there again. A death takes one from the number.

An animal thinks a few times per second: `Presence` says how strongly it notices the player, `AnimalMind.next` turns these facts into a state, and the body carries it
out between trees, walls and water by asking `Footing`, without the physics engine. Steering is spread over frames.

An attack is a plan of its own, `Assault`: near, circle, warn, rush, rest, reel. It only sees numbers (how far, how far to the side, who has the turn), so it is tested without a world. The herd says whose turn it is
(`Herd.may_begin`). A blow that lands becomes a `Bite`. `Wildlife.person_bitten` hands it round, `PlayerGuard.meet` writes into it what became of it, and the animal goes by that.

### Animals of one's own

`Livestock` holds a `KeptAnimal` for each animal that knows the player: trust, food, water, what it is about to give. That record is the animal. A body (`Animal`, with `kept` set) is only lent to it
while the player is near, and `KeptAnimal.live` moves it on by hours, wherever it is. `WorldClock.hour_lived` tells when, so sleep, journeys and cheats need no code of their own. `Wildlife.hand_over` takes a wild animal out of
its herd and out of `Population`; `let_loose` gives it back.

`Pasture` finds out whether a piece of land is closed: it spreads over cells of 1.2 m until it meets fences, walls and water, a few cells per frame, and is thrown away when something near it is built or a gate moves.
It asks the same question as walking animals do (`Building.stops`), so what holds in numbers also holds bodies.

`PlayerRider` says where to and how fast. The horse goes with its own legs and its own care (`AnimalMind.State.RIDDEN`), and only after it has moved is the player put into the saddle.

## Map

The drawing is data and a shader: `MapSurvey` measures height, water and country at 1024 × 1024 points on worker threads and writes them to
disk by seed and generator; `map.gdshader` draws coast, relief, contour lines and trees from them at any scale, and leaves blank what
`ExploredLand` does not know. The same pass gives the effort of crossing each 32 m square, on which `RouteFinder` looks for ways.

A journey is like sleep: the clock runs fast, `SurvivalState` is charged for walking, and climate and hunters look at the place on
the way. The body stays where it was and is set down at the end, once the land there is solid.

## Places and caves

`PlacePlan` is made once per island on a worker thread, in about 0.7 s, after the land and without changing it. It tries one spot in every 76 m square. A kind of place says what
ground it needs: level, a hillside, a beach or a summit. Then distance, dry ground and the way from the start are checked. Nothing of this is saved.

A cave is a model with a hole in the land before it. The land is still a height map, so three things work together: the ground shader leaves the mouth open, the terrain's collision
does the same, and everything that asks for the ground under a point (`GameWorld.ground_under`) asks `PlacePlan.cave_at` first. Model and height grid come from the
same script, `tools/assets/build_caves.py`, and a test walks to every spot of every cave.

Pages belong to kinds of places, not to one place. Whoever reads gets the next page of that kind, so the order of the story never depends on the order of
travel. `Knowledge` opens a recipe through a page or a skill level, and tests check that both ways exist for each.

Places were added to islands where people had already built. `Discoveries.make_room` closes those that would stand within 26 m of something built, once, when an older save is
opened, and the save keeps the list. Resources with a `placement_order` from `ResourceDefinition.LATE` on stay away from those spots too. All earlier resources keep their ids, because
later ones are placed after them.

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
| 19 | Clothes hang on the bones of the survivor's model (files of their own since 1.9.0, see 114) | They bend with the body without extra skeletons | Each new garment needs the character script |
| 20 | Building parts on a grid per building, support as a sum | Exact, testable without a scene, the same on every computer. Physics would let houses wobble | No free placing or slanted walls |
| 21 | Taking down gives everything back | Trying things out should cost only time | Material is never lost, so balance must come from gathering |
| 22 | Chests, beds and benches are stations | Placing, saving, packing up and reach exist once | `StationDefinition` has fields many stations leave empty |
| 23 | A Git clone is updated through the player's own Git, into a side folder first | It gets every push, and a broken one never reaches the running game | A second copy of the project on disk |
| 24 | Animals are numbers far away and bodies nearby | The whole island lives for the price of 36 bodies | An animal out of sight is not followed as an individual |
| 25 | Animals move without the physics engine | 30 of them cost under a millisecond | They need their own rules for walls and trunks |
| 26 | The map is measured once and drawn by a shader | Sharp at every scale, small on disk, nothing to keep in step by hand | Some seconds of background work for a new world |
| 27 | Travelling charges the full price of the walk | Distance keeps its meaning; markers save the player's time, not the survivor's | It cannot be used to escape |
| 28 | A downloaded game replaces its game file, not its program | One file, whole or not at all, on every system. Released Godot programs refuse to start another file | A new Godot version needs a fresh download |
| 29 | GitHub publishes, not a person | Only what passed every test on a clean machine goes out, and no key to the repository lies anywhere else | Depends on GitHub |
| 30 | Two times: a slow clock and a faster life | The owner wants a two-hour day; hunger, growth and work at that pace would stand still | Every new thing has to choose one of them |
| 31 | House parts are taken apart by their mesh, not modelled in pieces | Every part, also future ones, gets the animation for free | Some milliseconds once per model, when it is chosen |
| 32 | Food ages in steps for all stores at once, by lived time | Nothing has to be loaded or looked at to spoil correctly, and a long absence costs the same as a short one | Freshness is one number per stack |
| 33 | Tainted water adds up in the body instead of a throw of dice | The player can learn it and plan with it, and a test can prove it | Less surprise |
| 34 | Caves are models set into hillsides, with their own floor grid | One walks in without loading; the height map can stay (see 5) | Caves need gentle hills and cannot be dug |
| 35 | Places follow from the seed; only what was done there is saved | Small saves, the same island for the same seed | Changing the plan moves places in existing worlds |
| 36 | Pages are given out in order, by kind of place | No page can be missed and the story keeps its order | Two camps cannot have different pages of their own |
| 37 | Every recipe to learn has a page and a skill level | Nobody is forced to explore or to grind | Some pages teach what is known already |
| 38 | What an old game built wins over new places | Nobody finds a ruin in the living room | Those worlds have a few places less |
| 39 | A taken key swaps places instead of being refused | Nobody has to free a key first, and no action can lose its last one | A swap may surprise, so the page says what happened |
| 40 | One press becomes holding in `PlayerInput`, not in the actions | Chopping, aiming and drinking know nothing about it | It has to know whether there is more work |
| 41 | Help with colours is a filter over the picture | It reaches berries, maps and signs alike | It costs one full-screen step, only while switched on |
| 42 | Music is computed by a script and packed as Ogg | Original, repeatable, and small enough for the repository: 6 MB for ten pieces | It sounds like a small, plain ensemble |
| 43 | Dials multiply a level instead of replacing its numbers | A better balance later reaches worlds with own dials too | The same dial means different numbers per level |
| 44 | Fingers press the same input actions as keys | Nothing in the game had to learn about fingers, and every later action works at once | Two thumbs have to share about a dozen buttons, so some show only when they are of use |
| 45 | Quality has four parts that can be set apart from the whole | A phone may need few shadows but has room for grass | More settings |
| 46 | The picture gets coarser before it gets slow | One rule helps on every device, without a list of phones | A soft picture on slow ones; can be switched off |
| 47 | Updates compare pieces of 64 KB instead of making patches between versions | Any version can become the newest one, and a release needs one small list, not a patch for each older version | A changed file costs at least one piece |
| 48 | On Android the game only tells that a new version is out | Android allows no more without rights that a game should not ask for | One tap more for the player |
| 49 | A light on a wall is a station with fuel, not a building part | Fire, warmth, saving, packing up and the hint on the screen work as for a campfire | It has to find its wall again when the wall is taken down |
| 50 | A hearth says it works as a campfire (`works_as`) | Every recipe and every step of the guide that asks for a campfire takes both | Recipes only for hearths would need a kind of their own |
| 51 | The height of a chimney is worked out from the house, not saved | A new roof or floor above changes it at once | It is measured again after every change to the house |
| 52 | A bar is part of the door, and only the inside can move it | No keys to lose, and nobody is locked out by an animal | Whoever leaves the house cannot bar it |
| 53 | Salted food counts as raw food (`counts_as`) | It can be roasted, dried and smoked without a second set of recipes | One recipe cannot ask for fresh meat only |
| 54 | Cheats bend the rules (`Cheats.bend`) after the difficulty, instead of being asked for everywhere | Hunger, cold, wear and the rest need no exceptions of their own | What is not a rule, such as flying, still has to ask |
| 55 | The console is in every build, and tests type the same commands | One way to do things, and it is tested every day | Players can break their own story, if they want to |
| 56 | Every value out of a save goes through `Saved`, which knows only values of the right kind and size | A faulty entry costs that entry, not the game; one place to get right instead of forty | New loading code has to use it; `test_nonsense_saves` finds what does not |
| 57 | Models built here share their pictures in `assets/shared`, named after their contents | The same wood lay in seven models and seven times in graphics memory: 75 pictures and 33 MB less | One more step after building models, `share_pictures.py`; a model alone is no longer complete |
| 58 | A raft is a station that floats (`Raft` extends `Station`) | Launching, its chest, saving, packing up and prompts were there already | `StationField` asks in five places whether something floats |
| 59 | A raft is moved by hand, with a box that must be free and ground that must be deep enough, not by the physics engine | It cannot tip, sink, push people through walls or behave differently at another frame rate | No collisions with weight; waves would have to be drawn, not felt |
| 60 | Whoever paddles is carried by `PlayerSailor` and keeps the mode of somebody on foot | Nothing else had to learn a new mode | Everything that uses the hands asks `can_work()` |
| 61 | What lies on the shores since 1.1.0 is placed last (`placement_order`), and built spots of older saves are kept free | Older worlds get it, and everything else in them stays where it was | A save remembers a few more spots |
| 62 | Dug ground is a height for each point of the one-metre grid that was touched (`Earthwork`), on top of the land that follows from the seed | A save holds only what was dug, and untouched land costs nothing | Nothing finer than a metre, no overhangs |
| 63 | The new shape of a piece of land is worked out beside the game and put in place for all touched tiles at once (`LandShaper`) | No stutter with each stroke, and no gap between two tiles | The ground follows the spade a moment later; tests wait with `finish_digging()` |
| 64 | Whoever needs the ground asks `GameWorld` (`height_at`, `normal_at`, `sample_at`, `surface_at`), never the sampler | Animals, plants, stations and tracks agree about dug ground | The map and the land far away still use the sampler and show the old shape |
| 65 | The spade knows one thing, level ground at the height where one stood | One button, and no way to spoil the land by accident; the preview says what will happen | No slopes or ditches on purpose |
| 66 | Posts are drawn and made solid by the view (`_find_legs`), not saved as parts | A platform is one part to build and take down. Posts are as long as they can ever have to be and end in the ground | Under a platform nobody may dig deeper than its posts reach |
| 67 | A bridge is a part of the house it begins at, with its span as a vector (`PlacedPart.span`) | It can point anywhere, although a house has a grid | The other end does not know of it: take that house down, and the bridge stays |
| 68 | An attack is a plan with steps apart from the animal's mind (`Assault`), and every step can be seen | Whoever loses should know why, and could have done something. The mind only decides whether to attack | Animals are easier to read than real ones |
| 69 | One button blocks with whatever is there: shield, weapon, tool, arms | Nothing to learn twice, and nobody stands there without any answer | No separate use of the right button for other things |
| 70 | A shield is worn on the arm and not held (`WearSlot.ARM`) | The hand stays free for the spear, and older saves need no change because worn things are kept by item | Nobody can carry two weapons at once |
| 71 | The pack takes turns, chosen by who stands best, first behind the back | Several bites at once cannot be answered with one shield | A large pack is hardly more dangerous than a small one, only longer |
| 72 | The left trigger blocks. *Drop* gave up its button on the controller | A guard has to lie under a finger, dropping does not | Players with a controller drop things in the backpack |
| 73 | Whether something is built where it stands is a flag of the station (`StationDefinition.is_built_in_place`); recipe, kit and model stay as they were | One line of data moves a thing from the hands to the ground. Kits and jobs of older saves still work | Thirteen kits remain that no new game ever sees |
| 74 | What is being built is a `BuildSite`, not an unfinished `Station`. Both extend `Standing`, which knows outline, distance and focus | Nothing that asks for stations, fire, beds or chests can find a half-built one | Whoever asks what stands somewhere has to use `StationField.things` |
| 75 | A site remembers what was paid and gives back exactly that. A finished thing gives back its `salvage`, which is all of it except what was fired or burnt | A chest is not lost by moving it, and a later change of a recipe cannot turn into free material | Things that came for nothing are marked as a gift and give nothing back |
| 76 | The place follows the look and not the feet, up to 1.5 m further than the arm reaches, and the feet walk there by themselves | Whoever looks from behind sees the outline where they look | The survivor takes a few steps without a key |
| 77 | The same shader sets the pieces for every thing: each gets a window of the work, from the ground up, and large ones are laid up in courses | No thing needs an animation of its own, and none pops up at once | It cannot show how a joint is really made |
| 78 | A workbench is needed within 14 m, and not at all for a well | A well belongs where water is wanted. A chest should stand in the house and not beside the bench | |
| 79 | An animal of the player's own is a record that borrows a body, not a body that is saved | It lives on far away, asleep and on journeys with the same few lines, and nothing can get lost with a body | Far away it stands still on the map |
| 80 | Neglect sends an animal back to the wild and never kills it | Somebody who plays twice a week should not come home to dead animals | Less is at stake |
| 81 | Whether a pen is closed is found out from the ground and what is built, not declared by a sign or a special block | Any fence, wall, shore or cliff may be part of it, and houses are stables | It takes a moment of computing after building, so it is spread over frames |
| 82 | Trust grows only from food in the hand, at most once in a minute and a half | It cannot happen by accident, and one spends time with the animal | |
| 83 | The horse steers itself round obstacles; the player only gives a direction | Trees stand close here, and a horse would not run into one | One cannot force it over an edge |
| 84 | Reins are drawn between the halter and the hands in every frame | They have to meet two bodies that move on their own | |
| 85 | The young are worked out from seed, season and place in the herd, not saved | A herd that goes out of sight comes back with the same ones | All are born and grown at about the same time |
| 86 | Which fish bites is drawn among all kinds that live there, by their numbers | A lake full of perch gives perch, and a pike stays something special | |
| 87 | The outer islands are raised after everything on the main island is settled | No tree, place or river of a world that is played already moves | They lie only where open sea is left |
| 88 | Thickness of ice is a number for each warmth of the land, kept with the snow, and what takes away from it (current, depth) is worked out where one asks | The whole island freezes and thaws without storing a map, in sleep and on journeys too | Ice is as thick as its place says, never different by chance |
| 89 | Only the ice around the player is solid, as a flat grid that is rebuilt while walking | Physics for a whole lake would cost much for nothing | Whatever else walks on ice asks for its height instead |
| 90 | Sums about ice stand twice, in `ice.gd` and in the water shader, and a comment in each names the other | What one sees has to be what carries | Both must be changed together |
| 91 | Under water is a veil over the whole picture that reads the depth of what is behind it | It works on every quality level, also on phones, and costs one full-screen pass only while diving | Things that are see-through get the fog of what is behind them |
| 92 | Diving is a part of swimming with its own script, not another way of moving | Saves, animals and tools that know swimming need no change | |
| 93 | Ships and the camp on the island are chosen after all other places, and kinds of places carry the version of saves that knows them first (`since`) | Older worlds get them without losing a place they have, and nothing appears where somebody has built | |
| 94 | A net is a trap that holds more than one catch | Saving, warning, hauling and the hours far away were there already | |
| 95 | Trees have up to three models, and the shader decides for each tree and each grain of the picture which one shows | Nothing pops, and no tree has to be drawn see-through. `TreeSteps` only leaves out what cannot be seen anyway | The sums stand twice, in `tree_steps.gd` and `step.gdshaderinc`; a test compares them |
| 96 | Twigs are models with single needles, drawn by a script, and the simpler models are photographs of the same boughs | Near and far look the same, because one is made from the other | Rebuilding takes a while, and only firs have it |
| 97 | Rock is laid on from the nearest of eight directions, by world place, in patches that are turned and shifted | No slope stretches it, and no pattern repeats on a high wall | Two readings of the picture where directions meet |
| 98 | `Clouds` reads the same noise as the sky | The cloud one sees before the sun is the one whose shadow one stands in | The noise is kept a second time, 256 KB |
| 99 | Shadows of clouds and light in rooms are sheets that multiply the finished picture by what its depth says | They work with every material and in both ways of drawing, and cost one pass each | Glass and flames get the light of what is behind them. Phones can only darken (`multiplied.gdshaderinc`) |
| 100 | Under a cloud, the sun itself shows two thirds of the shade and the sheet the rest | A weak sun softens shadows close by, and sunny land far off need not be brightened much | |
| 101 | Water does not mirror the scene, but reckons a glint for the moon and up to eight flames from its own waves | No second drawing of the world | Shores and houses are not mirrored |
| 102 | Light in a room is spread over a grid from every opening, on another thread, and only when something changed | Opening a door costs nothing while it swings, and the light follows within half a second | Furniture throws no shade in it |
| 103 | Walls get a sheet of dark wood inside and a box that only throws shadows | Planks are single models that touch, and daylight shone through every joint | Two more draw calls for each house |

| 104 | Houses wear by hours of the clock with dice from seed, hour and place, and never by frames | The same result asleep, away, travelling and after loading; it can be tested by adding hours | Weather that is only near a house does not exist |
| 105 | A worn out part works badly, and never falls | Nobody comes home to a heap, and mending is a choice | Less drama |
| 106 | Wear is one number for each part, drawn by a shader that leaves out numbered boards | No extra models, no extra draw calls, no memory for each state | Doors and shutters, which are single models, show none |
| 107 | Mending costs 0.6 of what is lost, and taking down gives back so much less | Otherwise a new roof would be free for whoever takes down the old one | |
| 108 | A steep roof is the same roof with a rise of two steps | Every outline, shelter, rain and light work without a second set of rules | Flat and steep roofs do not join |
| 109 | Lightning in trees happens only near the player, lightning in roofs by the clock | A tree that falls unseen means nothing; a house is looked after wherever the player is | |
| 110 | A tool gives every face of a model some width in its picture | Faces that showed a single line had no direction for their bumps, and phones drew them white | One more step after building models |
| 111 | Android packages are made from a copy of Godot's template whose manifest names the mobile network, touch screen and colour mode as well | Android reopens the window for every change that is not named, and a game of Godot ends then | One value of the template is changed before each export |
| 112 | A wall or post under the lower edge of a roof is told by its instance data where to end, and the part shader presses what is higher down to there | Thick walls stood out through thin roofs, and a second model of every wall would cost memory | Only the drawing changes; the collider keeps its height, hidden under the roof |
| 113 | Models of house parts are imported without shadow meshes | The engine cannot use them for materials that discard pixels, and they took 7 MB | Set in the import settings of each file in `assets/building`; a new file there needs the same |
| 114 | Two bodies with one skeleton. Hair, beards, clothes and skins are files of their own, put on when needed | Any mix works, and only what is seen takes memory: less than the one body with everything in it did | A new garment is built once for each body |
| 115 | Faces and moods are shapes of the head, mixed by weight | Six faces and blinking cost no extra models | Hair and beards carry the same shapes |
| 116 | Looks are part of the player in a save, not a setting | Each world has its own person | Save version 17 |
| 117 | Clothes count hours of being worn and end as rags instead of vanishing | Nobody should freeze to death because a jacket disappeared in the night | A shield still breaks, like a tool |
| 118 | Wear of clothes is drawn by one shader over the garment's own picture | No second set of pictures; new clothes keep their plain material | Cords and bones only get dull |
| 119 | Hands are led to their goal by a last step after the recording (`HandTouch`): back leans, knees bend, the arm is solved | One recording serves every height and distance | Beyond an arm, a lean and a lunge the hand only points there |
| 120 | Before an action the feet go to where the hands can reach, and the action waits | A longer arm cannot replace two steps | Picking something up takes up to 0.8 s longer from far away |
| 121 | A door waits for the hand that comes to it | Otherwise it would open by itself | |
| 122 | Voices are recordings under CC0, cut by a script | A computer's groan sounds like a computer | The only sounds that are not made by scripts |
| 123 | Hair is grown by a script (`grow.py`) as narrow strips along the paths of its strands, all with one picture of hairs. The game gives the colour | Ready-made hair looked like caps, and one picture serves every style, beard and brow | Up to 20,000 triangles for a head of hair, and one more megabyte of download for each |
| 124 | Skin, eyes and hair have shaders of their own with their own light | Skin without light in it looks like clay, and hair shines across its strands and not like a surface | Each has to be looked at on the renderer for phones too |
| 125 | Stubble and a shaved head are shades of the skin, not whiskers | Single short whiskers fall apart into dots from a few metres away | |

## Adding things

- **An item:** a new `ItemDefinition` in `data/items/`. It is found automatically.
- **A recipe:** a new `RecipeDefinition` in `data/recipes/`. A test fails if it cannot be reached from the start.
- **A station:** a new `StationDefinition` in `data/stations/`, and an item whose `places` points to it.
- **A building part:** a new `BuildingPart` in `data/building/`, its model in `tools/assets/build_building.py`, `build_roofs.py` or `build_openings.py`. `lasts_days` and `holds` say how it stands the weather.
- **A resource:** a new `ResourceDefinition` in `data/resources/` with models, density, work and yields.
- **Clothes:** an item with `wear_slot`, `max_durability` in hours and `mends_with`; its model for both bodies in `tools/assets/build_character.py`, or a `worn_visual` for what only hangs on the body.
- **Hair:** a method of `Head` in `tools/assets/grow.py` that grows it, its name in `HAIR` in `tools/assets/build_character.py` and in `Looks`. `build_character.py man hair:NAME` builds only that one. A beard is a row in `beard()` there.
- **An animal:** a new `SpeciesDefinition` in `data/species/`, its model in `tools/assets/build_animals.py`. With `likes`, `feedings` and `products` it can be kept, with a `seat` ridden.
- **A biome:** a new `BiomeDefinition` in `data/biomes/`. After a release this needs a new generator version.
- **A place:** a new `PlaceDefinition` in `data/places/`, its models in `tools/assets/build_places.py`. After a release this moves places in existing worlds.
- **A page:** a new `JournalPage` in `data/pages/`. Its `order` puts it into the story.
- **A skill:** a new `SkillDefinition` in `data/skills/`, and a line in `Practice` that lets it grow.
- **A cheat:** a line in `Cheats.LASTING` and in `CheatConsole.ROWS` when it lasts, or in `CheatCommands.COMMANDS` when it happens once.
- **A difficulty:** a new `SurvivalRules` in `data/rules/`, and its id in `Session.rule_ids()`.

`unit/test_project` and `unit/test_harvest_rules` check every definition.

## Code standards

Static types everywhere. One job per script. Definitions are resources, running state is plain objects. Names say
what a thing is; comments say why. Fixed numbers have a name. Nothing in `scripts/` depends on `tests/`.
