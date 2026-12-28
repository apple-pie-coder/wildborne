# Milestones

| # | Milestone | State |
| --- | --- | --- |
| 0 | Inspection, engine check, standards, architecture | Done, 28 December 2026 |
| 1 | First playable slice | Done, 28 December 2026, with the open points below |
| 2 | Terrain, biomes, streaming, lasting changes | Done, 28 December 2026 |
| 3 | Inventory, equipment, tools, crafting, cooking | Next |
| 4 | Building, shelter, storage, workstations | |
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

## Milestone 3: plan

1. Item categories, equipment slots and clothing, with their effect on weight and warmth.
2. Stone tools: axe, pickaxe, knife, each with its own materials and uses.
3. Recipes as data: ingredients, time, tool and workstation. A queue that keeps running and survives saving.
4. Ingredients are taken when a job starts and given back when it is cancelled. Nothing may be doubled or lost.
5. Campfire: fuel, lighting, warmth, and cooking raw food into meals. Boiling water.
6. A use for everything that can be gathered today: logs, sticks, stone, fibre and reeds.
7. Crafting screen for keyboard, mouse and controller. Migration of version 2 saves.

**Accepted when:** a new player can make a knife, an axe and a fire from what lies around; cancelling, a full
backpack, saving and loading during a job never create or lose an item; every recipe can be reached from the start;
version 1 and 2 saves still open; and all earlier tests pass.
