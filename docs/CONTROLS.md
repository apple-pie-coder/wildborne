# Controls

| Action | Keyboard and mouse | Controller |
| --- | --- | --- |
| Move | WASD or arrow keys | Left stick |
| Look | Mouse | Right stick |
| Sprint | Shift | Press left stick |
| Walk slowly | Alt | Tilt the stick a little |
| Jump | Space | A |
| Crouch | C or Ctrl | B |
| Gather, chop, pick up, drink | E (hold to keep working) | X |
| Use the held item | Left mouse button | Right trigger |
| Backpack | Tab or I | Y |
| Drop the held item | G | D-pad down |
| Quick slots | 1–8 or mouse wheel | Shoulder buttons |
| Pause, back | Esc | Start |

In the backpack: drag to move, right-click to split, double-click to use.
Controller input is implemented, but it has only been tested through simulated actions, not with a real controller.
Touch controls and rebinding are planned for milestones 9 and 8.

## Debug console

Debug builds and the editor open a console with **F1**. Release builds do not have it.

| Command | Effect |
| --- | --- |
| `time 18:30` | Moves the clock forward to that hour |
| `day_length 2` | Real minutes per day (normally 24) |
| `give log 5`, `spawn stone 3`, `empty` | Backpack, ground, empty the backpack |
| `set hunger 40`, `hurt 20`, `heal` | Needs and health |
| `go 60 -40`, `go lake`, `go start` | Teleport |
| `find fir` | Teleport to the nearest loaded resource of that kind |
| `find snow` | Teleport to the nearest forest, grassland, wetland, mountains or snow |
| `regrow` | Lets thirty days go by |
| `info` | Seed, position, frame rate, draw calls, memory |
