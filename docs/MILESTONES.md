# Milestones

| # | Milestone | State |
| --- | --- | --- |
| 0 | Inspection, engine check, standards, architecture | Done, 28 December 2026 |
| 1 | First playable slice | Done, 28 December 2026, with the open points below |
| 2 | Terrain, biomes, streaming, lasting changes | Done, 28 December 2026 |
| 3 | Inventory, equipment, tools, crafting, cooking | Done, 28 December 2026 |
| 4 | Building, shelter, storage, workstations | Done, 28 December 2026 |
| 5 | Wildlife and ecosystem; also map, markers and self-updating downloads | Done, 29 December 2026 |
| 6 | Weather, seasons, farming, water, food, injuries | Done, 29 December 2026, with the open points below |
| 7 | Exploration, places, caves, skills, copper and leather | Done, 29 December 2026, with the open points below |
| 8 | Art, animation, audio, interface, accessibility | Done, 29 December 2026, with the open points below |
| – | Home, tools and food, and a cheat console, version 0.10.0, asked for before milestone 9 | Done, 29 December 2026 |
| 9 | Android, performance, exports, regression, packaging, version 1.0 | Done, 29 December 2026, with the open points below |
| 10 | On the water: driftwood, mussels, seaweed, resin, bucket, jetty and raft, version 1.1.0 | Done, 30 December 2026 |
| 11 | Building on uneven ground: platform on posts, long stairs, bridge, spade, houses in line, version 1.2.0 | Done, 30 December 2026 |
| 12 | Fighting: blocking, stepping aside, charging boars, packs that take turns, shield and armour, version 1.3.0 | Done, 30 December 2026 |
| 13 | Building on the spot: big things grow where they will stand instead of in the hands, version 1.4.0 | Done, 30 December 2026 |
| 14 | Living with animals: taming, pens, feeding, young ones, goats, fowl, wild horses and riding, more fish, finer coats, feet that follow the slope, version 1.5.0 | Done, 30 December 2026 |
| 15 | Water: diving, a net, fish in the sea, drinkable water from the sea, ice, another island, version 1.6.0 | Done, 30 December 2026 |
| 16 | The look: fir branches, trees that change without a jump, steep rock, shadows of clouds, moon and fire on the water at night, better light in rooms, version 1.7.0 | Done on 30 December 2026 |
| 17 | Building: more roofs, windows and shapes, wear and repair, storms that do harm, version 1.8.0 | Done, 31 December 2026 |
| 18 | The survivor: chosen looks, a voice, clothes that wear out, recorded movements for crouching, falling, treading water and dying, hands that touch handles and pieces, a spoon, version 1.9.0 | Done, 31 December 2026, with the open point below |
| 19 | Health: broken bones, burns, colds, poisonous plants, and their cures | Planned |
| 20 | Crafting: cloth, bronze and iron | Planned |
| 21 | The world: trees that grow back and can be planted, chests and copper that return, animals in caves | Planned |

## Milestone 0

- [x] Workspace inspected. No starter project existed, so the project began from an empty folder.
- [x] Godot 4.8 stable downloaded, checksum verified, running in Docker.
- [x] Standards, architecture, design and milestones written down.

## Milestone 1: acceptance criteria

| Criterion | Checked by |
| --- | --- |
| [x] Start a new game from the menu and stand safely in the world | Smoke test, `test_world_generation`, `test_player` |
| [x] Walk, run, sprint, jump, crouch, swim; falls hurt | `test_player` |
| [x] Camera follows, turns, and stays out of ground and trees | Pictures only |
| [x] Solid terrain, trees, rocks and world edge | `test_player` |
| [x] The same seed always gives the same world | `test_world_generation` |
| [x] Gather by hand and with a tool; tools wear out; plants regrow | `test_gathering`, `test_harvest_rules` |
| [x] Backpack with stacks, weight, quick bar, moving, splitting, sorting, dropping | `test_inventory`; dragging with a mouse not tested automatically |
| [x] Hunger, thirst, stamina and health affect each other; eating, drinking, dying | `test_survival`, `test_gathering` |
| [x] HUD shows needs, time, prompts and what was gathered | Pictures |
| [x] Day and night | `test_clock`, pictures |
| [x] Save, load, autosave, backups, damaged saves, five slots | `test_saves`, `test_saving`, smoke test |
| [x] Menus: new, continue, load, delete, pause, settings, death | `test_screens`, pictures |
| [x] Debug tools for time, items, spawning, teleport | `test_screens` |
| [x] A real export starts and plays | Linux smoke test |
| [ ] Played by a person on real hardware, with a measured frame rate | Open |

## Milestone 2: acceptance criteria

| Criterion | Checked by |
| --- | --- |
| [x] Each save remembers its generator version; the old valley is unchanged | `test_world_generation`, against values recorded before the change |
| [x] Version 1 saves still open, with their changes | `test_streaming`, with a real version 1 save |
| [x] Walking 2 km in a straight line causes no processor spike above 8 ms on the development machine | `walk_profile`: longest 4.3 ms at 30 m/s |
| [x] Memory stays level on a long walk | `walk_profile`: 205–214 MB |
| [x] The same seed gives the same chunk whatever the order of loading | `test_world_generation` |
| [x] Forest, grassland, wetland, mountains and snow, as data; each can be found with a debug command | `test_streaming`, `test_world_generation`, pictures |
| [x] Rivers never run uphill, lakes hold their water, chunk edges meet | `test_world_generation` |
| [x] A fair start: dry, level, near drinkable water | 40 island seeds and 24 valley seeds |
| [x] Changes survive unloading, and plants grow back unseen | `test_streaming` |
| [x] Distant land and forests are visible | Pictures |
| [x] Standing, walking, running and sprinting are recorded human movement, and feet do not slide | `test_animation`, pictures |
| [ ] Played by a person on real hardware, with a measured frame rate | Open |

One point of the plan was changed: harvested things are kept in one list for the whole world, not per chunk. Ids are
unique, so the list is simpler and regrowth works for places that are not loaded.

## Milestone 3: acceptance criteria

| Criterion | Checked by |
| --- | --- |
| [x] A new player can make a knife, an axe and a fire from what lies around | `test_crafting` (integration) |
| [x] Cancelling gives back exactly what was paid | `test_crafting` (unit) |
| [x] A full backpack makes a job wait; nothing is lost | `test_crafting` (unit) |
| [x] Saving and loading during a job never creates or loses an item | `test_crafting`, both |
| [x] Every recipe can be reached from the start | `test_crafting` (unit). The stew needs the dried meat from the starting pack until there is hunting |
| [x] A fire needs fuel, burns down while you are away, warms, cooks, and gives back only untouched wood | `test_crafting`, both |
| [x] Clothes are worn, seen on the body, keep warm or carry more | `test_crafting`, pictures |
| [x] Everything that can be gathered has a use | Recipes and fuel, listed in [GDD.md](GDD.md) |
| [x] Version 1 and 2 saves still open | `test_streaming`, `test_crafting`, with real old saves |
| [x] Screens fit the window at every interface size | `test_screens` |
| [x] Crafting works in an exported build | Linux smoke test |
| [ ] Played by a person on real hardware, with a real controller | Open |

## Milestone 4: acceptance criteria

| Criterion | Checked by |
| --- | --- |
| [x] A small hut can be built from gathered material | `test_building` (integration): built by aiming, part by part |
| [x] It keeps its owner warm through a night | `test_building` (integration), with a fire |
| [x] Parts never float, double or vanish through saving, unloading or cancelling | `test_building`, both, with 900 random steps |
| [x] What would fall is shown before it does | `test_building` (integration), pictures |
| [x] Taking down gives back what was paid, never more; stone can replace timber in place | `test_building`, both |
| [x] Things in chests survive distance and saving, by the same rules as the backpack | `test_building`, `test_inventory` |
| [x] Shelter is measured from roof and walls | `test_building` (unit) |
| [x] Beds and mats, with needs running on while asleep | `test_survival`, `test_building` |
| [x] A house of 300 parts causes no processor spike above 8 ms on the development machine | `building_profile`: longest 4.4 ms with 315 parts |
| [x] Version 1 to 3 saves still open | `test_streaming`, `test_crafting`, `test_building`, with real old saves |
| [x] New screens fit the window at every interface size | `test_screens` |
| [x] Building works in an exported build | Linux smoke test |
| [ ] Played by a person on real hardware, with a real controller | Open |

## Milestone 5: acceptance criteria

| Criterion | Checked by |
| --- | --- |
| [x] Hare, deer, boar, wolf, fox, duck and a lake fish, each where it should live | `test_population`, `test_wildlife`, pictures |
| [x] They notice by sight, hearing and smell, and graze, wander, watch, flee, stalk, attack, rest and drink | `test_animals`, `test_wildlife` |
| [x] Animals go around trees and stay out of walls and deep water, and do not get stuck | `test_wildlife` |
| [x] Hunting with spear and bow, hits by place, tracks and blood, carcasses with meat, hide and bone | `test_hunting`, pictures |
| [x] Fishing with a rod, snares and fish traps | `test_hunting` |
| [x] Numbers stay bounded over 100 years and recover from hunting | `test_population` |
| [x] The same region gives the same numbers, near or far | `test_population`, `test_wildlife` |
| [x] Wolves threaten, fear fire and are kept out by walls | `test_wildlife` |
| [x] 30 animals add less than 2 ms per frame on the development machine | `wildlife_profile`: 0.8 to 1.0 ms |
| [x] The stew can be made without the starting pack | `test_crafting` (unit) |
| [x] Version 1 to 4 saves still open | `test_streaming`, `test_crafting`, `test_building`, `test_wildlife`, with real old saves |
| [ ] Feet that reach for the slope | Moved to milestone 8, together with those of the survivor |
| [ ] Played by a person on real hardware | Open |

Asked for by the owner and added:

| Criterion | Checked by |
| --- | --- |
| [x] A map that fills in while exploring | `test_map`, both, pictures |
| [x] Any number of markers up to 200, with name, sign and colour; change, move, remove | `test_map`, both |
| [x] Follow a marker with a compass; travel to it at the price of the walk | `test_map` (integration), pictures |
| [x] New screens fit the window at every interface size | `test_screens` |
| [x] A downloaded game updates itself from public releases | `test_downloads`, `tools/download_test.sh` with real Linux builds |
| [ ] The same on Windows and macOS | Open, no such computer here |
| [x] The release published by GitHub | 0.5.0 and 0.6.0 |

## Milestone 6: acceptance criteria

| Criterion | Checked by |
| --- | --- |
| [x] Weather that follows from seed, season and hour: clouds, rain, storms, fog, snow, wind that is seen and heard | `test_weather`, pictures |
| [x] The same seed gives the same weather, whatever the player does | `test_weather` |
| [x] Seasons with their own light, plants, temperature and animals; their length is chosen with a new game | `test_weather`, `test_screens`, pictures |
| [x] Rain soaks, roofs keep dry, fires in the open suffer | `test_crafting` (unit), `test_survival`, pictures |
| [x] Clean and unsafe water, boiling, rain barrel, well, waterskin | `test_water`, `test_survival` |
| [x] Food spoils by kind and temperature; drying as an answer; balance between kinds of food | `test_water`, `test_inventory`, `test_survival` |
| [x] Injuries with a cure: wound, infection, sprain | `test_survival`, `test_water` |
| [x] Farming: soil, moisture, sowing, growth, compost, harvest | `test_garden`, `test_gardening` |
| [x] Crops, stores and weather go on while the player is away, and time away gives the same result as time nearby | `test_garden`, `test_gardening`, `test_water`, `test_weather` |
| [x] A year can be lived through without a dead end; food and water stay solvable in every season | `test_year`, for Settler and Hardened. A model of the needs, not a played year |
| [x] Version 1 to 6 saves still open | `test_streaming`, `test_crafting`, `test_building`, `test_wildlife`, with real old saves |
| [ ] Rain and snow keep within 1.5 ms per frame | Open. Only a real graphics card can answer it |
| [ ] Played by a person through a whole year | Open |

Smoking food was left out: drying does the same. Asked for by the owner and added: a guide, a mini map, a new crafting screen, animated making and building, a day of two hours.

## Milestone 7: acceptance criteria

| Criterion | Checked by |
| --- | --- |
| [x] Fourteen kinds of places: camps, resting places, cottages, a wreck, watchtowers, standing stones, hides, cairns, fallen kilns, four kinds of caves, mines | `test_places`, `test_caves`, pictures |
| [x] Every place can be found and reached on foot from the start, in ten seeds | `test_places`, with a finer search than the one the game uses |
| [x] Caves are walked into without a loading screen, are dark, sheltered and echo | `test_caves`, pictures |
| [x] Finding, searching and reading; found places and rumours on the map | `test_exploring`, pictures |
| [x] No discovery can be missed for good: pages come in order at any fitting place, and every recipe has a second way | `test_places`, `test_progress` |
| [x] Six skills that grow by doing: gathering, crafting, farming, hunting, building, exploring | `test_progress`, `test_exploring` |
| [x] Recipes learnt from pages or practice, without a fixed order | `test_progress`, `test_exploring` |
| [x] Clay, kiln, pots, charcoal, leather, tallow, copper, lantern, clothes for hands and feet | `test_crafting`, both, `test_exploring`, pictures |
| [x] Birds and crickets fall silent before rain and when a wolf is near | `test_exploring`. Nobody has listened to it yet |
| [x] Old saves keep every recipe and everything built; no place appears in a house | `test_progress`, `test_exploring`, with a real save of 0.7.0 |
| [x] Version 1 to 7 saves still open | `test_streaming`, `test_crafting`, `test_building`, `test_wildlife`, `test_exploring` |
| [ ] Pace of skills and value of what is found | Open. Needs people who play |

Spec items left for later: configurable difficulty in detail and optional quests, both marked "later" by the owner's plan. Added on the way: own notes in the journal, a guide chapter about exploring.

## Milestone 8: acceptance criteria

| Criterion | Checked by |
| --- | --- |
| [x] Feet reach for slopes and stairs; no foot floats | `test_moving` measures every foot, pictures |
| [x] Recorded movements for chopping, breaking stone, gathering, picking, drinking, eating, building, jumping, swimming, lying down and getting up | `test_animation`, `test_moving`, pictures |
| [x] Both hands stay on the handle, and the tool meets what it hits | `test_animation`, pictures |
| [x] Music that follows place, hour and danger, with long pauses | `test_music`. Measured, but nobody has listened to it yet |
| [x] Rooms sound like rooms: the outside is muffled, steps answer, beams creak | `test_music` |
| [x] Every action has a key and a button of one's own, and is remembered | `test_controls`, `test_comfort`, pictures |
| [x] Pressing once instead of holding; walking on by itself | `test_comfort` |
| [x] From start to first night with one hand on the keyboard and without holding a key | `test_comfort` plays it with real key presses of two frames |
| [x] Three sizes of text, strong contrast, help with colours, captions, calm camera and light | `test_comfort`, `test_screens` with the biggest text, pictures |
| [x] Difficulty in ten details, at the start and at any time | `test_difficulty`, `test_comfort` |
| [x] Version 1 to 8 saves still open | the tests of milestone 7, and `test_comfort` with a real save of 0.8.0 |
| [ ] Balance with what players report | Thirst and running were made milder by calculation. No reports of players exist yet |

Added after a review of everything solid, before milestone 9:

| Criterion | Checked by |
| --- | --- |
| [x] Nothing that was built or set down can be walked through or climbed over | `test_solid`, `test_outlines` |
| [x] Any house gets a whole roof, one click for each piece | `test_roofs`, `test_roofing`, pictures |
| [x] Everything the player made can be taken away again, and the game shows how | `test_taking_down`, `test_guide`, pictures |

Added on the way: the survivor lies down and gets up, a leap while running, names of all controls for screen readers.

## Milestone 9: Android, speed, packaging, version 1.0

| Point | State | Checked by |
| --- | --- | --- |
| [x] Android: export with a key of its own, controls for fingers that can be moved, a layout for small screens | Done | `test_touch`, pictures at the size of a phone |
| [x] The Android build plays from the menu to a saved game in an emulator | Passed with 1.0.1 | `tools/emulator_check.sh` on GitHub |
| [x] Speed: every level has a budget for draw calls, triangles and graphics memory, and keeps to it | Done | `budget_profile.tscn`, table in PERFORMANCE.md |
| [x] Less memory | Low from 451 to 383 MB, the game file from 221 to 175 MB | `memory_profile.tscn` |
| [x] Updates load only what changed | Done | `tools/download_test.sh` with Linux builds and with Windows builds under Wine; `tools/update_check.sh` on a Windows computer of GitHub |
| [x] Long games | Four islands, 24 days each, no growing memory | `tools/long_play.sh` |
| [x] Damaged saves | Done | `test_nonsense_saves`, `test_saves` |
| [x] Licences | Every source is in ASSETS.md and in the credits of the game | Read through |
| [x] Every platform started once | Linux, Windows, macOS on an Intel chip and an emulated Android phone passed with 1.0.1. Open: a Mac with an Apple chip, and real phones | `tools/start_check.sh` |
| [x] The oldest save still opens | Done | `test_streaming`, version 1 |

Needs the owner: a phone to try it on, a Windows computer, a decision about paid signing for Windows and macOS, the two secrets for Android's key
([DEPLOYMENT.md](DEPLOYMENT.md)), and what people who play report.

## Milestone 10: on the water, version 1.1.0

| Criterion | Checked by |
| --- | --- |
| [x] Driftwood, mussels and seaweed lie only where they belong and can be reached | `unit/test_shore` over the shores of two islands, `integration/test_shore` |
| [x] Everything new is good for something and can be made from the start | `unit/test_shore`, `test_crafting` |
| [x] A bucket waters eight times, fills at a lake and pours into a filter | `integration/test_shore` |
| [x] A jetty begins on dry land, goes out piece by piece, carries walls and survives a save | `integration/test_shore`, pictures |
| [x] A raft can be launched, boarded, paddled and packed up | `integration/test_on_the_water`, pictures |
| [x] It never runs aground, goes under a jetty or loses its player | `integration/test_on_the_water`: 52 seconds at full speed into every shore |
| [x] It is where it was after loading, with its chest and whoever stood on it | `integration/test_on_the_water` |
| [x] One can climb out of the water | both tests, pictures |
| [x] Older worlds open, get the new things, and nothing lies in what was built | `unit/test_shore`, `test_streaming`, `test_nonsense_saves` |
| [x] The guide, the controls, the mini map and prompts for keys, controller and fingers know all of it | `test_guide`, `test_controls`, pictures |

Offered for a second round, not decided: a fishing net with new kinds of fish, a still that makes sea water drinkable, and diving.

## Milestone 11: building on uneven ground, version 1.2.0

| Criterion | Checked by |
| --- | --- |
| [x] A house stands level on a slope that falls up to six metres, and in shallow water | `unit/test_hillside`, `integration/test_hillside`, pictures |
| [x] Stairs lead from it down to the ground, and one can walk them | `integration/test_hillside`, pictures |
| [x] A bridge leads to a floor at any angle and to the ground, and carries whoever crosses it | `integration/test_hillside`, `unit/test_hillside`, pictures |
| [x] A new floor beside a house joins its grid by itself | `integration/test_hillside` |
| [x] A slope can be levelled with the spade until a house of foundations stands on it | `integration/test_digging`, pictures |
| [x] Nothing that stands is buried or undermined, no lake is filled up and nobody digs into water | `integration/test_digging`, `unit/test_earthwork` |
| [x] Plants, things, carcasses and people stay on top of changed ground, and tracks there are gone | `integration/test_digging` |
| [x] Changed ground is the same after walking away, coming back and loading | `integration/test_digging`, `unit/test_earthwork` |
| [x] Saves of version 1.1.0 open and can be dug in | `integration/test_hillside`, with a save made by 1.1.0 |
| [x] The guide, the controls and prompts for keys, controller and fingers know all of it | `test_guide`, `test_controls`, pictures |

## Milestone 12: fighting, version 1.3.0

| Criterion | Checked by |
| --- | --- |
| [x] A boar warns, charges in a line and throws whoever stands still; a step aside lets it run past | `integration/test_fighting`, pictures |
| [x] A shield, a spear, a tool and bare arms block, each as well as it can, at the cost of breath and wear | `unit/test_fighting`, `integration/test_fighting`, pictures |
| [x] Raised at the last moment, the guard turns the attack | both tests |
| [x] A guard does not help from behind, and nobody steps aside through a wall | `integration/test_fighting` |
| [x] Wolves go round, take turns, do not run through each other, and give up when half of them are dead | `integration/test_fighting`, pictures |
| [x] Shield, bone vest, tusk helmet and copper spear can be learnt, made, worn and seen | `unit/test_fighting`, `test_crafting`, pictures |
| [x] Careless fights cost much health, careful ones little | `integration/test_duels`, with numbers |
| [x] Attacks from out of sight are shown, and said in words for those who wish it | `integration/test_fighting`, pictures |
| [x] Keys a player has changed stay as they are when the new button comes | `unit/test_controls` |
| [x] The guide, the controls and prompts for keys, controller and fingers know all of it | `test_guide`, `test_controls`, pictures |

## Milestone 13: building on the spot, version 1.4.0

| Criterion | Checked by |
| --- | --- |
| [x] None of the thirteen big things can be made in the hands; each is built where it was placed | `unit/test_crafting`, `integration/test_building_sites` |
| [x] An outline shows where it will stand, whether it fits and why not, before anything is paid | `integration/test_building_sites`, pictures |
| [x] It grows piece by piece from a heap of its own material, with a movement and a sound that fit | `integration/test_building_sites`, `unit/test_assembling`, pictures |
| [x] Work can be stopped by walking away, by a key and by a wound, and goes on later where it ended | `integration/test_building_sites` |
| [x] What is half built is saved, and gives everything back when it is given up | `integration/test_building_sites` |
| [x] Taking down gives back the material and never more than was paid | `integration/test_building_sites`, `integration/test_taking_down` |
| [x] Saves of version 1.3.0 open; kits and jobs in them still work | `integration/test_building_sites`, with a save made by 1.3.0 |
| [x] A raft is built at the edge of the water, a hearth against its wall | `integration/test_on_the_water`, `integration/test_building_sites`, pictures |
| [x] The guide, the crafting list, the controls and prompts for keys, controller and fingers know all of it | `test_guide`, `test_screens`, `test_controls`, pictures |

## Milestone 18: the survivor, version 1.9.0

| Criterion | Checked by |
| --- | --- |
| [x] Body, face, age, skin, hair, beard, eyes and voice can be chosen for a new world and changed later, with the person in view | `unit/test_looks`, `integration/test_survivor`, pictures on a computer, a small phone and with large text |
| [x] Whoever was chosen wears, holds and does everything, and is there again after loading; older worlds keep their survivor | `unit/test_animation` with both bodies, `unit/test_looks`, `integration/test_survivor`, pictures |
| [x] Crouching, falling, treading water, picking up in water and dying are recorded from people; no movement is made by hand any more | `unit/test_animation`, pictures of every clip |
| [x] The survivor has a voice for effort, pain, breath, illness, cold and tiredness, with its own volume, a caption for each sound that tells something, and a choice to be silent | `integration/test_survivor`, `integration/test_comfort` |
| [ ] It sounds right | Open: measured for loudness and length only, nobody has listened to it |
| [x] The hand is on the handle of a door from every side, and doors wait for it | `integration/test_hands`: less than 6 cm, pictures from inside and outside |
| [x] Fingers or the head of the tool touch what is picked and the pieces that are built | `integration/test_hands`: a stone, a branch, berries and fern within 6 cm, and so are at least six in ten pieces of a campfire, a workbench and a kiln; none is further away than 35 cm |
| [x] Stew is eaten with a spoon, bowls and waterskins empty, bandages are wound, seen from outside and through one's own eyes | `integration/test_survivor`, pictures |
| [x] Clothes wear out by time, rain, work and bites, show it, do less and can be mended while they are worn | `unit/test_clothes`, `integration/test_survivor`, pictures from new to rags |
| [x] It can be made gentler or switched off, and old clothes are as good as new | `unit/test_difficulty`, `unit/test_clothes` |
| [x] Every quality level stays within its budget | `budget_profile`: less memory than 1.8.0 |

## Milestone 17: building, version 1.8.0

| Criterion | Checked by |
| --- | --- |
| [x] Roofs can be laid in wooden shingles and in stone slabs as well as in thatch, over houses of every outline, and one kind takes the place of another | `unit/test_new_parts`: six kinds over six outlines; `unit/test_roofs`, `integration/test_roofing`, pictures |
| [x] Each of the three can be steep, with gables that fit and an attic to walk in | `unit/test_new_parts`, pictures |
| [x] There are small and wide windows in timber and stone, panes of thin hide that let light in and keep the wind out, and windows in the roof | `unit/test_new_parts`, pictures from inside and outside |
| [x] Open frames carry a roof over a porch, and railings stand along platforms, jetties and upper floors | `unit/test_new_parts`, `integration/test_solid`: one runs through a frame, but not through its posts or a railing; pictures |
| [x] What stands in the weather wears, each material at its own pace, and it can be seen; what is under a roof does not | `unit/test_wear`, `integration/test_weathering`, pictures of three materials in three states |
| [x] A worn out part does its work badly: rain comes through, wind gets in. Nothing ever falls down by itself | `integration/test_weathering`: a fire under a broken roof gets wet, and the house stands complete |
| [x] With a mallet everything can be mended for a part of its material, one piece after the other while the key is held | `integration/test_weathering`, a picture for keys and one for fingers |
| [x] Storms tear at roofs, fences and walls, most on the side the wind comes from, and flatten beds that nothing shelters | `unit/test_wear`, `integration/test_weathering` |
| [x] Lightning strikes trees and houses, with a bolt to see and thunder to match | `integration/test_weathering`, pictures |
| [x] All of it goes on while the player is asleep, travelling or far away, and comes out the same | `integration/test_weathering`: 30 days hour by hour and at once |
| [x] It can be made gentler or switched off, and the player is told what a storm has done | `unit/test_difficulty`, `integration/test_weathering` |
| [x] The guide, the menus and prompts for keys, controller and fingers know all of it, and every quality level stays within its budget | `unit/test_guide`, `integration/test_guide`, pictures, budgets in PERFORMANCE.md |
| [x] Saves of version 1.7.0 open, and their houses are as good as new | `integration/test_weathering` |

## Milestone 16: the look, version 1.7.0

| Criterion | Checked by |
| --- | --- |
| [x] Fir boughs have a stem and twigs with needles, and hold up from an arm's length | Pictures |
| [x] Trees change their model one by one and dissolve into it, and the end of the forest does not jump | `unit/test_tree_steps`, `integration/test_trees_from_afar`, pictures |
| [x] Steep rock is not stretched, does not repeat visibly, and looks like rock from near and far | Pictures |
| [x] Clouds cast shadows that move with them; when one covers the sun in the sky, one stands in its shadow | `unit/test_clouds`, `integration/test_room_light`, pictures |
| [x] Water mirrors the moon, stars, fires and torches at night, broken by the waves | `unit/test_water_lights`, `integration/test_room_light`, pictures |
| [x] A room gets its light through its windows and doors: bright beside them, dark far away, and dark when all is shut | `unit/test_daylight`, `integration/test_room_light`, pictures |
| [x] It works in the way of drawing for phones too, and every quality level stays within its budget | `budget_profile`, pictures |
| [x] Nothing in the rules changes, and saves of version 1.6.0 open | The whole suite; the form of a save is the same as in 1.6.0 |

## Milestone 15: water, version 1.6.0

| Criterion | Checked by |
| --- | --- |
| [x] One can dive in lakes, rivers and the sea, sees under water, and has to come up for air | `integration/test_diving`, pictures |
| [x] There is something to dive for: oysters, kelp, sunken cargo, and whatever was lost overboard | `integration/test_diving`, `integration/test_outer_island`, pictures |
| [x] Mackerel, cod and flounder live in the sea and are caught with a rod from a beach, a jetty or a raft | `unit/test_sea`, `integration/test_nets`, pictures |
| [x] A net set in lakes, rivers or the sea catches several fish while nobody is near | `integration/test_nets`, pictures |
| [x] A still turns sea water into drinking water and salt | `integration/test_nets`, pictures |
| [x] Lakes and slow rivers freeze in a cold winter, carry who is light enough, crack, break, and can be opened for water and fish | `unit/test_sea`, `integration/test_on_the_ice`, pictures |
| [x] Animals, rafts, nets and rods know about the ice | `integration/test_on_the_ice`, `integration/test_nets` |
| [x] Another island lies off the coast, can be seen from there, and is worth the way | `unit/test_sea`, `integration/test_outer_island`, pictures |
| [x] Worlds of older versions have all of it, and nothing on their island moves | `unit/test_places`, `unit/test_sea`, `unit/test_world_generation` |
| [x] The guide, the map, the controls and prompts for keys, controller and fingers know all of it | `test_guide`, `test_controls`, pictures |
| [x] Saves of version 1.5.0 open | `integration/test_outer_island`, with a save made by 1.5.0 |

## Milestone 14: living with animals, version 1.5.0

| Criterion | Checked by |
| --- | --- |
| [x] Goats, wild fowl and horses live on the island, also in worlds of older versions | `unit/test_population` over 100 years, `integration/test_livestock` with a save made by 1.4.0 |
| [x] Young animals are seen beside their mothers in their season, grow up, and are defended by those that can | `integration/test_young_animals` |
| [x] An animal can be won with the food it likes, step by step, and never by accident | `integration/test_livestock`, `unit/test_kept_animals` |
| [x] Whoever trusts the player follows, stays where told, and has a name | `integration/test_livestock` |
| [x] Fences and gates hold animals in, and hunters out | `integration/test_livestock`, `integration/test_riding`, pictures |
| [x] Troughs feed and water them; in summer they also graze; hay carries them through the winter | `integration/test_livestock`, `unit/test_kept_animals`, `integration/test_young_animals` |
| [x] Milk, eggs, goat hair and dung come from animals that are well, and each has a use | `unit/test_kept_animals`, `unit/test_crafting`, `integration/test_livestock` |
| [x] Animals that are kept have young | `integration/test_livestock` |
| [x] A neglected animal goes back to the wild instead of dying | `integration/test_young_animals` |
| [x] They go on living while the player is far away, asleep or travelling, and are saved | `integration/test_young_animals`, `integration/test_livestock`, `integration/test_nonsense_saves` |
| [x] A horse can be ridden across the land and carries bags | `integration/test_riding`, `integration/test_livestock`, pictures |
| [x] Perch and trout live beside the pike | `unit/test_population`, `integration/test_hunting` |
| [x] Wolf, fox and boar have a coat that looks real from close by, and all animals set their feet on the slope | Pictures; `unit/test_kept_animals` for the feet |
| [x] The guide, the map, the controls and prompts for keys, controller and fingers know all of it | `test_guide`, `test_livestock`, `test_controls`, `test_touch`, `test_screens`, pictures |
| [x] Saves of version 1.4.0 open | `integration/test_livestock`, with a save made by 1.4.0 |
