# Performance and compatibility

**No frame rate has been measured on real graphics hardware yet.** The development machine has no graphics card
and draws in software. Processor costs below are real measurements; frame rate targets are goals, not results.

## Targets

| Platform | Goal | State |
| --- | --- | --- |
| Desktop, mid-range graphics card, High, 1080p | 60 frames per second | Not measured |
| Laptop, integrated graphics, Low or Medium, 1080p | 30 or more | Not measured |
| Android, mid-range phone, Low | 30 | Not exported |

## Measured, version 0.2.0

On a server with 4 processor cores and no graphics card, 28 December 2026.

| What | Result |
| --- | --- |
| Starting a game, without drawing | about 2 s |
| Starting a game with distant land, High | 7.4 s |
| Planning an island | about 0.35 s |
| Computing one terrain chunk (on worker threads) | 26 ms |
| Placing one chunk's resources (on worker threads) | 13 ms |
| **Walking 2 km in a straight line at 30 m/s, High** | half of all frames below 0.03 ms, 99% below 1.6 ms, longest 4.3 ms, always ground underfoot |
| Memory during that walk | 205–214 MB, without graphics memory |
| One physics step, player included | about 1.0–1.2 ms, longest 4.1 ms |
| Grass while standing still | under 0.01 ms per frame |
| Grass, planting one new tile | about 1 ms |
| Following the player, colliders included | about 1.1 ms per 9 m |

The walk is measured with `tests/support/walk_profile.tscn`. It times the game's own work for the world on the main
thread, with graphics uploads but without drawing. Draw calls and triangles have not been counted again since the
island was added.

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
| Linux x86-64 | Yes, 125 MB | Yes, with software graphics | **Passed** |
| Windows x86-64 | Yes, 152 MB | No | Not run |
| macOS, Intel and Apple silicon | Yes, 104 MB zip | No | Not run |
| Android arm64 | No, preset only | No | Not run |

Only Linux counts as working today. To check another computer, run the exported game with `-- --smoke-test`
(see [SETUP.md](SETUP.md)), then play with `info` in a debug build's F1 console to see the frame rate.
