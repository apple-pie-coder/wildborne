# Setup and reproducible builds

## With Godot installed

1. Install **Godot 4.8 stable**, the standard build. The .NET build is not needed.
2. Open `project.godot`. Assets are imported on the first start.
3. Press F5.

## With Docker only

```
docker build -t wildborne-dev tools/docker
tools/wb import
tools/test.sh
```

The image holds Godot 4.8 (checked against its published SHA-512), a virtual screen, a software graphics
driver and Python with NumPy and Pillow. Godot's own user folder is kept in `.cache/home`.

## Export a build

Install the 4.8 export templates once. In the editor: *Editor › Manage Export Templates*. For Docker, download
`Godot_v4.8-stable_export_templates.tpz` from the godotengine/godot-builds release page, check its SHA-512, and
unpack the files of its `templates/` folder into `.cache/home/.local/share/godot/export_templates/4.8.stable/`.

```
tools/export.sh                 Linux, Windows and macOS into builds/, then smoke-tests Linux
tools/export.sh linux           one platform
WB_EXPORT=debug tools/export.sh linux    with the F1 debug console
```

Any exported build can check itself. It opens the menu, starts a world, walks, saves, loads and prints PASS or
FAIL. It uses its own save folder.

```
Wildborne.x86_64 -- --smoke-test
Wildborne.exe -- --smoke-test
Wildborne.app/Contents/MacOS/Wildborne -- --smoke-test
```

- **macOS:** the app is signed ad hoc and not notarised, so macOS blocks a downloaded copy until it is allowed
  under *Privacy & Security*. A public release needs an Apple developer certificate.
- **Android:** the preset exists but has not been exported. It needs a Java SDK, the Android SDK and a signing key.

## Rebuild the assets

The finished assets are part of the project, so this is only needed to change them.

```
tools/wb py tools/assets/fetch.py               Poly Haven sources, each checked by MD5
tools/wb py tools/assets/fetch_character.py     MakeHuman sources, pinned
tools/wb py tools/assets/build_nature.py        trees, plants, rocks, items, ground
tools/wb py tools/assets/build_building.py      walls, roofs, furniture
tools/wb py tools/assets/build_character.py     the survivor and all animations
tools/wb py tools/assets/build_audio.py         every sound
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
