# Development log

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
