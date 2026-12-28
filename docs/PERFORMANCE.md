# Performance and compatibility

**No frame rate has been measured on real graphics hardware yet.** The development machine has no graphics card
and draws in software. Processor costs below are real measurements; frame rate targets are goals, not results.

## Targets

| Platform | Goal | State |
| --- | --- | --- |
| Desktop, mid-range graphics card, High, 1080p | 60 frames per second | Not measured |
| Laptop, integrated graphics, Low or Medium, 1080p | 30 or more | Not measured |
| Android, mid-range phone, Low | 30 | Not exported |

## Measured, version 0.1.0

On a server with 4 processor cores and no graphics card, 28 December 2026.

| What | Result |
| --- | --- |
| Building the 512 m world | about 0.7–1.0 s without drawing |
| Computing one terrain chunk (on worker threads) | 7.6 ms |
| Placing one chunk's resources | 2.3 ms |
| One physics step, player included | about 0.5 ms |
| Grass while standing still | under 0.01 ms per frame |
| Grass, planting one new tile | about 1 ms |
| Colliders of a new chunk | about 0.2 ms |
| Memory used by the engine, reported in play | about 170 MB, without graphics memory |
| Draw calls | about 430–560 |
| Triangles | about 0.7–1.0 million |

Two causes of stutter were found and removed in milestone 1. Boulder collision shapes took 50–170 ms each time a
new size came near, and are now prepared while loading. Grass made new graphics buffers all the time, and now
reuses a fixed set.

## What keeps it affordable

Batched drawing, simpler distant models, visibility distances, terrain detail levels, collision only near the
player, pooled grass and sounds, and four quality levels (`scripts/platform/graphics_quality.gd`) plus render scale.

## Compatibility

| Platform | Exported | Started | Smoke test |
| --- | --- | --- | --- |
| Linux x86-64 | Yes, 121 MB | Yes, with software graphics | **Passed** |
| Windows x86-64 | Yes, 148 MB | No | Not run |
| macOS, Intel and Apple silicon | Yes, 100 MB zip | No | Not run |
| Android arm64 | No, preset only | No | Not run |

Only Linux counts as working today. To check another computer, run the exported game with `-- --smoke-test`
(see [SETUP.md](SETUP.md)), then play with `info` in a debug build's F1 console to see the frame rate.
