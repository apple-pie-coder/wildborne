# Controls

| Action | Keyboard and mouse | Controller |
| --- | --- | --- |
| Move | WASD or arrow keys | Left stick |
| Look | Mouse | Right stick |
| Sprint | Shift | Press left stick |
| Walk slowly | Alt | Tilt the stick a little |
| Jump | Space | A |
| Crouch | C or Ctrl | B |
| Gather, chop, break, pick up, drink, tend a fire | E (hold to keep working) | X |
| Use the held item: eat, put on, place, fill a bowl at the water | Left mouse button | Right trigger |
| Backpack | Tab or I | Y |
| Crafting | Q | D-pad up |
| Choose a building part | B | D-pad left |
| Build (with a mallet in the hand) | Left mouse button | Right trigger |
| Turn the part | R | D-pad right |
| Take the aimed part down | X | Press right stick |
| Drop the held item | G | D-pad down |
| Quick slots | 1–8 or mouse wheel | Shoulder buttons |
| Pause, back | Esc | Start |

In the backpack: drag to move, right-click to split, double-click to use or put on.

To make a fire: craft a Campfire, take it in the hand and use it where the pale shape shows. Red means it does not
fit there. Then press E at the fire, add wood and light it with plant fibre or a torch. Cooking is on the same screen.
To build: craft a Mallet, press B and choose a part. It appears where you look: green fits, red does not, and the reason is
written beside it. Parts snap to what already stands. E opens doors, chests, benches and beds.

Controller input is implemented, but it has only been tested through simulated actions, not with a real controller.
Touch controls and rebinding are planned for milestones 9 and 8.

## Debug console

Debug builds and the editor open a console with **F1**. Release builds do not have it.

| Command | Effect |
| --- | --- |
| `time 18:30` | Moves the clock forward to that hour |
| `day_length 2` | Real minutes per day (normally 24) |
| `give log 5`, `spawn stone 3`, `empty` | Backpack, ground, empty the backpack |
| `set hunger 40`, `set warmth 30`, `set rest 20`, `hurt 20`, `heal` | Needs and health |
| `fire` | A burning campfire in front of you |
| `build hut`, `build stone_hut`, `build hall` | A finished building in front of you; the hall has 315 parts |
| `sleep` | Sleep where you stand |
| `go 60 -40`, `go lake`, `go start` | Teleport |
| `find fir` | Teleport to the nearest loaded resource of that kind |
| `find snow` | Teleport to the nearest forest, grassland, wetland, mountains or snow |
| `regrow` | Lets thirty days go by |
| `info` | Seed, position, frame rate, draw calls, memory |
