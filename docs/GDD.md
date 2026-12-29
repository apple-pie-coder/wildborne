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

## What is in version 0.5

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

A day lasts two real hours, the same for every game; there is no setting. A new game starts at 08:00 in spring. Sun, seasons,
weather, fires, torches, cold and tiredness follow this clock. Mist gathers around dawn, crickets sing at night.

Life goes faster than the clock, or nothing would grow or happen while one plays. Hunger, thirst, healing, crops, regrowth, traps, the
numbers of animals and all work go by *lived time*: one minute for every second awake. Asleep, both times pass alike. The first turnips
are ripe after an hour or so of play, sooner with sleep. Anybody can lie down at any time; wide awake by day it is a rest of two hours.

### Making things

Every recipe shows what it is made from, where each part comes from and what else it is good for. Making something also makes the parts that
are missing, if the raw things are in the backpack. Cord takes 3 seconds, a knife 8, an axe 14, a bed 60. The parts fly together in a
picture that takes on colour from below; the survivor works with both hands while standing still; house parts come together log by log.

### Country

New games take place on an island about 7 km across. Forest, grassland, wetland, mountains and snow follow from
height, warmth and moisture. Rivers run from the hills to the lakes and the sea.

### Warmth

The air is warmest at 15:00 and coldest at 03:00, ten degrees apart, and colder high up and in the north. Below a
felt 9 °C you lose 0.9 warmth per hour and degree; at zero, the cold kills slowly. Clothes add degrees, soaked clothes take
away ten and insulate badly. A fire adds 30 °C within five metres. Moving warms a little, hot food at once.

A roof and walls add up to 7 °C more, measured from the parts around the player. A fire in the same room warms all of it
by up to 13 °C, more the better the room is closed.

### Rest

Rest falls 4.2 per hour awake. A reed mat gives back 8.4 per hour of sleep, a fur bedroll 10.8, a bed 12. While asleep, hunger and thirst
go on at six tenths of the usual pace. You wake in the morning, when rested, or when something is wrong: cold, hunger,
thirst or a wound. The game is saved on waking.

### Building

Parts stand on a grid that belongs to each building: cells of 2.4 m, half storeys of 1.2 m. A mallet in the hand shows the
chosen part where it would go, green if it fits. If not, it is red and the reason is written beside it.

| Part | Timber | Stone |
| --- | --- | --- |
| Foundation | 2 logs, 4 stones | 6 cut stones |
| Wall | 4 boards, 2 sticks | 6 cut stones |
| Window wall | 4 boards, 3 sticks | 5 cut stones, 2 sticks |
| Doorway | 3 boards, 3 sticks | 5 cut stones, 2 sticks |
| Low wall, gable | 2 boards, 1 stick | 3 cut stones |
| Door | 3 boards, 2 cords | |
| Floor | 3 boards, 2 sticks | |
| Stairs, half a storey | 4 boards, 1 log | |
| Thatched roof | 6 reeds, 4 sticks, 1 cord | |
| Fence | 5 sticks, 1 cord | |

- Everything needs ground or another part beneath it. Floors reach two cells beyond a wall, roofs three.
- Taking a part down gives back all that was paid. If other parts would fall with it, they turn red and the game asks
  for a second press. Their material comes back too; what does not fit in the backpack lies on the ground.
- A stone wall can be set in the place of a timber one. The timber comes back and nothing above falls.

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
| 3 boards | 1 log | Axe | 8 | Building and furniture |
| Mallet | 1 log, 1 stick, 1 cord | Axe | 15 | Building |
| Workbench | 6 boards, 4 sticks, 2 cords | Mallet | 40 | Chest, bed, cut stone |
| Storage basket | 12 reeds, 2 cords | Knife | 30 | Holds 12 stacks |
| Drying rack | 8 sticks, 4 cords | Knife | 25 | Dries berries and nettles |
| Reed mat | 14 reeds, 3 cords | Knife | 30 | Sleep |
| Chest | 8 boards, 2 sticks, 2 cords | At a workbench | 45 | Holds 24 stacks |
| Bed | 2 logs, 6 boards, 14 reeds, 4 cords | At a workbench | 60 | Better sleep |
| 2 cut stones | 3 stones | At a workbench | 12 | Stone parts |
| Spear | 3 sticks, 1 flake, 1 cord | | 14 | Thrust 30, thrown 44, 60 uses |
| Bow | 4 sticks, 3 cords | Knife | 35 | Up to 40 at full draw, 180 shots |
| 4 arrows | 2 sticks, 1 flake, 2 feathers | Knife | 12 | Most can be found again |
| 2 arrows | 3 sticks, 1 flake, 6 plant fibre | Knife | 16 | Without feathers |
| Fishing rod | 2 sticks, 2 cords, 1 bone | Knife | 18 | 40 catches |
| Snare | 2 sticks, 2 cords | | 10 | Catches hares |
| Fish trap | 14 reeds, 2 cords | Knife | 35 | Lies in shallow water |
| 4 cords | 1 hide | Knife | 8 | |
| Fur bedroll | 4 hides, 3 cords | Knife | 40 | Nearly a bed, and it comes along |

A fire holds up to 12 hours of fuel: log 150 minutes, firewood 45, stick 9, reed 4, cord 2, plant fibre 1.

### Food and drink

| Food | From, at the fire | Time | Hunger | Thirst | Warmth | Also |
| --- | --- | --- | --- | --- | --- | --- |
| Wild berries | | | 5 | 3 | | |
| Dried meat | | | 22 | | | Stamina +10 |
| Nettle leaves, raw | | | 2 | | | Health −3 |
| Reed root, raw | | | 5 | | | Health −4 |
| Bowl of water | | | | 16 | | |
| Raw meat | | | 10 | | | Health −9 |
| Raw fish | | | 9 | | | Health −5 |
| Roasted meat | 1 raw meat | 15 | 34 | | 6 | Stamina +20 |
| Roasted fish | 1 raw fish | 10 | 25 | | 5 | Health +5 |
| Roasted root | 1 reed root | 8 | 17 | | 5 | |
| Hot water | Bowl of water | 8 | | 26 | 25 | |
| Nettle soup | Bowl of water, 4 nettle leaves, 1 root | 14 | 26 | 22 | 30 | Health +4 |
| Berry compote | Bowl of water, 8 berries | 12 | 30 | 28 | 20 | |
| Nettle tea | Bowl of water, 1 dried nettles | 10 | | 40 | 22 | Stamina +30, health +8 |
| Hearty stew | Bowl of water, 2 dried meat, 2 roots | 20 | 70 | 20 | 40 | Stamina +30 |

Eating from a bowl leaves the bowl. On a drying rack, 5 berries become 3 dried ones in 180 minutes (hunger 14, stamina
20), 3 nettle leaves become 2 dried ones in 120, and 1 raw meat becomes 2 dried meat in 240.

The backpack has 8 quick slots and 24 more. Above 35 kg you slow down and can no longer sprint or jump.

### Animals

Seven kinds live on the island, each where it finds food and cover. The numbers are in `data/species/`.

| Animal | Where, and how many together | What it does about you | Gives |
| --- | --- | --- | --- |
| Hare | Open land above all, 1–2 | Runs early, turns sharply | 1 meat, sometimes hide and bone |
| Deer | Forest and grassland, 2–5 | Sees and hears far, runs with its herd | 4–6 meat, 2 hides, 2–3 bones |
| Boar | Forest and wetland, 1–3 | Stands its ground close up and charges; bites for 17 | 5–7 meat, 2 hides, 2–3 bones |
| Fox | Everywhere, alone | Runs; hunts hares and ducks | 1 meat, 1 hide, sometimes a bone |
| Wolf | Forest, mountains and snow, packs of 2–4 | Hunts deer, hares and boar; when hungry, at night, also you; bites for 12 | 2–3 meat, 2 hides, 2 bones |
| Duck | Lakes and slow rivers, 2–5 | Flies up | 1 meat, 3–5 feathers |
| Pike | Lakes and rivers | Bites on the rod | 2–3 fish |

- **Noticing.** They see less in the dark, behind trees and when you crouch. They hear steps, louder the faster you go, and blows from
  afar. The wind carries your scent.
- **Hunting.** Where a hit lands matters: the head counts 2.4 times, the chest 1.6 times, a leg little more than half. A wounded animal runs, leaves blood and may tire. Tracks show who passed;
  crouched, they are easier to read. A dead animal is cut up with a knife or another blade. Hunters eat from what is left lying, and after 36 hours it is gone.
- **Wolves** leave a newcomer alone for one day, three days for a Wanderer, not at all for a Hardened one. By day they only dare to come near somebody badly hurt. They fear fire: a torch or a campfire keeps
  them off, and so do walls and a shut door. Sleeping in the open at night is a risk.
- **Fishing.** Cast at the water, wait for the float to go under, then pull. Snares and fish traps work while you are away.
- **Numbers.** Every kind is counted for each part of the island. Births, deaths, hunger, hunters and wandering move these numbers day by day,
  so a valley can be hunted empty and fills again from its neighbours.

### Map

The map (M) starts as blank paper. What you walk past is drawn on it, and from a mountain you see farther. It shows land and water, height, woods
and your own buildings.

- **Markers:** up to 200, each with a name, one of ten signs and one of six colours. A click on the map sets one, N marks the place where you stand.
- **Following:** the compass at the top of the view shows the followed marker with its distance, and a sign floats over the place.
- **Travelling:** a marker on known land can be travelled to. The way leads around lakes and avoids steep ground. The journey passes in
  seconds, but costs the hours, food, water and rest of a steady walk, and the weather is felt on the way. It is not possible when too hungry, thirsty, cold
  or tired for the way, or while something hunts you. At night, wolves can end it.

## What comes later

| System | Direction | Milestone |
| --- | --- | --- |
| Crafting and cooking | Food quality, more stations; unlocks | 6 and 7 |
| Body | Nutrition, injuries, spoilage, clean and unsafe water | 6 |
| Weather, seasons, farming | Rain, storms, snow; soil, moisture, crop stages, compost | 6 |
| Discovery and progression | Ruins, camps, caves; skills by doing; open tech tree | 7 |
| Away from the game | A bounded, fast simulation of crops and stores | 6 |
| Finish | Art, animation, music, rebinding, accessibility | 8 |
| Android | Touch controls, performance profiles | 9 |

## Not planned

Multiplayer, accounts, purchases, ads, online services.
