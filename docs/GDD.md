# Game design

## The game in one paragraph

You wake beside a mountain lake with almost nothing. There is no story to rush through and nobody to rescue. You
learn the island, meet your needs, turn what grows and lives there into tools, food and shelter, and slowly travel
further. The world keeps its own time, and you live in it.

## Pillars

1. **A place, not a level.** Light, weather, plants and animals follow their own rules, whether you watch or not.
2. **Every need has several answers.** Thirst can be met at the lake, by berries, or later by rain and wells.
3. **Your marks stay.** A felled tree is still felled when you return, and a clearing stays a clearing until it regrows.
4. **Quiet interface.** Needs sit in a corner. Everything else appears only when it matters.

**Look:** believable materials, light and proportions; no cartoon shapes. **Sound:** wind, water, birds and
footsteps carry the mood. Everything is original or openly licensed.

## The loop

- **Minutes:** look around, gather, drink, eat, watch your stamina.
- **A day:** plan the daylight, stock up, be somewhere sensible at night.
- **Weeks (from milestone 4):** shelter, stores, fields, animals, seasons.
- **Exploration (from milestone 7):** regions, caves, ruins, new techniques.

## What is in version 0.3

### Needs

All values run from 0 to 100. The numbers are in `data/rules/`, one file per difficulty.

| Per in-game hour | Wanderer | Settler | Hardened |
| --- | --- | --- | --- |
| Hunger lost at rest | 1.4 | 2.4 | 3.4 |
| Thirst lost at rest | 2.1 | 3.6 | 5.2 |
| Health lost while starving | 2 | 4 | 7 |
| Health lost while dehydrated | 4.5 | 9 | 14 |
| Health regained | 5 | 3 | 1.6 |

- Effort multiplies hunger and thirst: walking 1.15, running 1.6, sprinting 2.4.
- Wounds heal only while hunger and thirst are both above 50.
- Below 25, a need weakens you and lowers the most stamina you can have.
- Sprinting, swimming, jumping and chopping use stamina. If it runs out, you must recover to 20 before sprinting.
  If it runs out while swimming, you start to drown.
- Falls hurt above a landing speed of 9.5 metres per second.

### Time

A day lasts 24 real minutes and a new game starts at 08:00. The sun rises at 6 and sets at 20. Mist gathers around
dawn, crickets sing at night.

### Country

New games take place on an island about 7 km across. Forest, grassland, wetland, mountains and snow follow from
height, warmth and moisture. Rivers run from the hills to the lakes and the sea.

### Warmth

The air is warmest at 15:00 and coldest at 03:00, ten degrees apart, and colder high up and in the north. Below a
felt 9 °C you lose 0.9 warmth per hour and degree; at zero, the cold kills slowly. Clothes add degrees, soaked clothes take
away ten and insulate badly. A fire adds 30 °C within five metres. Moving warms a little, hot food at once.

### Resources

| Resource | Needs | Gives | Grows back |
| --- | --- | --- | --- |
| Fir | Axe, 8 strokes | 3–4 logs, 2–4 sticks | No |
| Alder | Axe, 6 strokes | 2–3 logs, 3–5 sticks | No |
| Boulder | Pickaxe, 6 strokes | 5–8 stones | No |
| Berry bush | Hands | 3–6 berries | 3 days |
| Nettles | Hands | 2–4 plant fibre, 2–4 nettle leaves | 4 days |
| Reeds | Hands | 2–4 reeds, sometimes a root | 5 days |
| Fallen branch | Hands | Sticks | 5 days |
| Loose stone | Hands | Stone | No |

Ferns are scenery.

### Making things

Times are in-game minutes; one takes a real second. Everything can be made from the start.

| Makes | From | Tool | Time | Use |
| --- | --- | --- | --- | --- |
| Cord | 3 plant fibre | | 3 | Binds tools and clothes |
| 2 stone flakes | 1 stone | | 4 | Blades |
| Stone knife | 1 flake, 1 stick, 1 cord | | 8 | Tool for bowls, cape and basket, 60 uses |
| Stone axe | 1 stone, 2 sticks, 2 cords | | 14 | Fells faster than the hatchet, 120 strokes |
| Stone pickaxe | 2 stones, 2 sticks, 2 cords | | 16 | Breaks boulders, 90 strokes |
| Campfire | 6 stones, 5 sticks, 2 plant fibre | | 10 | Warmth, light, cooking |
| 4 firewood | 1 log | Axe | 8 | Burns 45 minutes each |
| Torch | 1 stick, 4 plant fibre | | 5 | Light in the hand; lights fires |
| Reed hat | 8 reeds, 1 cord | | 16 | +2 °C |
| Reed cape | 20 reeds, 4 cords | Knife | 30 | +7 °C |
| Pack basket | 16 reeds, 4 sticks, 3 cords | Knife | 28 | Carry 12 kg more |
| 2 wooden bowls | 1 log | Knife | 16 | Filled at any fresh water |
| Bandage | 8 plant fibre | | 8 | Health +30 |

A fire holds up to 12 hours of fuel: log 150 minutes, firewood 45, stick 9, reed 4, cord 2, plant fibre 1.

### Food and drink

| Food | From, at the fire | Time | Hunger | Thirst | Warmth | Also |
| --- | --- | --- | --- | --- | --- | --- |
| Wild berries | | | 5 | 3 | | |
| Dried meat | | | 22 | | | Stamina +10 |
| Nettle leaves, raw | | | 2 | | | Health −3 |
| Reed root, raw | | | 5 | | | Health −4 |
| Bowl of water | | | | 16 | | |
| Roasted root | 1 reed root | 8 | 17 | | 5 | |
| Hot water | Bowl of water | 8 | | 26 | 25 | |
| Nettle soup | Bowl of water, 4 nettle leaves, 1 root | 14 | 26 | 22 | 30 | Health +4 |
| Berry compote | Bowl of water, 8 berries | 12 | 30 | 28 | 20 | |
| Hearty stew | Bowl of water, 2 dried meat, 2 roots | 20 | 70 | 20 | 40 | Stamina +30 |

Eating from a bowl leaves the bowl.

The backpack has 8 quick slots and 24 more. Above 35 kg you slow down and can no longer sprint or jump.

## What comes later

| System | Direction | Milestone |
| --- | --- | --- |
| Crafting and cooking | More stations, food quality; unlocks | 4, 6 and 7 |
| Body | Sleep, nutrition, injuries, spoilage, clean and unsafe water | 4 and 6 |
| Building | Snapping parts, support, upgrades, storage, stations | 4 |
| Wildlife | Herbivores, predators, birds, fish; populations that rise, fall and move | 5 |
| Weather, seasons, farming | Rain, storms, snow; soil, moisture, crop stages, compost | 6 |
| Discovery and progression | Ruins, camps, caves; skills by doing; open tech tree | 7 |
| Away from the game | A bounded, fast simulation of crops, stores and animals | 5 and 6 |
| Finish | Art, animation, music, rebinding, accessibility | 8 |
| Android | Touch controls, performance profiles | 9 |

## Not planned

Multiplayer, accounts, purchases, ads, online services.
