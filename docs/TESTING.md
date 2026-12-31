# Testing

```
tools/test.sh                          every suite, four at a time, about five minutes
tools/wb test unit                     one kind
tools/wb test integration test_saving  one file
tools/wb test unit '!test_building'     all but one file, or several: '!test_building,test_places'
tools/update_test.sh [menu] [game]     a real update from push to reload, about two minutes for both
tools/download_test.sh build           exports two versions of the game, about half a minute
tools/download_test.sh play            lets the older one update itself to the newer one, by reloading and by quitting
WB_SYSTEM=windows tools/download_test.sh build, then play     the same with the Windows build under Wine
```

Tests need no screen. They run at a fixed 60 frames per second, so results do not depend on the computer's speed.
A test that checks nothing counts as a failure, and so does a script that does not compile.

| Suite | What it proves |
| --- | --- |
| `unit/test_inventory` | Stacking, splitting, moving, weight, durability, ageing, and that exchanges never duplicate or lose items |
| `unit/test_survival` | Needs, interaction between needs, stamina, healing, death, fall damage, taint and illness, injuries and their cures, diet |
| `unit/test_year` | A year of needs on wild food for Settler and Hardened, water from a barrel in every season |
| `unit/test_clock` | Time, days and hour signals |
| `unit/test_world_generation` | Same seed, same world; the old valley unchanged; rivers, lakes, coast, biomes, chunk edges, fair starts |
| `unit/test_animation` | Feet that stand do not slide, clips repeat without a jump, hands stay on the handle, every action has a clip and a moment |
| `unit/test_looks`, `integration/test_survivor` | Every body, face, hair and skin can be shown, damaged looks fall back, version 16 saves; changing looks while playing and after loading; the voice, meals in the hands, clothes that wear and are mended |
| `unit/test_clothes` | Hours of wear in rain, sleep and effort, what thin clothes still do, bites, rags in saves |
| `integration/test_hands` | Centimetres between the hand and what it works on: doors from many sides, plants, every piece of a campfire, a workbench and a kiln |
| `unit/test_controls` | Own keys and buttons: swapping, keeping, never losing one in 400 random changes, damaged settings, keys in sentences |
| `unit/test_difficulty` | Every dial changes its numbers and nothing else, needs switched off, wear, version 8 saves |
| `unit/test_music` | Which piece fits, pauses, danger, sleep, and how rooms sound |
| `unit/test_crafting` | Paying, cancelling, waiting, saving a queue, reachable recipes, fire and fuel, clothes, warmth and wetness |
| `unit/test_building` | Support, what falls, refunds, replacing, shelter, stairs, 900 random steps, saving |
| `unit/test_wear`, `integration/test_weathering` | Pace of every material, dice, windward and leeward, costs of mending without a way around them; 30 days hour by hour and at once; storms, lightning, mending with the key held, rain through a broken roof, gardens behind a fence, the dial, version 15 saves |
| `unit/test_animals` | Senses, moods, who hunts whom, what hits and cutting up give |
| `unit/test_population` | A hundred years without dying out or growing without end, recovery after hunting, the same numbers near and far |
| `unit/test_map` | Seen land, markers, saving both, broken data, ways around water, the survey |
| `unit/test_places` | Ten islands: every kind of place exists, has room, stands dry and can be walked to; enough pages; the same seed gives the same places |
| `unit/test_progress` | Skills, learning, both ways to every recipe, pages and chests that name real things, damaged data |
| `unit/test_harvest_rules` | Tools, work and yields |
| `unit/test_saves` | Interrupted writes, damaged files, backups, migration, saves from newer versions |
| `unit/test_project` | Every script, scene and resource loads, every definition is valid |
| `integration/test_player` | Walking, sprinting, jumping, crouching, swimming, falling in the real world |
| `integration/test_gathering` | Chopping, picking, regrowth, drinking, dropping and picking up |
| `integration/test_saving` | A whole game saved and loaded again |
| `integration/test_crafting` | From gathering to knife, axe, fire and meal in the real world; saving in the middle; version 2 saves |
| `integration/test_building_sites` | Big things placed, built, interrupted, saved half built, given up and taken down; outlines near walls and water; presses that come too early; version 12 saves |
| `integration/test_building` | A hut built by aiming, a cold night, sleep, doors, stairs, chests, distance and saving, version 3 saves |
| `integration/test_solid` | Runs against walls, floors, roofs, all furniture, fences on slopes and animals from many sides; nothing lets the player through |
| `integration/test_outlines` | What one sees against what is solid, for every part, station, resource and place |
| `unit/test_new_parts` | All six kinds of roof over six outlines, closed at their ends; a model for every piece; one roof in the place of another; windows of three sizes with pane and shutters, windows in roofs, the light through them; porches and railings; saves |
| `unit/test_roofs`, `integration/test_roofing` | Whole roofs over all rectangles up to 6 by 6 cells and ten crooked outlines; thatching by looking up and clicking |
| `integration/test_taking_down` | All 16 kinds of furniture and parts of houses taken away with the real key and with clicks; what is in use stays |
| `integration/test_indoors` | Closed doors that hold, floors that carry, the view that stays inside, own eyes, shoulders, the hand at the door |
| `integration/test_home`, `unit/test_home_rules` | Lights on walls, hearth and chimney, bar, shutters, names of chests, filter, salt, burnt food, version 9 saves |
| `integration/test_upkeep` | Mending by hand and at a bench, the warning before a tool breaks, a pot filled at the sea, water through the filter, grass under stations |
| `integration/test_touch` | Two thumbs on a pretended touch screen: walking, looking, working, moving the buttons |
| `integration/test_nonsense_saves` | Twenty rich saves with forty values each replaced by nonsense or removed: they open, can be played, saved and opened again; what cannot be opened says so |
| `integration/test_streaming` | Loading and unloading, lasting changes, unseen regrowth, every biome, version 1 saves |
| `integration/test_wildlife` | Animals in the running world: places, herds, flight, walls, wolves and fire, saving |
| `integration/test_hunting` | Bow, spear, rod and traps used on living animals |
| `integration/test_map` | Map screen, markers, following, travelling, its price and its limits, saving |
| `integration/test_downloads` | Against a small server that plays GitHub: whole, cut off, damaged and hostile answers |
| `integration/test_updates` | With real Git folders: a push is prepared and put in place; own changes, broken pushes and a missing network leave the game alone |
| `integration/test_water` | Drinking by hand, barrel, well, skin, boiling, food ageing in pack and chest, tracks in rain and snow, limping |
| `integration/test_shore`, `unit/test_shore` | Where driftwood, mussels and seaweed lie, gathering in the water, the bucket, a jetty from the shore and back, climbing out, version 10 saves |
| `unit/test_hillside`, `integration/test_hillside` | Platforms, long stairs and bridges by numbers and by aiming, walking over all of it, houses in line, version 11 saves |
| `unit/test_fighting`, `integration/test_fighting` | Steps of an attack and blocking by numbers; charges against somebody who stands still, blocks, turns the attack, steps aside or stands behind a wall; packs taking turns without running through each other |
| `unit/test_kept_animals`, `integration/test_livestock` | Trust, needs, gifts and pens by numbers; winning a goat over by hand, fences and gates, troughs, nests, births, nights in the open, coming along, mowing, the window, saving, version 13 saves |
| `integration/test_riding` | Getting on, trot, gallop and breath, reins in the hands, fences in the way, getting off, who may not ride, a horse that falls |
| `integration/test_young_animals` | The young by season, fawns and their mothers, sows with piglets, neglect, life going on asleep and far away |
| `integration/test_duels` | Whole fights by a player made of code, careless and careful, with the health they cost, to keep the balance |
| `unit/test_earthwork`, `integration/test_digging` | Dug ground by numbers; a slope made into a building site, what may not be dug, plants, things and carcasses on changed ground, saving |
| `integration/test_on_the_water` | A raft launched, boarded, paddled, stopped by shores and jetties, tied up, saved in the middle of a lake and packed up |
| `integration/test_diving` | Down and up, breath, warning and drowning, the ground, the shore, kelp and oysters, things that sink and float |
| `integration/test_on_the_ice` | Walking on ice, cracks, breaking in and climbing out, loads, holes for water and fish, frozen rafts, animals, below the ice, saving |
| `integration/test_nets` | Nets in the lake and the sea with several fish, where they can hang, ice over them, saving; the still, and the sea in a bucket |
| `integration/test_outer_island` | Chests and a letter at the bottom of the sea, the camp on the outer island, a save made by 1.5.0 with a raft where an island is now |
| `unit/test_tree_steps`, `integration/test_trees_from_afar` | Close, near and far models of trees: every grain of the picture belongs to exactly one, none is missing on a walk, felled trees are gone in all of them, the end of the forest |
| `unit/test_clouds` | Sky, shadows and sun agree about where clouds are; how much shade a cover gives, soft edges |
| `unit/test_daylight`, `integration/test_room_light` | Light in rooms by numbers: windows, doors, shutters, walls, storeys, open shelters; in the running game a room follows its door, the sun weakens under a cloud, fires on the water |
| `unit/test_water_lights` | Which flames the water mirrors |
| `unit/test_sea` | Islands off the coast, where the fish of the sea live, the strength of ice, recipes, save version 15 |
| `integration/test_caves` | Walks to every spot of every cave and out again |
| `integration/test_exploring` | Finding, searching, reading, learning, climbing a tower, breaking copper, animals beside walls, the guide, notes, version 7 saves |
| `integration/test_moving` | Feet on slopes and stairs, room for a swing, lying down and getting up |
| `integration/test_comfort` | Playing with own keys, with single presses and up to the first night; text, contrast, captions, changed difficulty |
| `integration/test_cheats` | What every cheat really does in the game and that nothing is left of it afterwards; the console by keys and by buttons, saving |
| `integration/test_screens` | Backpack, pause, settings, slots, typed commands; every screen fits at every interface size, also with the biggest text |

`tools/update_test.sh` uses the files as they are, committed or not. In throwaway clones it starts the real game on a virtual screen, pushes a new
version, waits for the card, presses Reload and checks that the new version runs and goes on in the same save. Pictures and
logs go to `.cache/updates`. Each game may use 3 GB of memory at most.

`tools/download_test.sh` does the same for a downloaded game: two exported versions, a web server without a network, and pictures in `.cache/downloads`.

The result of each milestone's last run is in [DEVLOG.md](DEVLOG.md).

## Messages that are expected

- `Could not create directory: 'res://project.godot/nowhere'` comes from a test that makes saving fail on purpose.
- `Loading: the player's position was missing` comes from a test that loads an incomplete save.
- `ObjectDB instances were leaked at exit` and `resources still in use at exit` appear when a test run quits. They
  are listed in [LIMITATIONS.md](LIMITATIONS.md).

## Looking at the game

- `tools/photos.sh SCENE,SCENE ...` plays the real game and saves pictures to `.cache/shots`. Scenes: start, run,
  chop, felled, pack, craft, cook, fire, torch, worn, boulder, full, ground, dusk, night, forest, swim, pause, death, console, menu, backdrop, hut,
  stone_hut, seam, build, walls, doomed, tower, home, home_screens, big, deer, boars, close, wolf_close, bow, spear, fishing, wolves, carcass, tracks, traps, bitten, map, map_more, compass, credits, water, body, and `place_` with forest, grassland, wetland, mountains, snow,
  river, coast or height. `quality_0` to `quality_3` in front of a scene photographs it at that level, 0 being the lowest. Do not run it beside the tests: both become too slow.
- `SHOT=keep_shot tools/photos.sh SCENE` photographs animals of one's own. Scenes: yard, ride, slope, window, map, store, meadow.
- `SHOT=sea_shot tools/photos.sh SCENE` photographs what milestone 15 brought. Scenes: under_sea, under_lake, sunken_ship, castaway, sea_fish, ice, net_and_still, outer_island, touch_dive.
- `SHOT=look_shot tools/photos.sh SCENE` photographs what milestone 16 brought. Scenes: fir, step, rock, clouds, night, room, hall.
- `SHOT=survivor_shot tools/photos.sh SCENE` photographs what milestone 18 brought. Scenes: looks, pieces, picking, handle, small, wardrobe, meals, promo.
- `SHOT=place_shot tools/photos.sh SCENE` photographs places. Scenes: den, den_torch, hall, fork, mine, painted, tour_a, tour_b, journal, journal_full, unknown, clay, heights, docs.
- `tests/support/place_studio.tscn` shows models of places on bare ground, `cave_studio.tscn` caves from inside.
- `tests/support/update_play.tscn -- FOLDER looks` photographs every state of the update card, wide and narrow.
- `tests/support/budget_profile.tscn` counts what each quality level draws and needs in graphics memory, and fails above the budgets in PERFORMANCE.md.
- `tests/support/memory_profile.tscn` lists the loaded pictures by size.
- `tests/support/walk_profile.tscn` crosses the island and times the streaming.
- `tests/support/wildlife_profile.tscn` times thirty animals, `zoo.tscn` shows every animal and movement.
- `tests/support/building_profile.tscn` times building, taking down and planning in a house of 315 parts.
- `tests/support/island_map.tscn` draws whole islands as maps.
- `tests/support/frame_profile.tscn` measures script and physics cost, `build_profile.tscn` world generation.
- `tests/support/fire_studio.tscn` shows a fire alone, `icon_studio.tscn` renders the item icons.
- `tests/support/pose_sheet.tscn` shows the animations as poses, `people.tscn` survivors side by side with chosen looks and worn clothes, `motion_film.tscn` films them, `world_shot.tscn` the empty wilderness.
