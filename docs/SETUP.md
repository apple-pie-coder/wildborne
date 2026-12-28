# Setup and reproducible builds

## Just play

Download the archive for your system from the [releases page](https://github.com/apple-pie-coder/wildborne/releases/latest),
unpack it into a folder of your own and start `Wildborne`. Nothing else is needed, and the game keeps itself up to date from then on.

- **Windows:** the program is not signed, so Windows warns once. Choose *More info*, then *Run anyway*.
- **macOS:** move the app out of the download folder first. macOS blocks it at first; allow it under *System Settings, Privacy & Security*.
- **Linux:** `tar -xf Wildborne-*-linux.tar.gz && Wildborne/Wildborne.x86_64`

Only the Linux version has been started and tested so far.

## With Godot installed

1. Install **Godot 4.8 stable**, the standard build. The .NET build is not needed.
2. Open `project.godot`. Assets are imported on the first start.
3. Press F5.

To receive updates in the game, get the folder with `git clone` rather than as a ZIP file.

## Updates

There are two ways, with the same card in the game and the same switch in the settings, "Install new versions by itself".

### Of a downloaded game

Two seconds after the menu opens and then every half hour, the game asks GitHub's releases page for `update.json`, a small note
about the newest version. Is it newer, the game file for this system is downloaded beside the old one (`Wildborne.pck.part`), going on where an
earlier download was cut off, and compared with its SHA-256 checksum. Then the card appears. *Reload* saves, puts the new file in
place of the old one, restarts and goes on in the same save. Whoever just quits has the new version at the next start.

Nothing is sent but the two requests. The program itself is not replaced, so a version made with another Godot has to be
downloaded afresh; the card says so.

### Of a Git clone

While the game runs from its Git clone, it looks for a new push two seconds after the menu opens and then every two minutes.

1. It downloads the push with `git fetch`, using the access Git already has on this computer. The game holds no password
   and never asks for one. If Git would have to ask, nothing happens.
2. It unpacks it into `.cache/update`, lets Godot import what changed and starts it once without a window. A version that shows
   an error is not offered.
3. A card says "Update installed". In the menu it has a Reload button; while playing it only shows for a few seconds, and
   the button waits in the pause menu. "Later" hides the card until the next push.
4. Reload saves the game, moves the folder to the new version (`git merge --ff-only`), restarts and goes on in the same save.

Your own work is safe: if the push touches files that you changed, or you have commits of your own, the update is left out
and the card says why. Nothing is ever overwritten or merged by itself. Settings, "Install new versions by itself", turns all of this off.

It needs Git (tried with version 2.47), a branch that follows a remote branch, and a remote that opens without typing a password (an SSH key
without a question, or a credential helper). The version that brings the updater has to be pulled by hand, once. If the Godot editor has the project open, it
notices the changed files and may ask to load them again.

## With Docker only

```
docker build -t wildborne-dev tools/docker
tools/wb import
tools/test.sh
```

The image holds Godot 4.8 (checked against its published SHA-512), a virtual screen, a software graphics
driver and Python with NumPy and Pillow. Godot's own user folder is kept in `.cache/home`.

## Export a build

Install the 4.8 export templates once. In the editor: *Editor › Manage Export Templates*. For Docker:
`tools/get_templates.sh`, which downloads about 1 GB and checks it.

```
tools/export.sh                 Linux, Windows and macOS into builds/, then smoke-tests Linux
tools/export.sh linux           one platform
WB_EXPORT=debug tools/export.sh linux    with the F1 debug console
```

### Publish a version

Raise `config/version` in `project.godot`, write what is new into `docs/RELEASE_NOTES.md` and push to `main`. The workflow in
`.github/workflows/release.yml` then runs every test, exports for all three systems, plays the Linux build and publishes the release;
the first line of the commit message is what players read on the card. If anything fails, nothing is published. A push
with a version that is out already publishes nothing.

By hand: `tools/export.sh && tools/release.sh "What is new"` puts the same files into `builds/release`.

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
tools/wb py tools/assets/fetch_animals.py       animal sources, each checked by SHA-256
docker build -t wildborne-blender tools/docker/blender
tools/assets/animals.sh                        the animals
tools/wb py tools/assets/build_hunt.py          weapons, traps, tracks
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
