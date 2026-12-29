# Controls

These are the usual keys and buttons. Every action except pause can have another key and another button, under *Settings, Keys*. A key that is
already taken swaps places, so nothing is ever left without one.

| Action | Keyboard and mouse | Controller |
| --- | --- | --- |
| Move | WASD or arrow keys | Left stick |
| Look | Mouse, or 2 4 6 8 on the number pad | Right stick |
| Sprint | Shift | Press left stick |
| Walk slowly | Alt | Tilt the stick a little |
| Walk on by itself; again, or forward or back, ends it | T | Left trigger |
| Jump | Space | A |
| Crouch | C or Ctrl | B |
| Gather, chop, break, pick up, drink, fill a bowl, tend a fire | E (hold to keep working) | X |
| Use the held item: eat, put on, place | Left mouse button | Right trigger |
| Bow and spear: aim, then shoot or throw | Hold the left mouse button, let go | Hold the right trigger, let go |
| Spear: thrust | Tap the left mouse button | Tap the right trigger |
| Fishing rod: cast, and pull when the float goes under | Left mouse button | Right trigger |
| Map | M | View (Back) |
| Mark the place where you stand | N | On the map |
| Mini map: nearer, further, off | V | In the settings |
| Guide: all chapters and steps | J | Start, then *Guide* |
| Journal: skills, pages, places, notes | K | Start, then *Journal* |
| Lie down where you stand | Z | Start, then *Lie down* |
| Backpack | Tab or I | Y |
| Crafting | Q | D-pad up |
| Choose a building part | B | D-pad left |
| Build (with a mallet in the hand) | Left mouse button | Right trigger |
| Turn the part | R | D-pad right |
| Take down or pack up what you made: walls, roofs, furniture, traps, cold fires | X | Press right stick |
| Drop the held item | G | D-pad down |
| Quick slots | 1–8 or mouse wheel | Shoulder buttons |
| **All controls, in the game** | H, or *Controls* in the menus | Start, then *Controls* |
| Pause, back | Esc | Start |

A guide leads from the first steps to a house, a garden, the hunt and the first cave. Its card stands at the left; J shows all chapters, skips or hides it.

In the backpack: drag to move, right-click to split, double-click to use or put on.

On the map: click empty land to set a marker, click a marker to change it, drag a chosen marker to move it. Drag the
map to look around, turn the wheel to come closer. With keys: WASD moves the map under a cross, + and − change the scale, E sets
or opens a marker at the cross. With a controller: right stick, shoulder buttons and X do the same. Esc or M closes the map; on a journey, it stops the
journey.

To hunt: stay low and downwind, aim for the chest, and follow tracks and blood. Cut up what you killed with E and a blade.
Set a snare on open land or a fish trap in shallow water and come back later.

To explore: walk up to what others left. E searches chests and sacks and takes pages. Found places are on the map, and those with a broken ring somebody only wrote about. Take a torch or a
lantern into a cave, and a second one for the way back.

For clean water: boil a bowl of water at a fire, or press E at a rain barrel or a well to drink and to fill bowls and skins. River and lake water is
safe only in small amounts. To look after a wound or a sprained ankle, hold a bandage, poultice or splint and use it.

To make a fire: craft a Campfire, take it in the hand and use it where the pale shape shows. Red means it does not
fit there. Then press E at the fire, add wood and light it with plant fibre or a torch. Cooking is on the same screen.
To build: craft a Mallet, press B and choose a part. It appears where you look: green fits, red does not, and the reason is
written beside it. Parts snap to what already stands. E opens doors, chests, benches and beds.

For a roof: stand inside, choose the roof and look up. The whole roof of the house shows, and every click lays one piece. R changes its shape: with gables,
sloping to all sides, or to one side. The gables at its ends are closed with the part *Gable*.

To take something down: look at it and press X. All it took comes back into your pack. Furniture, traps and cold fires need no tool; for a house the mallet comes out of the
pack by itself. If more would come down with it, that turns red and X asks for a second press. With *Take something down* in the build menu, a click does the same until you choose a part again.

## Easier to use

In the settings:

- **Press once instead of holding:** work and aim, sprint, walk slowly, each by itself. Work ends when it is done, with a second press, or when you walk away. A bow is drawn
  with one press and shot with the next. With *Walk on by itself*, the game can be played without holding any key.
- **Swap the sticks** of the controller.
- **Text** in three sizes, **strong contrast**, and **help with colours** for eyes that hardly see red, green or blue.
- **Describe sounds in words:** wolves, thunder, a bite on the line and more, with their direction.
- **Calm camera**, a **dot in the middle** and **no flashes**.

*Difficulty*, at the start of a game or in the pause menu, sets ten things one by one: hunger and thirst, sleep, cold, effort, injuries, healing, illness, whether
animals attack, food going bad and tools wearing out. Every change counts from then on.

Controller input is implemented, but it has only been tested through simulated actions, not with a real controller.
Touch controls are planned for milestone 9.

## Debug console

Debug builds and the editor open a console with **F1**. Release builds do not have it.

| Command | Effect |
| --- | --- |
| `season winter`, `weather rain` | Goes on to that season; holds that weather |
| `time 18:30` | Moves the clock forward to that hour |
| `day_length 2` | Real minutes per day (normally 120) |
| `give log 5`, `spawn stone 3`, `empty` | Backpack, ground, empty the backpack |
| `set hunger 40`, `set warmth 30`, `set rest 20`, `hurt 20`, `heal` | Needs and health |
| `fire` | A burning campfire in front of you |
| `build hut`, `build stone_hut`, `build hall` | A finished building in front of you; the hall has 315 parts |
| `sleep` | Sleep where you stand |
| `go 60 -40`, `go lake`, `go start` | Teleport |
| `find fir` | Teleport to the nearest loaded resource of that kind |
| `find snow` | Teleport to the nearest forest, grassland, wetland, mountains or snow |
| `animals`, `bring wolf 3` | What lives around you; puts a herd in front of you |
| `map` | Makes the whole land known |
| `regrow` | Lets thirty days go by |
| `info` | Seed, position, frame rate, draw calls, memory |
