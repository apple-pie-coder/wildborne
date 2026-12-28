# Milestones

| # | Milestone | State |
| --- | --- | --- |
| 0 | Inspection, engine check, standards, architecture | Done, 28 December 2026 |
| 1 | First playable slice | Done, 28 December 2026, with the open points below |
| 2 | Terrain, biomes, streaming, lasting changes | Done, 28 December 2026 |
| 3 | Inventory, equipment, tools, crafting, cooking | Done, 28 December 2026 |
| 4 | Building, shelter, storage, workstations | Done, 28 December 2026 |
| 5 | Wildlife and ecosystem | Next |
| 6 | Weather, seasons, farming, water, food | |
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

## Milestone 5: plan

1. Species as data: size, speed, senses, food, herd, activity by hour, biome and season. First hare, deer, boar, wolf,
   fox, duck and a lake fish.
2. Bodies and movement: original or openly licensed models, walking, grazing, fleeing, resting; feet that do not slide.
3. Senses: sight with cover and light, hearing by how loud the player moves, smell with the wind.
4. Behaviour as small, testable states: graze, wander, watch, flee, stalk, attack, rest, drink. Animals find their way
   around trees, water and buildings.
5. Hunting: spear and bow, hits by place, tracks and blood to follow, carcasses that give meat, hide and bone.
6. Fishing with a line and with a basket trap. Traps for small animals.
7. Populations per region as numbers: births, deaths, moving, hunger. Animals near the player are taken from them and
   given back, so a region can be hunted empty and recovers.
8. Predators threaten the player, fear fire and are kept out by walls.
9. Populations, carcasses and traps are saved; version 4 saves are migrated.

**Accepted when:** each species can be found where it should live and behaves believably in pictures and tests; numbers
stay bounded over 100 simulated years and recover from hunting; the same region gives the same numbers whether it was
near or far; 30 animals near the player add less than 2 ms per frame on the development machine; animals neither pass
through walls nor get stuck; the stew can be made without the starting pack; saves of versions 1 to 4 still open; and
all earlier tests pass.
