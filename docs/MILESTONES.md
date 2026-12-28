# Milestones

| # | Milestone | State |
| --- | --- | --- |
| 0 | Inspection, engine check, standards, architecture | Done, 28 December 2026 |
| 1 | First playable slice | Done, 28 December 2026, with the open points below |
| 2 | Terrain, biomes, streaming, lasting changes | Done, 28 December 2026 |
| 3 | Inventory, equipment, tools, crafting, cooking | Done, 28 December 2026 |
| 4 | Building, shelter, storage, workstations | Next |
| 5 | Wildlife and ecosystem | |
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

## Milestone 4: plan

1. Building parts as data: foundation, wall, doorway, window, floor, roof, stairs, door, fence. Wood first, stone later.
2. Placing with a preview: snapping to other parts, turning, uneven ground, and a clear reason when it does not fit.
3. Support: a part needs ground or another part under it. Removing one shows what would fall before it does.
4. Taking parts down gives material back, never more than was paid. Upgrading keeps the part's place.
5. Shelter: a roof and walls keep out cold and rain, measured from the parts themselves. A fire warms the room.
6. Storage: chests and baskets with their own space, using the same exchange rules as the backpack.
7. Workstations: workbench and drying rack, on the existing station code. A bed to sleep in, with needs running on.
8. Buildings are kept with the world, load and unload with the land, and version 3 saves are migrated.

**Accepted when:** a small hut can be built from gathered material and keeps its owner warm through a night; parts
never float, double or vanish through saving, unloading or cancelling; things in chests survive everything the
backpack survives; a hut of 300 parts adds no processor spike above 8 ms on the development machine; saves of
versions 1 to 3 still open; and all earlier tests pass.
