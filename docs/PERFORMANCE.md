# Performance and compatibility

**No frame rate has been measured on real graphics hardware yet.** The development machine has no graphics card
and draws in software. Processor costs below are real measurements; frame rate targets are goals, not results.

## Targets

| Platform | Goal | State |
| --- | --- | --- |
| Desktop, mid-range graphics card, High, 1080p | 60 frames per second | Not measured |
| Laptop, integrated graphics, Low or Medium, 1080p | 30 or more | Not measured |
| Android, mid-range phone, Low | 30 | Not measured; plays in an emulator |

### What a level may cost

A frame rate cannot be measured without a graphics card, but what the card is asked to do can. `tests/support/budget_profile.tscn`
visits a start, a forest, a wetland, a river, a height, the seashore, a forest of kelp under water and a home with fire, deer and wolves, looks into all four directions, and fails when
a level draws or stores more than its budget. Measured for 1.9.0, every level at all eight places:

| Level | Draw calls | Million triangles | Graphics memory for the world | For the picture itself |
| --- | --- | --- | --- | --- |
| Low, phone, 1200×540 | 1168 of 1500 | 0.82 of 1.0 | 395 of 400 MB | 15 of 20 MB |
| Medium, phone, 1200×540 | 1331 of 2200 | 1.42 of 2.0 | 402 of 500 MB | 15 of 20 MB |
| Medium, computer, 1080p | 1806 of 2200 | 1.68 of 2.0 | 491 of 500 MB | 92 of 120 MB |
| High, computer, 1080p | 2278 of 2800 | 2.51 of 3.0 | 542 of 560 MB | 109 of 120 MB |
| Ultra, computer, 1080p | 2978 of 3800 | 3.52 of 4.5 | 653 of 760 MB | 109 of 120 MB |

The budget for Medium was 470 MB until 1.6.0. It was only ever measured at some of the places, and a tour of wetland, river, height and kelp on a computer already took 476 MB there. The new look adds 9 MB to that. The roofs and windows of 1.8.0 add 8 MB on every level, after the shadow meshes of all parts of houses, which
the engine never used, were left out (7 MB). The people of 1.9.0 need 2 MB less than the one before, because only the skin, hair and clothes that are seen are loaded. An interface enlarged to 130 % takes 45 MB more on a computer; these figures are for the usual size.

Twenty-four animals of one's own beside thirty wild ones cost 0.98 ms per frame of script instead of 0.85 without them, and an hour of their life 1.9 ms (`wildlife_profile`).

Shared pictures, smaller coats for wolf and fox and a smaller shadow sheet for fires took 68 MB from Low. Of what is left there, about
165 MB are pictures (`tests/support/memory_profile.tscn` lists them), 36 MB are models, and most of the rest belongs to the engine.
Memory without the graphics card stays near 230 MB, see below.

## Measured, versions 0.4.0 and 0.5.0

On a server with 4 processor cores and no graphics card, 28 and 29 December 2026. Animals and map were measured for 0.5.0, the rest for 0.4.0 or before.

| What | Result |
| --- | --- |
| Starting a game, without drawing | about 2 s |
| Starting a game with distant land, High | 7.3 s |
| Planning an island | about 0.35 s |
| Computing one terrain chunk (on worker threads) | 26 ms |
| Placing one chunk's resources (on worker threads) | 13 ms |
| **Walking 1.2 km in a straight line at 40 m/s, High** | half of all frames below 0.04 ms, 99% below 1.75 ms, longest 4.5 ms, always ground underfoot |
| Memory during that walk | 224–230 MB, without graphics memory |
| **House of 315 parts:** putting one in | mean 2.1 ms, longest 3.2 ms |
| Taking one down | mean 2.1 ms, longest 3.1 ms |
| Planning a foundation (other parts below 0.5 ms) | mean 2.5 ms, longest 4.4 ms |
| Measuring the room | 0.45 ms, only after a change |
| Drawing the house for the first time, making it solid | 3.4 ms and 1.1 ms |
| A physics step beside it | no difference: longest 3.4 ms with the house, 4.4 ms without |
| **Thirty animals,** calm or all running, bones and drawing data included | 0.8–1.0 ms per frame, against 0.15–0.23 ms without any; 99 of 100 frames cost 2.0 ms or less |
| Finding homes for all animals of an island, on another thread | about half a second, once per start |
| Measuring a new island for the map, on other threads | 3.4 s, once per world; 2.5 MB on disk, then 5 ms |
| A stroke with the spade, High, measured for 1.2.0 | planning it 2.3 ms, longest 3.2 ms; putting the new ground in place 3.3 ms, longest 6.3 ms, one frame later |
| One physics step, player included | about 1.0–1.2 ms, longest 4.1 ms |
| Grass while standing still | under 0.01 ms per frame |
| Grass, planting one new tile | about 1 ms |
| Following the player, colliders included | about 1.1 ms per 9 m |

The walk is measured with `tests/support/walk_profile.tscn`. It times the game's own work for the world on the main
thread, with graphics uploads but without drawing. The house is measured with `tests/support/building_profile.tscn`,
standing beside it, with the colliders in place, the animals with `tests/support/wildlife_profile.tscn`. The rows below the house were measured for 0.1.0 and 0.2.0 and
not repeated.

Measured for 0.8.0, on the same machine:

| What | Result |
| --- | --- |
| Planning the places of an island and the ways to them (on a worker thread, while loading) | about 0.7 s |
| Models and solid shapes of all places, prepared while loading | about 0.1 s |
| Showing a place, then making it solid | 0.1–0.3 ms each |
| Looking for places, chests and pages around the player | 0.02 ms |

Without that preparation, the first cave cost up to 24 ms in one frame.

A burning fire adds one shadow-casting light, three small particle systems and roughly 100 draw calls near it. With software drawing it
made no clear difference to the time of a frame. That says little about a real graphics card.

Two causes of stutter were found and removed in milestone 1. Boulder collision shapes took 50–170 ms each time a
new size came near, and are now prepared while loading. Grass made new graphics buffers all the time, and now
reuses a fixed set.

## What keeps it affordable

Land is loaded in 64 m chunks, worked out on other threads and added within 1.5 ms per frame. Beyond them stand a
coarse model of the whole island and simple trees. Batched drawing, simpler distant models, visibility distances, terrain detail levels, collision only near the
player, pooled grass and sounds, and four quality levels (`scripts/platform/graphics_quality.gd`) plus render scale.

## Compatibility

| Platform | Exported | Started | Smoke test |
| --- | --- | --- | --- |
| Linux x86-64 | Yes, 412 MB | Yes, with software graphics | **Passed** |
| Windows x86-64 | Yes, 440 MB | Under Wine with software graphics; on a Windows computer of GitHub without a graphics card | **Passed** under Wine with finger controls, see LIMITATIONS.md; 1.8.0 passed on GitHub |
| macOS, Intel and Apple silicon | Yes, 324 MB zip | Not here, but on Macs of GitHub | 1.8.0 **passed** there, 1.9.0 not run yet |
| Android arm64 | Yes, 360 MB, for tests | Not here, but in an emulator of GitHub | 1.8.0 **passed** there, 1.9.0 not run yet |
| iPhone and iPad | As an Xcode project, 228 MB zip | Not here; needs a Mac with Xcode | Its game file passed on Linux, without a screen |

Only Linux counts as working today; Windows is close. To check another computer, run the exported game with `-- --smoke-test`
(see [DEPLOYMENT.md](DEPLOYMENT.md#build-it-yourself)), then type `info` into the cheat console (F1) to see the frame rate.
