# Development log

## 29 December 2026: places, caves, skills, copper and leather, version 0.8.0 (milestone 7)

**Built.** Fourteen kinds of places, about 105 on each island, placed by the seed; caves and mines that are walked into without loading; chests, 21 pages with the story of
the *Alder Wren*, rumours on the map; six skills; fifteen recipes to learn, each in two ways; clay, kiln, pots, charcoal, leather, tallow, copper, a lantern, clothes for hands
and feet; a journal with notes; paintings in a cave; silence as a warning; a guide chapter about exploring. Save version 8.

**Decided.** Pages belong to kinds of places and come in order, so none can be missed. What an old game built wins over new places. Skills only grow and start where everybody
was before.

**Found on the way.** The test of ten islands found places too close together, a cave that opened into water and a cairn on a peak nobody can climb; now a way on foot is
part of the plan. Walking up the watchtower showed that its flights turned the wrong way and that the last landing was too low for a head: pictures had not shown it. Chests were
low enough to step onto. The guide hardly ever noticed that somebody read tracks, since 0.6.0. The first cave cost 24 ms in one frame, and is now prepared while loading.

**Last test run, `tools/test.sh`:** 318 tests passed, 0 failed.

| Suite | Tests |
| --- | --- |
| Units | 174 |
| Building | 11 |
| Caves | 3 |
| Crafting | 13 |
| Downloads | 10 |
| Exploring | 10 |
| Gardening | 5 |
| Gathering | 8 |
| Guide | 7 |
| Hunting | 7 |
| Map | 11 |
| Player | 6 |
| Saving | 6 |
| Screens | 14 |
| Streaming | 5 |
| Updates | 9 |
| Water | 7 |
| Wildlife | 12 |

## 29 December 2026: water, food and injuries, version 0.7.0 (second part of milestone 6)

**Built.** Tainted and clean water with rain barrel, well, waterskin and boiling; an illness of the stomach; food that ages by the warmth of its place, in the
backpack, chests, fires and on the ground; what one eats changes healing and stamina; bleeding wounds, infection, sprained ankles and their cures; signs
for all of it above the needs; seasons of a chosen length; snow on furniture; tracks that rain washes away; a last guide chapter about staying healthy. Save version 7.

**Decided.** Tainted water adds up instead of striking by chance, so that it can be learnt. Illness weakens but never kills alone. Reeds stay a plant of the
wetlands, and the guide leads there.

**Found on the way.** The guide of 0.6.0 sent people looking for reeds beside the lake, where none grow: a test of a whole year noticed that the nearest stand is 600 m away.
A rain barrel ran dry in a dry winter and now fills faster. The filled waterskin had pushed the meals from the top of the food recipes.

**Last test run, `tools/test.sh`:** 288 tests passed, 0 failed.

| Suite | Tests |
| --- | --- |
| Units | 158 |
| Building | 11 |
| Crafting | 12 |
| Downloads | 10 |
| Gardening | 5 |
| Gathering | 8 |
| Guide | 7 |
| Hunting | 7 |
| Map | 11 |
| Player | 6 |
| Saving | 6 |
| Screens | 14 |
| Streaming | 5 |
| Updates | 9 |
| Water | 7 |
| Wildlife | 12 |
## 29 December 2026: guide, weather, farming, crafting screen, version 0.6.0 (first part of milestone 6)

**Built, asked for by the owner.** A guide from the first step to a house, a garden and the hunt; a mini map; fires nobody can walk through; easier filling of
bowls; lying down anywhere; a new crafting screen that shows what is made from what and makes the parts too; animations for making and building instead
of a bar; a day of two real hours without a setting.

**Built for milestone 6.** Weather and seasons that are seen and heard, rain on fires and gardens, farming with three crops and berry bushes. Save version 6.

**Decided.** With a two-hour day everything alive would nearly stand still, so there are two times: the clock and lived time (`WorldClock`). A 20-hour day was
tried on paper and dropped by the owner.

**Found on the way.** The mini map had taken the key that marks the place one stands at. It moved to V, and a test now refuses two actions on one key.

## 29 December 2026: help in the game, version 0.5.1

**Built,** after the owner found no help anywhere: a screen with all controls and a page about the first day (H, main menu, pause menu), a card with first steps
that ticks itself off, and a line about how the thing in the hand is used.

**Found on the way.** The release workflow on GitHub ran for the first time and published 0.5.0 without a fault.

## 29 December 2026: milestone 5, version 0.5.0

**Built.** Seven kinds of animals with senses, moods, herds, tracks and blood, counted for the whole island and given bodies near the player; spear,
bow, arrows, fishing rod, snare, fish trap, cutting up, roasting and drying, fur bedroll; wolves at night that fear fire. Asked for by the owner: a map that
fills in, markers with name, sign and colour, a compass, following and travelling; downloads that update themselves from GitHub releases. Also a
credits screen with every licence, a workflow that tests, exports and publishes a new version, save version 5.

**Last test run, `tools/test.sh`:** 223 tests passed, 0 failed.

| Suite | Tests |
| --- | --- |
| Units | 123 |
| Building | 11 |
| Crafting | 9 |
| Downloads | 10 |
| Gathering | 8 |
| Hunting | 7 |
| Map | 11 |
| Player | 6 |
| Saving | 5 |
| Screens | 9 |
| Streaming | 5 |
| Updates | 9 |
| Wildlife | 10 |

`tools/download_test.sh`: an exported Linux game updated itself to a newer export, once by reloading and once by quitting; both passed.

**Exports.** Linux, Windows and macOS were exported. The Linux release build passed the smoke test, which now also meets deer, draws the map
and finds a marker again after loading. The other two were not started.

**Problems worth remembering**

- Released Godot programs refuse `--main-pack` and `--path`. A game that wants to update itself has to replace its own `.pck`.
- `HTTPClient` hands out the headers of an answer only once.
- Tests at a fixed frame rate run faster than the clock. Work on other threads has to be waited for in real time.
- An empty folder for the user's files hides nothing: a test that only passed with a filled cache failed there.
- Footprints smaller than a few pixels vanish without mipmaps, and dark prints on dark ground need a lighter rim.

## 29 December 2026: updates, version 0.4.1

**Built.** A game that runs from its Git clone notices a new push, installs and checks it in a side folder, says so on a small
card, and on Reload saves, switches, restarts in the same window place and goes on in the same save. A switch in the settings. A full list of known limitations.

**Last test run, `tools/test.sh`:** 151 tests passed, 0 failed. `tools/update_test.sh`: from the menu and from a running game, both passed.

**Found on the way.** Two test games at once used up the development machine's 8 GB, so test programs now run inside a memory limit.

## 28 December 2026: milestone 4, version 0.4.0

**Built.** Seventeen building parts in timber and stone on a grid per building, with support, a preview that says why
something does not fit, a warning before other parts fall, full refunds and stone in the place of timber; doors that
open away from you; shelter measured from the parts, and rooms warmed by a fire; chest, storage basket, workbench,
drying rack, reed mat and bed; rest as a fifth need and sleep through the night; boards, cut stone, dried berries and nettles, nettle tea; a mallet;
new sounds; brighter rooms by day; steps up to 45 cm without a jump; save version 4.

**Last test run, `tools/test.sh`:** 142 tests passed, 0 failed.

| Suite | Tests |
| --- | --- |
| unit | 89 |
| test_building | 11 |
| test_crafting | 9 |
| test_player | 6 |
| test_gathering | 8 |
| test_saving | 5 |
| test_screens | 9 |
| test_streaming | 5 |

**Exports.** Linux, Windows and macOS were exported. The Linux release build passed the smoke test, which now also
builds a hut, fills a chest and finds both after loading. The other two were not started.

**Problems worth remembering**

- Searching only the cells near the end of the view misses what one looks at. The planner follows the whole line of sight.
- Floors level with the tops of walls flicker. The boards are drawn 12 mm higher.
- Things under a roof must not mirror the sky, or they shine blue.
- The engine's figure for physics time is the longest step of the last second, so a measurement has to wait first.
- The smoke test printed PASS and "took too long" together, and the export script saw only the first. Any FAIL now counts.
- An exported game compiles its shaders again in an empty home folder, which takes two minutes in software. The smoke
  test keeps that cache between runs.

## 28 December 2026: milestone 3, version 0.3.0

**Built.** Eighteen recipes as data and a queue for hands and stations; stone knife, axe and pickaxe; campfire with
fuel, tinder, flames, light and cooking; torch; bowls and boiled water; six cooked foods and drinks; hat, cape and pack basket, worn
and visible; warmth, wetness and air temperature; breakable boulders; crafting and campfire screens; worn row in the
backpack; save version 3. Water has a faint sheen at night. Screens now fit the window at every interface size: before, the crafting screen
and the list of saves were cut off at the largest.

**Last test run, `tools/test.sh`:** 112 tests passed, 0 failed.

| Suite | Tests |
| --- | --- |
| unit | 73 |
| test_crafting | 9 |
| test_player | 6 |
| test_gathering | 8 |
| test_saving | 5 |
| test_screens | 6 |
| test_streaming | 5 |

**Exports.** Linux, Windows and macOS were exported. The Linux release build passed the smoke test, which now also
makes a cord, lights a fire and finds it burning after loading. The other two were not started.

**Problems worth remembering**

- Keep the real pieces of wood in a fire, not only the minutes. Otherwise taking it apart can create wood.
- A shader that places its own vertices needs `skip_vertex_transform`, or they are moved twice.
- Jumping the clock in a photo script burns down every fire on the island.
- The smoke test ran out of time because software drawing drew the world behind the loading screen. It now draws
  only where that proves something.
- Release builds hold back their output unless they run in a terminal (`docker run -t`).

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
