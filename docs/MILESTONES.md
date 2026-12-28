# Milestones

| # | Milestone | State |
| --- | --- | --- |
| 0 | Inspection, engine check, standards, architecture | Done, 28 December 2026 |
| 1 | First playable slice | Done, 28 December 2026, with the open points below |
| 2 | Terrain, biomes, streaming, lasting changes | Next |
| 3 | Inventory, equipment, tools, crafting, cooking | |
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

## Milestone 2: plan

1. Give the generator a version, stored in each save, so existing worlds stay as they are.
2. Stream chunks around the player: load and unload by distance, configurable size, work spread over frames.
3. Grow the world to several kilometres. Keep numbers precise far from the centre.
4. Climate from height, moisture and temperature. Forest, grassland, wetland, mountains and snow, as data.
5. Rivers that run downhill into lakes, with water levels per place instead of one for the world.
6. Changes stored per chunk, with migration of version 1 saves.
7. Far terrain and forests, so distant land is visible without being loaded in full.

**Accepted when:** walking 2 km in a straight line causes no processor spike above 8 ms on the development machine;
memory stays level on a long walk; every biome can be found from a debug command; the same seed gives the same
chunk whatever the order of loading; version 1 saves still open; and all earlier tests pass.
