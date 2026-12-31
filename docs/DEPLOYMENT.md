# Deployment

How a version is built, checked and published, and how it reaches the players. To open and change
the project, see [SETUP.md](SETUP.md).

## Publish a version

Raise `config/version` in `project.godot`, write what is new into `docs/RELEASE_NOTES.md` and push to `main`. The workflow in
`.github/workflows/release.yml` then runs every test, exports for all systems and lets every build play itself on a computer of its own:
Linux, Windows, macOS and an emulated Android phone. Only when all of them pass is the release published. GitHub often has no Mac free; one with an Apple chip and one with an Intel chip are asked, one has to pass and none may fail. The first line of the commit message
is what players read on the card. A push with a version that is out already publishes nothing.

To try all of that without publishing, push to a branch whose name begins with `check/`. The pictures and logs of each computer lie with the run on GitHub, under
*Artifacts*.

By hand: `tools/export.sh && tools/release.sh "What is new"` puts the same files into `builds/release`.

What a release consists of:

| File | For |
| --- | --- |
| `Wildborne-VERSION-windows.zip`, `-macos.zip`, `-linux.tar.gz`, `-android.apk` | New players |
| `wildborne-SYSTEM.pck` | The updater: the whole game file |
| `wildborne-SYSTEM.pieces` | The updater: checksums of its pieces, so that only new ones are downloaded |
| `update.json` | Running games: which version is the newest, what is new, and the checksums of the files above |

## Build it yourself

Install the 4.8 export templates once. In the editor: *Editor › Manage Export Templates*. For Docker:
`tools/get_templates.sh`, which downloads about 1 GB and checks it.

```
tools/export.sh                 Linux, Windows and macOS into builds/, then smoke-tests Linux
tools/export.sh linux           one platform: linux, windows, macos or android
tools/windows_check.sh          lets the Windows build play itself under Wine, about four minutes
WB_EXPORT=debug tools/export.sh linux    a debug build, which prints more
```

Any exported build can check itself. It opens the menu, starts a world, walks, saves, loads and prints PASS or
FAIL. It uses its own save folder.

```
Wildborne.x86_64 -- --smoke-test
Wildborne.exe -- --smoke-test
Wildborne.app/Contents/MacOS/Wildborne -- --smoke-test
```

`tools/start_check.sh NAME PROGRAM` does that twice on the computer it is run on, without a screen and drawing. `tools/emulator_check.sh` does it on an emulated
phone; it needs Android's emulator and a processor that can run it, so in practice it runs on GitHub.

`tools/update_check.sh NAME PROGRAM RELEASE` lets a debug build that takes itself for an older version (`WB_EXPORT=debug WB_VERSION=0.0.1 tools/export.sh`)
update itself with the files of a release, by reloading and by quitting. GitHub does it on Windows and macOS; a failure there is only a warning.
`tools/download_test.sh` tries the same here with pictures, for Linux and, with `WB_SYSTEM=windows`, under Wine.

## On an iPhone or iPad

`tools/xcode_project.sh` makes `builds/release/Wildborne-VERSION-xcode.zip`; the first time it needs `WB_IOS=1 tools/get_templates.sh`. The app itself can only be built on a Mac with Xcode.
An ordinary Apple ID is enough to try it on your own device. The game needs iOS 15 and a processor from 2018 or later (A12: iPhone XS, XR or newer).

1. Unpack it and open `Wildborne.xcodeproj` in Xcode.
2. *Xcode › Settings › Accounts*: add your Apple ID.
3. Choose the project *Wildborne* on the left, then *Signing & Capabilities*, and choose your name under *Team*. If Xcode says that the identifier is taken, change
   *Bundle Identifier* to something of your own.
4. Connect the iPhone by cable, unlock it, and tap *Trust*. On the phone, switch on *Settings › Privacy & Security › Developer Mode*; it restarts.
5. Choose the phone at the top of Xcode and press ▶. The first time, the phone refuses to open the app until you allow it under *Settings › General › VPN & Device Management*.

With a free Apple ID the app stops opening after seven days. Press ▶ again and it goes on, with all worlds. The sound follows the silent switch. There are no updates by themselves: make
a new project and run it over the old app.

## Signing

- **macOS:** the app is signed ad hoc and not notarised, so macOS blocks a downloaded copy until it is allowed
  under *Privacy & Security*. Removing that warning needs a paid Apple developer certificate.
- **Windows:** the program is not signed, so Windows warns once. Removing that warning needs a paid certificate too.
- **Android:** every package has to be signed, but with a key of one's own, which costs nothing. See below.

### The Android key

Android installs an update only when it carries the same key as the game before it. Otherwise the old game has to be removed first, and its worlds go with it. So there is one key
for ever:

1. `tools/new_android_key.sh` makes it, once, in `~/.config/wildborne`: `android.keystore` and `android.password`. It never overwrites one.
2. **Keep a copy of both files somewhere else.** Nobody can make them again. Whoever has them can publish updates for the game, so keep them private.
3. `tools/export.sh android` finds them there by itself. Another place: `WB_ANDROID_KEYSTORE` (the file) and `WB_ANDROID_KEYSTORE_PASSWORD`.
4. So that GitHub can sign as well, add two secrets to the repository under *Settings › Secrets and variables › Actions*:
   `ANDROID_KEYSTORE` with the output of `base64 -w0 ~/.config/wildborne/android.keystore`, and `ANDROID_KEYSTORE_PASSWORD` with the content of `android.password`.

Without these secrets a release simply has no Android file. The build runs in a second image with Debian's Android tools, which `tools/export.sh` makes by itself.

Every Android package is made from a changed copy of Godot's template (`tools/android_template.py`). The original does not say that the game sits out a change of the mobile network, and Android ends it then: at a border, with another SIM card, or on a
phone in its first minutes.

## How updates reach the players

There are two ways, with the same card in the game and the same switch in the settings, "Install new versions by itself".

### Of a downloaded game

Two seconds after the menu opens and then every half hour, the game asks GitHub's releases page for `update.json`, a small note
about the newest version. If it is newer, the game loads the list of its pieces, up to 64 KB each, and compares it with its own file. It writes the new file beside the old
one (`Wildborne.pck.part`), copying what it already has and downloading only the rest, over one line. From 0.7.0 to 0.9.0, two big versions, that was 46 of 235 MB; a small
correction takes less than one. If there is no usable list, or more than 70% is new, it downloads the whole file.

Either way it goes on where an earlier download was cut off, and the finished file has to match its SHA-256 checksum. Then the card appears. *Reload* saves, puts the new file in
place of the old one, restarts and goes on in the same save. Whoever just quits has the new version at the next start.

Nothing is sent but these requests. The program itself is not replaced, so a version made with another Godot has to be
downloaded afresh; the card says so and opens the page.

**On Android** a game may not replace itself. There the card says that a new version is out and opens the download page. Installed over the old one, it keeps all worlds.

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
