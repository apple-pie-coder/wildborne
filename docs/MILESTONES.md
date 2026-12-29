# Milestones

| # | Milestone | State |
| --- | --- | --- |
| 0 | Inspection, engine check, standards, architecture | Done, 28 December 2026 |
| 1 | First playable slice | Done, 28 December 2026, with the open points below |
| 2 | Terrain, biomes, streaming, lasting changes | Done, 28 December 2026 |
| 3 | Inventory, equipment, tools, crafting, cooking | Done, 28 December 2026 |
| 4 | Building, shelter, storage, workstations | Done, 28 December 2026 |
| 5 | Wildlife and ecosystem; also map, markers and self-updating downloads | Done, 29 December 2026 |
| 6 | Weather, seasons, farming, water, food | In work: 1, 2, 3, 7 and 8 done; 4, 5 and 6 open |
| 7 | Exploration, caves, progression | |
| 8 | Art, animation, audio, interface, accessibility | |
| 9 | Android, performance, exports, regression, packaging | |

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
| [ ] The release published by GitHub | Open until the first push |

## Milestone 6: plan

1. Weather that follows from place and season: clouds, rain, storms, fog, snow; wind that is seen and heard.
2. Seasons of adjustable length, with their own light, plants, temperature and animals.
3. Wetness from rain, shelter that keeps dry, fires that suffer in the open.
4. Clean and unsafe water, boiling, collecting rain, a well.
5. Food that spoils, by kind and temperature; drying and smoking as answers. Balance between kinds of food.
6. Injuries with a place and a cure: cuts, sprains, infection.
7. Farming: soil, moisture, sowing, stages of growth, compost, harvest.
8. Crops, stores and weather go on correctly while the player is away; saves are migrated.

**Accepted when:** the same seed gives the same weather whatever the player does; a year can be lived through in a
test without a dead end; food and water stay solvable in every season; time away gives the same result as time nearby;
rain and snow keep within 1.5 ms per frame on the development machine; saves of versions 1 to 5 still open; and all earlier tests pass.
