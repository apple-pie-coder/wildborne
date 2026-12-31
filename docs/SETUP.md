# Working on Wildborne

How to open, test and change the project. Builds, releases and updates are in [DEPLOYMENT.md](DEPLOYMENT.md).
To just play the game, see the [front page](../README.md).

## With Godot installed

1. Install **Godot 4.8 stable**, the standard build. The .NET build is not needed.
2. Open `project.godot`. Assets are imported on the first start.
3. Press F5.

To receive updates in the game, get the folder with `git clone` rather than as a ZIP file.

## With Docker only

```
docker build -t wildborne-dev tools/docker
tools/wb import
tools/test.sh
```

The image holds Godot 4.8 (checked against its published SHA-512), a virtual screen, a software graphics
driver and Python with NumPy and Pillow. Godot's own user folder is kept in `.cache/home`.

| Command | What it does |
| --- | --- |
| `tools/wb import` | imports assets and checks scripts |
| `tools/test.sh` | runs every test, about eight minutes |
| `tools/update_test.sh` | plays an update of a Git clone from push to reload |
| `tools/download_test.sh build`, then `play` | the same for a downloaded game |
| `tools/windows_check.sh` | lets the Windows build play itself under Wine |
| `tools/xcode_project.sh` | makes an Xcode project for iPhone and iPad, see [DEPLOYMENT.md](DEPLOYMENT.md#on-an-iphone-or-ipad) |
| `tools/photos.sh start,pack` | plays the game and photographs it |

## Where things are

| Folder | Contents |
| --- | --- |
| `scenes/` | The game, wilderness, player and screens |
| `scripts/` | Code by area: world, survival, inventory, crafting, stations, building, farming, weather, guide, places, progress, gathering, wildlife, hunting, map, player, persistence, ui, audio, platform, debug |
| `data/` | Items, recipes, stations, building parts, resources, places, pages, skills, difficulty and movement numbers, editable in the inspector |
| `assets/`, `materials/`, `shaders/` | Everything seen and heard |
| `tests/` | Unit and integration tests, and development scenes in `tests/support/` |
| `tools/` | Docker images, test, export and asset build scripts |
| `docs/` | The documents below |

## Documents

[Game design](GDD.md) · [Architecture](ARCHITECTURE.md) · [Milestones](MILESTONES.md) · [Deployment](DEPLOYMENT.md) ·
[Controls](CONTROLS.md) · [Testing](TESTING.md) · [Performance and compatibility](PERFORMANCE.md) ·
[Known limitations](LIMITATIONS.md) · [Asset and licence register](ASSETS.md) · [Development log](DEVLOG.md) ·
[Release notes](RELEASE_NOTES.md)

## Rebuild the assets

The finished assets are part of the project, so this is only needed to change them. After changing one model, run its script and everything from
`mend_uvs.py` on.

```
tools/wb py tools/assets/fetch.py               Poly Haven sources, each checked by MD5
tools/wb py tools/assets/fetch_character.py     MakeHuman sources, pinned
tools/wb py tools/assets/fetch_motion.py        motion capture, pinned
python3 tools/assets/fetch_voice.py             recorded voices, all CC0
tools/wb py tools/assets/fetch_animals.py       animal sources, each checked by SHA-256
tools/wb py tools/assets/build_nature.py        trees, plants, rocks, ground
tools/wb py tools/assets/build_crafted.py       tools, fire, bowls and meals
tools/wb py tools/assets/build_building.py      walls, roofs, furniture
tools/wb py tools/assets/build_roofs.py         shingles, slabs and steep roofs
tools/wb py tools/assets/build_openings.py      windows, panes, frames, railings, steep gables
tools/wb py tools/assets/build_home.py          lights, hearth, shutters, kept food
tools/wb py tools/assets/build_shore.py         driftwood, mussels, seaweed, bucket, jetty, raft
tools/wb py tools/assets/build_garden.py        beds and crops
tools/wb py tools/assets/build_water.py         barrel, well, waterskin
tools/wb py tools/assets/build_care.py          splint, poultice, spoiled food
tools/wb py tools/assets/build_hunt.py          weapons, traps, tracks
tools/wb py tools/assets/build_finds.py         clay, copper, leather
tools/wb py tools/assets/build_places.py        camps, cottages, tower, wreck
tools/wb py tools/assets/build_caves.py         caves
tools/wb py tools/assets/build_paintings.py     cave paintings
tools/wb py tools/assets/build_character.py man     one of the two bodies with its clothes, hair, skins and all movements; then woman
tools/wb py tools/assets/build_character.py man hair:long01     only one part of it: body, hair, clothes, skins or strands, or a single style
docker run --rm --network none -v "$PWD:/game" --entrypoint blender wildborne-blender -b --disable-autoexec --python /game/tools/assets/decode_voice.py
tools/wb py tools/assets/build_voice.py         the voices, out of the recordings
tools/wb py tools/assets/build_audio.py         every sound
tools/wb py tools/assets/build_music.py         every piece of music
docker build -t wildborne-blender tools/docker/blender
tools/assets/animals.sh                         the animals
tools/wb py tools/assets/mend_uvs.py            faces that show only a line of their picture
tools/wb py tools/assets/share_pictures.py      one copy of every picture that models have in common
tools/wb import
tools/wb py tools/assets/texture_formats.py     how each picture is kept in graphics memory
tools/wb import
tools/wb shot res://tests/support/icon_studio.tscn    item icons
tools/wb import
```

## Where saves are

| System | Folder |
| --- | --- |
| Windows | `%APPDATA%\Godot\app_userdata\Wildborne` |
| macOS | `~/Library/Application Support/Godot/app_userdata/Wildborne` |
| Linux | `~/.local/share/godot/app_userdata/Wildborne` |
