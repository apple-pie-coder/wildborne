# Wildborne

A single-player, offline wilderness survival simulation for desktop and, later, Android.
You start alone beside a mountain lake with a worn hatchet, a little dried meat and two bandages.

![The first morning](docs/pictures/start.jpg)
![A hut by the lake](docs/pictures/hut.jpg)
![The same hut at night](docs/pictures/home.jpg)
![A fire at night](docs/pictures/fire.jpg)
![A river](docs/pictures/river.jpg)
![An old camp](docs/pictures/camp.jpg)
![A painted cave by lantern light](docs/pictures/painting.jpg)
![Deer in the morning](docs/pictures/deer.jpg)
![The map with markers and a way to follow](docs/pictures/map.jpg)

**State:** version 0.9.0, milestone 8 of 9. The island is about seven kilometres wide, with five kinds of country, seven kinds of animals, weather and four seasons,
and about a hundred places to find: camps, ruins, towers, mines and caves.
A guide leads from the first steps to a house, a garden, the hunt and the first cave. You get better at what you do, learn from pages that others left, and can make tools of stone and copper, clothes and fires, hunt, fish, farm, cook, dry food for the winter, build a house of
timber or stone with a well beside it, look after wounds, sleep, and find your way with a map, markers and a compass. Music follows the place, the hour and danger. Every key and button can be changed, and difficulty, text, colours and
captions can be set to what you need. What is limited or unproven is in
[docs/LIMITATIONS.md](docs/LIMITATIONS.md), what comes next in [docs/MILESTONES.md](docs/MILESTONES.md).

## Play it

**Download it** from the [releases page](https://github.com/apple-pie-coder/wildborne/releases/latest), unpack it and start it. It keeps
itself up to date from then on. See [docs/SETUP.md](docs/SETUP.md#just-play) for the warnings of Windows and macOS.

**From the source:** open the folder in **Godot 4.8** and press F5, or run `godot --path .`.
The first start imports the assets, which takes about a minute.

The controls are in [docs/CONTROLS.md](docs/CONTROLS.md). The short version: WASD to move, mouse to look,
Shift to sprint, **T** to walk on by itself, **E** to gather or drink, Tab for the backpack, **Q** for crafting, **B** to build with a mallet in the hand, **M** for the map, **K** for the journal, **H** for all controls, Esc to pause.

Played from a Git clone, the game keeps itself up to date: it notices a new push, installs it in the background and
offers to reload. See [docs/SETUP.md](docs/SETUP.md#updates).

## Work on it

Everything can also run in Docker, without installing Godot. See [docs/SETUP.md](docs/SETUP.md).

```
tools/wb import     import assets and check scripts
tools/test.sh       run every test, about five minutes
tools/update_test.sh  play an update of a Git clone from push to reload
tools/download_test.sh build; tools/download_test.sh play    the same for a downloaded game
tools/photos.sh start,pack    play the game and photograph it
tools/export.sh     build Linux, Windows and macOS, then smoke-test Linux
tools/release.sh    pack the builds for a release
```

## Where things are

| Folder | Contents |
| --- | --- |
| `scenes/` | The game, wilderness, player and screens |
| `scripts/` | Code by area: world, survival, inventory, crafting, stations, building, farming, weather, guide, places, progress, gathering, wildlife, hunting, map, player, persistence, ui, audio, platform, debug |
| `data/` | Items, recipes, stations, building parts, resources, animals, places, pages, skills, difficulty and movement numbers, editable in the inspector |
| `assets/`, `materials/`, `shaders/` | Everything seen and heard |
| `tests/` | Unit and integration tests, and development scenes in `tests/support/` |
| `tools/` | Docker image, test, export and asset build scripts |
| `docs/` | Design, architecture, milestones, testing, performance, licences |

## Documents

[Game design](docs/GDD.md) · [Architecture](docs/ARCHITECTURE.md) · [Milestones](docs/MILESTONES.md) ·
[Setup and builds](docs/SETUP.md) · [Controls](docs/CONTROLS.md) · [Testing](docs/TESTING.md) ·
[Performance and compatibility](docs/PERFORMANCE.md) · [Known limitations](docs/LIMITATIONS.md) ·
[Asset and licence register](docs/ASSETS.md) · [Development log](docs/DEVLOG.md)

No accounts, telemetry, ads or servers of its own. The game goes online for one thing only: to ask GitHub, or a Git clone's own remote, for a new
version. Settings, "Install new versions by itself", turns that off, and without a network everything works.
