# Development log

## 28 December 2026: milestone 2, version 0.2.0

**Built.** An island generator with climate, five biomes, rivers, lakes and a coast; streaming of chunks, distant land
and forests; generator versions and save version 2; reeds, dead trees and scrub; steps on snow and mud; region names;
`find` for biomes. The walk was replaced after the user said it looked like a robot: standing, walking,
running, sprinting and the crouched walk are now recorded from people, the body leans into turns, and speeding up
takes a moment longer. Shadows by day and the whole night are brighter.

**Last test run, `tools/test.sh`:** 84 tests passed, 0 failed.

| Suite | Tests |
| --- | --- |
| unit | 55 |
| test_player | 6 |
| test_gathering | 8 |
| test_saving | 5 |
| test_screens | 5 |
| test_streaming | 5 |

**Exports.** Linux, Windows and macOS were exported. The Linux release build passed the smoke test. The other two were not
started.

**Problems worth remembering**

- Hollows on a coarse grid flood into square lakes. Keep only deep ones and let the shore follow the real land.
- A river may not drain the lake it runs into. Raise the river there instead.
- After a teleport the player stands nowhere until the ground was touched, or an autosave can slip in while swimming.
- A photo run that is stopped leaves the old pictures. `tools/photos.sh` now removes them first.
- New sounds go at the end of `build_audio.py`, or the random numbers of all others change.

## 28 December 2026: milestones 0 and 1, version 0.1.0

**Inspection.** The workspace held no game project, engine or assets. The project was started from an empty folder,
and nothing existing was changed.

**Built.** World generation, player, camera, animation, gathering, backpack, survival, day and night, sound, HUD,
menus, saves, settings, debug console, smoke test, asset scripts, tests, exports for three systems.

**Last test run, `tools/test.sh`:** 70 tests passed, 0 failed.

| Suite | Tests |
| --- | --- |
| unit | 46 |
| test_player | 6 |
| test_gathering | 8 |
| test_saving | 5 |
| test_screens | 5 |

**Exports.** Linux, Windows and macOS were exported. The Linux release build passed the smoke test. The other two were not
started, because no such computer was available.

**Problems worth remembering**

- Vertex colours in a glTF file tint the material. Only foliage may carry them.
- Setting anchors in code keeps the old offsets. Use `set_anchors_and_offsets_preset`.
- Making convex collision shapes is slow. Do it while loading, once per model.
- Setting the parts of a graphics batch one by one is slow. Write the whole buffer at once and keep its size.
- With software drawing, one frame can take more than half a second. Switch 3D drawing off while waiting, before
  suspecting the game.
