# Game design

## The game in one paragraph

You wake beside a mountain lake with almost nothing. There is no story to rush through and nobody to rescue. You
learn the valley, meet your needs, turn what grows and lives there into tools, food and shelter, and slowly travel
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

## What is in version 0.1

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

### Resources

| Resource | Needs | Gives | Grows back |
| --- | --- | --- | --- |
| Fir | Axe, 8 strokes | 3–4 logs, 2–4 sticks | No |
| Alder | Axe, 6 strokes | 2–3 logs, 3–5 sticks | No |
| Berry bush | Hands | 3–6 berries | 3 days |
| Nettles | Hands | 2–4 plant fibre | 4 days |
| Fallen branch | Hands | Sticks | 5 days |
| Loose stone | Hands | Stone | No |

Boulders and ferns are scenery for now.

### Things

| Item | Stack | Weight | Use |
| --- | --- | --- | --- |
| Worn hatchet | 1 | 1.3 kg | Fells trees, lasts 90 strokes |
| Dried meat | 10 | 0.15 kg | Hunger +22, stamina +10 |
| Wild berries | 20 | 0.06 kg | Hunger +5, thirst +3 |
| Bandage | 5 | 0.05 kg | Health +30 |
| Log, stick, stone, plant fibre | 5, 30, 20, 40 | 6, 0.25, 0.8, 0.05 kg | Materials for milestone 3 |

The backpack has 8 quick slots and 24 more. Above 35 kg you slow down and can no longer sprint or jump.

## What comes later

| System | Direction | Milestone |
| --- | --- | --- |
| World | Streaming, biomes (forest, grassland, wetland, mountains, snow), rivers | 2 |
| Crafting and cooking | Workstations, queues, unlocks; heat, fuel and quality | 3 |
| Body | Temperature, clothing, sleep, nutrition, injuries, spoilage, clean and unsafe water | 3, 4 and 6 |
| Building | Snapping parts, support, upgrades, storage, stations | 4 |
| Wildlife | Herbivores, predators, birds, fish; populations that rise, fall and move | 5 |
| Weather, seasons, farming | Rain, storms, snow; soil, moisture, crop stages, compost | 6 |
| Discovery and progression | Ruins, camps, caves; skills by doing; open tech tree | 7 |
| Away from the game | A bounded, fast simulation of crops, stores and animals | 5 and 6 |
| Finish | Art, animation, music, rebinding, accessibility | 8 |
| Android | Touch controls, performance profiles | 9 |

## Not planned

Multiplayer, accounts, purchases, ads, online services.
