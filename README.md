# Wildborne

A single-player, offline wilderness survival simulation for desktop and, later, Android.
You start alone beside a mountain lake with a worn hatchet, a little dried meat and two bandages.

![The first morning](docs/pictures/start.jpg)
![A hut by the lake](docs/pictures/hut.jpg)
![The same hut at night](docs/pictures/home.jpg)
![A fire at night](docs/pictures/fire.jpg)
![A river](docs/pictures/river.jpg)

**State:** version 0.4.1, milestone 4 of 9. The island is about seven kilometres wide, with five kinds of country. You can make stone tools,
clothes and a campfire, cook, build a house of timber or stone, store things and sleep. What works, what does not and what comes next is in [docs/LIMITATIONS.md](docs/LIMITATIONS.md) and [docs/MILESTONES.md](docs/MILESTONES.md).

## Play it

Open the folder in **Godot 4.8** and press F5, or run `godot --path .`.
The first start imports the assets, which takes about a minute.

The controls are in [docs/CONTROLS.md](docs/CONTROLS.md). The short version: WASD to move, mouse to look,
Shift to sprint, **E** to gather or drink, Tab for the backpack, **Q** for crafting, **B** to build with a mallet in the hand, Esc to pause.

Played from a Git clone, the game keeps itself up to date: it notices a new push, installs it in the background and
offers to reload. See [docs/SETUP.md](docs/SETUP.md#updates).

## Work on it

Everything can also run in Docker, without installing Godot. See [docs/SETUP.md](docs/SETUP.md).

```
tools/wb import     import assets and check scripts
tools/test.sh       run every test, about a minute and a half
tools/update_test.sh  play an update from push to reload
tools/photos.sh start,pack    play the game and photograph it
tools/export.sh     build Linux, Windows and macOS, then smoke-test Linux
```

## Where things are

| Folder | Contents |
| --- | --- |
| `scenes/` | The game, wilderness, player and screens |
| `scripts/` | Code by area: world, survival, inventory, crafting, stations, building, gathering, player, persistence, ui, audio, platform, debug |
| `data/` | Items, recipes, stations, building parts, resources, difficulty and movement numbers, editable in the inspector |
| `assets/`, `materials/`, `shaders/` | Everything seen and heard |
| `tests/` | Unit and integration tests, and development scenes in `tests/support/` |
| `tools/` | Docker image, test, export and asset build scripts |
| `docs/` | Design, architecture, milestones, testing, performance, licences |

## Documents

[Game design](docs/GDD.md) · [Architecture](docs/ARCHITECTURE.md) · [Milestones](docs/MILESTONES.md) ·
[Setup and builds](docs/SETUP.md) · [Controls](docs/CONTROLS.md) · [Testing](docs/TESTING.md) ·
[Performance and compatibility](docs/PERFORMANCE.md) · [Known limitations](docs/LIMITATIONS.md) ·
[Asset and licence register](docs/ASSETS.md) · [Development log](docs/DEVLOG.md)

No accounts, telemetry, ads or servers of its own. Exported builds make no network connections. A game that runs from its
Git clone asks that clone's own remote for new pushes, and nothing else; Settings, "Install new versions by itself", turns it off.
