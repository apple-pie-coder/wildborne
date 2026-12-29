# Deployment

How a version is built, checked and published, and how it reaches the players. To open and change
the project, see [SETUP.md](SETUP.md).

## Publish a version

Raise `config/version` in `project.godot`, write what is new into `docs/RELEASE_NOTES.md` and push to `main`. The workflow in
`.github/workflows/release.yml` then runs every test, exports for all three systems, plays the Linux build and publishes the release;
the first line of the commit message is what players read on the card. If anything fails, nothing is published. A push
with a version that is out already publishes nothing.

By hand: `tools/export.sh && tools/release.sh "What is new"` puts the same files into `builds/release`.

## Build it yourself

Install the 4.8 export templates once. In the editor: *Editor › Manage Export Templates*. For Docker:
`tools/get_templates.sh`, which downloads about 1 GB and checks it.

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

## Signing

- **macOS:** the app is signed ad hoc and not notarised, so macOS blocks a downloaded copy until it is allowed
  under *Privacy & Security*. Removing that warning needs a paid Apple developer certificate.
- **Windows:** the program is not signed, so Windows warns once. Removing that warning needs a paid certificate too.
- **Android:** `tools/export.sh android` makes an APK and signs it with a test key that it creates in `.cache/android`. Android installs
  an update only when it carries the same key as the game before it, so a public version needs one lasting key, kept outside
  the repository: `WB_ANDROID_KEYSTORE` names the file and `WB_ANDROID_KEYSTORE_PASSWORD` holds its password. The build runs in a second
  image with Debian's Android tools, which `tools/export.sh` makes by itself.

## How updates reach the players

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
