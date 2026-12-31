# Game design

## The game in one paragraph

You wake beside a mountain lake with almost nothing. There is no story to rush through and nobody to rescue. You
learn the island, meet your needs, turn what grows and lives there into tools, food and shelter, and slowly travel
further. The world keeps its own time, and you live in it.

## Pillars

1. **A place, not a level.** Light, weather, plants and animals follow their own rules, whether you watch or not.
2. **Every need has several answers.** Thirst can be met with boiled lake water, rain from a barrel, or a well.
3. **Your marks stay.** A felled tree is still felled when you return, and a clearing stays a clearing until it regrows.
4. **Quiet interface.** Needs sit in a corner. Everything else appears only when it matters.

**Look:** believable materials, light and proportions; no cartoon shapes. **Sound:** wind, water, birds and
footsteps carry the mood. Everything is original or openly licensed.

## The loop

- **Minutes:** look around, gather, drink, eat, watch your stamina.
- **A day:** plan the daylight, stock up, be somewhere sensible at night.
- **Weeks:** shelter, stores, fields, animals, seasons.
- **Exploration:** regions, caves, ruins, new techniques.

## What is in version 1.0

### Needs

All values run from 0 to 100. The numbers are in `data/rules/`, one file per difficulty.

| Per in-game hour | Wanderer | Settler | Hardened |
| --- | --- | --- | --- |
| Hunger lost at rest | 1.4 | 2.4 | 3.4 |
| Thirst lost at rest | 2.1 | 3.3 | 4.8 |
| Health lost while starving | 2 | 4 | 7 |
| Health lost while dehydrated | 4.5 | 9 | 14 |
| Health regained | 5 | 3 | 1.6 |

- Effort multiplies hunger and thirst: walking 1.15, running 1.4, sprinting 2.4. Running is how most people get about, so on Settler
  a full stomach lasts 30 minutes of it and enough water 22.
- Wounds heal only while hunger and thirst are both above 50.
- Below 25, a need weakens you and lowers the most stamina you can have.
- Sprinting, swimming, jumping and chopping use stamina. If it runs out, you must recover to 20 before sprinting.
  If it runs out while swimming, you start to drown.
- Falls hurt above a landing speed of 9.5 metres per second.

### Water

| Water | Drink | Taint | |
| --- | --- | --- | --- |
| River, by hand | | 5 | Safe in small amounts |
| Lake, by hand | | 14 | Much of it makes ill |
| Bowl or skin filled at either | 16, 18 | 9 | |
| From a barrel or a well, by hand, bowl or skin | 20 | 0 | Always safe |
| Boiled, hot | 26 | 0 | Always safe, and warms |
| Through a sand filter | 20 | 0 | Always safe, without a fire |
| A bucket of river or lake water | 18 | 9 | Eight drinks, or eight times water for a bed |
| Sea | | | Cannot be drunk; a clay pot of it boils down to 3 salt |
| Through a still | 20 | 0 | Always safe: sea water in, clean water and salt out |
| Ice, melted in a bowl or a pot | 26, 20 | 0 | Always safe |

- *Taint* leaves the body at 1.5 per lived hour. From 35 the stomach turns, from 60 one is ill for 8 hours: thirst runs 1.7 times and
  hunger 1.2 times as fast, wounds do not heal, and stamina is limited to 65. It weakens but never kills by itself. Nettle tea shortens it by 4 hours.
  Wanderer and Hardened change these numbers.
- A **rain barrel** holds 16 drinks and catches rain and melting snow, only under open sky. A **well** holds 12, gives one drink every 12 lived minutes in
  every season, and has to stand low and near a lake or a river. A **waterskin** carries 4 drinks.
- A **sand filter** takes up to 8 drinks of river or lake water and lets one drip through every 12 lived minutes.
- Every recipe that asks for water also takes clean water.

### Food that spoils, and what a body makes of it

Food goes old, then turns, then is spoiled. How fast depends on the air: about twice the usual pace in summer heat, a tenth in frost. A chest
keeps food nearly twice as long as the backpack. Turning food upsets the stomach. Four spoiled pieces make one compost.

| Keeps, in lived days at 10 °C | |
| --- | --- |
| Raw fish 1.5, raw meat 2 | Roasted fish and stews 4, roasted meat, berries and nettles 5 |
| Roasted roots 8, flatbread 12, reed roots 20, turnips 30 | Everything dried, grain and beans: for ever |
| Salted meat and fish 24 | Smoked meat and fish 30 |

Food is meat, greens, fruit or grain. What was eaten in the last 72 lived hours counts: one kind only heals at six tenths of the
usual pace, three or more at 1.4 times, and stamina returns a fifth faster.

### Injuries

| | From | Unless treated | Treated with | Heals in, alone and treated |
| --- | --- | --- | --- | --- |
| Open wound | Bites, bad falls | Costs 2.5 health an hour, infected after 6 hours | Bandage or poultice | 30, 10 hours |
| Infection | An open wound | Costs 2 health an hour | Nettle poultice | 24, 9 hours |
| Sprained ankle | Falls | Two thirds of the pace, no sprinting | Splint | 16, 6 hours |

Signs above the needs say what is wrong and what helps. Travelling with a bad ankle takes longer, and costs more.

### Fighting

| | Warns | Comes | Hits with | Afterwards |
| --- | --- | --- | --- | --- |
| Boar | Scrapes the ground, 0.75 s | From 7 m in a line it can hardly bend, 3.4 m past its goal | 26, and throws people 1.7 m | Stands for 1.5 s |
| Wolf | Crouches, 0.4 s | From 3 m, bends with its prey | 16 | Goes back to the circle for 1.7 s, another one comes |

Holding the guard covers 72° to each side of where one looks. It takes away a share of the harm: shield 88 %, copper spear 62 %, spear 55 %, axe and spade 45 %, other tools 34 to 42 %, bare arms 12 %. What is held off costs breath, three
quarters of a point for each point of harm, half a point with a shield, and one use of the thing. Without breath the guard breaks. Raised less than 0.3 s before the blow it turns the attack: no harm, and a boar staggers for 1.9 s, a wolf for 1.5 s. After
lowering it, half a second passes before that works again. A boar that runs into a levelled spear takes half its damage itself.

A step aside is 2.3 m long, costs 11 breath and needs half a second in between. It never leads through a wall or over an edge.

Armour takes away a share of every bite from any side: bone vest 32 %, tusk helmet 14 %, leather jacket 12 %, boots and gloves 3 % each. Vest, helmet, boots and gloves together keep off 45 %.

Wolves run when they are wounded below 35 % of their health or half of the pack is dead, and that pack leaves people alone for 150 s. On *Wanderer* bites do half the harm, on *Hardened* one and a half times as much.

### Time

A day lasts two real hours, the same for every game; there is no setting. A new game starts at 08:00 in spring. Sun, seasons,
weather, fires, torches, cold and tiredness follow this clock. Mist gathers around dawn, crickets sing at night.

Life goes faster than the clock, or nothing would grow or happen while one plays. Hunger, thirst, healing, crops, regrowth, traps, the
numbers of animals and all work go by *lived time*: one minute for every second awake. Asleep, both times pass alike. The first turnips
are ripe after an hour or so of play, sooner with sleep. Anybody can lie down at any time; wide awake by day it is a rest of two hours.

### Weather and seasons

Weather comes from the seed of the world, the place in the year and the time of day: clear, cloudy, fog, rain, storms with thunder, snow. It is
the same whatever the player does. A season lasts 5, 10 or 20 days, chosen with a new game (10 is usual, 80 hours of play for a year).
Winter is about 18 degrees colder than summer, night about 10 colder than day. Snow lies, melts and whitens roofs and furniture; leaves colour, fall and return.
Rain soaks whoever stands in it, puts out fires in the open, waters gardens and washes tracks away. In snow, tracks last longer.

**Clouds** cover the sun one by one. Their shadows wander over the land, and it gets darker where one stands. At night the moon lays a path over the water, and fires on the shore stand in it upside down.

### Farming

A stone hoe digs a bed of 2.4 m. The ground has a fertility, best in wetland and grassland. Beds dry out and are watered by rain or from a bowl. Crops need
water, warmth and fertile ground; too little of them slows growth, and long drought or frost kills.

| Crop | Seeds from | Lived days | Grows above | Frost kills below | Ground |
| --- | --- | --- | --- | --- | --- |
| Turnips | Digging | 2 | 1 °C | −7 °C | Takes 0.22 |
| Barley | Digging | 3.2 | 3 °C | −5 °C | Takes 0.28 |
| Beans | Digging | 3 | 6 °C | −1 °C | Gives 0.12 |
| Berry bushes | 8 berries | 5, then every 2.5 | 3 °C | Never | Takes 0.1 |

The first beds of a world each bring seeds of another kind, later ones now and then. Compost adds 0.4, and an empty bed slowly recovers. A heap makes compost from plant fibre, nettles, berries or spoiled food.

### Making things

Every recipe shows what it is made from, where each part comes from and what else it is good for. Making something also makes the parts that
are missing, if the raw things are in the backpack. Cord takes 3 seconds, a knife 8, an axe 14. The parts fly together in a
picture that takes on colour from below; the survivor works with both hands while standing still; house parts come together log by log.

### Building on the spot

What is bigger than its maker is built where it will stand: campfire, workbench, chest, bed, drying rack, smoke rack, rain barrel, sand filter, compost heap, hearth, kiln, well and raft. The crafting list has them
like everything else, but ends with *Choose a place*.

- **Before.** An outline follows the look, green or red with the reason, and turns in steps of 45°. A card names the thing, its time and the keys. Nothing is paid yet.
- **During.** The material leaves the backpack and lies in a heap beside the place. The survivor walks up, takes the mallet or the axe or works with both hands, and the thing grows from the ground, piece by
  piece, while the heap shrinks. It takes as long as it did in the hands, from 10 seconds for a fire to 90 for a well.
- **Breaks.** Moving, blocking, E and wounds end the work. Nothing is lost; E goes on. Night, rain and hunger do not wait meanwhile.
- **After.** Taken down, a thing gives back all it was made of, except fired clay and burnt wood. One that is half built gives back everything.

### Country

New games take place on an island about 7 km across. Forest, grassland, wetland, mountains and snow follow from
height, warmth and moisture. Rivers run from the hills to the lakes and the sea.

### Warmth

The air is warmest at 15:00 and coldest at 03:00, ten degrees apart, and colder high up and in the north. Below a
felt 9 °C you lose 0.9 warmth per hour and degree; at zero, the cold kills slowly. Clothes add degrees, soaked clothes take
away ten and insulate badly. A fire adds 30 °C within five metres. Moving warms a little, hot food at once.

A roof and walls add up to 7 °C more, measured from the parts around the player. A fire in the same room warms all of it
by up to 13 °C, more the better the room is closed.

### Light in a house

A room is as bright as its windows and doors make it: light beside them, dim in the far corners, dark with the shutters closed. An open door brightens the whole room. At night a fire or a lamp lights
what is around it. Eyes get used to the dark, so it is never quite black. This is a matter of looks; no rule asks for the light of the sky indoors.

### A house at night

Wolves go for whoever sleeps or sits in a dark house. A plain door that is only shut gives way after seven seconds of pushing. A light or a fire inside keeps them off,
and a barred door holds for ever: shut from inside, its bar falls by itself. From outside a barred door cannot be opened. Whoever sleeps behind a shut door is safe in any case.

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
| Barred door | 5 boards, 2 cords, 2 sticks | |
| Shutters, for either window wall | 2 boards, 2 cords | |
| Floor | 3 boards, 2 sticks | |
| Stairs, half a storey | 4 boards, 1 log | |
| Small window | 4 boards, 3 sticks | 6 cut stones, 2 sticks |
| Wide window | 3 boards, 5 sticks | 4 cut stones, 4 sticks |
| Pane, for every window | 1 hide, 2 sticks, 1 cord | |
| Open frame; with a railing | 2 logs, 2 sticks; and 4 sticks, 1 board | |
| Railing | 6 sticks, 1 board | |
| Roof window | 2 boards, 1 hide, 1 cord | |
| Fence | 5 sticks, 1 cord | |
| Platform on posts | 4 logs, 4 boards, 2 cords | |
| Plank bridge | 2 logs, 6 boards, 3 cords | |

| Roof | Flat | Steep | Lasts, in days |
| --- | --- | --- | --- |
| Thatch | 6 reeds, 4 sticks, 1 cord | 8 reeds, 5 sticks, 2 cords | 44, steep 60 |
| Shingles | 4 boards, 3 sticks | 5 boards, 4 sticks | 120, steep 150 |
| Stone slabs | 4 cut stones, 2 boards | 5 cut stones, 3 boards | 400, steep 450 |

- On a slope there are three ways. A **platform on posts** stays level up to six metres above falling ground and in shallow water; outside stairs hang below each other, up to six flights, and
  bring their own posts. The **spade** levels the ground itself. A **bridge** of up to 9.6 m leads from any floor to another one, whatever its angle, or to the ground.
- A floor beside a house joins its grid by itself. The turn button sets it free.
- Everything needs ground or another part beneath it. Floors reach two cells beyond a wall, roofs three.
- A roof is planned for the whole house from its walls: with gables, sloping to all sides, or to one. The turn button goes through the shapes, and
  the pieces that follow keep to what stands. Rooms beside each other share a roof; what stands higher has its own.
- Everything the player made can be taken away again with one button, furniture with bare hands once it is empty, parts of a house with the mallet.
  The build menu has the same as a mode in which a click takes down and what would go is red.
- Taking a part down gives back all that was paid, less what the weather has taken. If other parts would fall with it, they turn red and the game asks
  for a second press. Their material comes back too; what does not fit in the backpack lies on the ground.
- A stone wall can be set in the place of a timber one. The timber comes back and nothing above falls.

### Wear, storms and mending

A year has 40 days. What stands in the weather wears a little every hour, more when it rains, so that a part in ordinary weather is worn out after the days it lasts. Timber walls last 150 days, stone ones 500,
fences 90, panes 70. Storms come on top of that: over two years in five worlds and without any mending, thatch was broken after 40 days, fences and shingles towards the end of the second year,
and then timber walls had a quarter left and slabs two thirds. What has a roof over it does not wear, and neither do foundations of stone.

| State | Sound | What it does |
| --- | --- | --- |
| As good as new | from 0.7 | All of its work |
| Worn | from 0.4 | All of its work. Grey, the first boards and shingles are gone |
| Damaged | from 0.12 | Less and less: rain and wind come through, light falls in |
| Broken | below | A fifth of its work. It still stands, and carries what is on it |

- **Storms.** Each material holds up to a wind of its own: thatch 0.60, shingles 0.68, fences 0.66, walls 0.72, slabs 0.90 of a gale, stone always. Above that every hour has dice for every part, and a hit takes
  a fifth to three fifths of it. The side towards the wind is hit almost five times as often as the one behind the house.
- **Lightning** hits a house about once a year, always the top of its roof, and leaves a hole. In a thunderstorm one in fourteen bolts comes down in a tree the player can see: it falls, and leaves logs, sticks and charcoal.
- **Gardens.** A gale flattens an open bed within two hours. Plants that lie grow at less than half the pace and give up to a third less. They stand up again within two and a half days. A fence keeps off three quarters of
  the wind from its side, a wall nearly all of it.
- **Mending** takes the mallet and one swing for each part, and of its main material as much as is lost, times 0.6, at least one piece. Whoever takes a worn part down gets back that much less.
- Nothing falls down through wear, and nobody is hurt by it. Whoever was away for long finds at most the last 40 days.

### The survivor

Looks are chosen when a world begins and can be changed from the pause menu at any time: body, face, age, skin, hair and its colour, beard, eyes, voice. None of it changes a rule.

The voice answers effort, jumps, pain, surfacing, breathlessness, illness, cold, tiredness and death. What matters more cuts short what matters less. Animals do not hear it.

**Clothes wear out.** Each lasts a number of hours of being worn: reed hat 90, reed cape 110, leather gloves 450, wool cap and pack basket 500, leather boots 600, bone vest 700, tusk helmet 800, leather jacket 900. An hour of rest counts 0.7, of
running 1.3, of sprinting 1.6, in water 2.2, asleep 0.12; rain makes it up to 1.6 times as much. Every point of harm that armour keeps off costs it five hours, and a heavy blow with a tool costs gloves nine minutes. Down to half of its hours a garment does
all it can, below that less and less, and as rags 35 %. It never disappears. A shield is different: it breaks. Mending works as with tools, takes a little of the main material and can be done while the thing is worn.

**Hands.** Whoever picks, opens or builds something goes up to it if it is too far away, at most two steps, and the hand touches it. While something big is built on the spot, its builder walks round to the next piece, but not so far that the work leaves the view.

### Levelling the ground

A stroke with the spade brings everything within about 2.3 m nearer to the height where the player stood at the first stroke, by up to 35 cm. Yellow in the preview is cut away, green is filled up.
R takes the height from where one stands now. Each stroke costs stamina, less with skill in building, and wears the spade. The ground never goes more than 3 m from how it once was, banks stay
gentle enough to walk, and whatever stands there is left alone. Fresh soil is bare for three days, then grass comes back over nine.

### Resources

| Resource | Needs | Gives | Grows back |
| --- | --- | --- | --- |
| Fir | Axe, 8 strokes | 3–4 logs, 2–4 sticks | No |
| Alder | Axe, 6 strokes | 2–3 logs, 3–5 sticks, alder bark | No |
| Boulder | Pickaxe, 6 strokes | 5–8 stones | No |
| Berry bush | Hands | 3–6 berries | 3 days |
| Nettles | Hands | 2–4 plant fibre, 2–4 nettle leaves | 4 days |
| Reeds, in wetland only | Hands | 2–4 reeds, sometimes a root | 5 days |
| Fallen branch | Hands | Sticks | 5 days |
| Loose stone | Hands | Stone | No |
| Clay bank, low beside lakes and rivers | Hands | 4–6 clay | 5 days |
| Copper vein, in mines, forked caves and the hills | Pickaxe | Copper ore | No |

Ferns are scenery.

### Making things

Times are in-game minutes; one takes a real second. Everything in this table can be made from the start.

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
| Bandage | 8 plant fibre | | 8 | Health +30, stops bleeding |
| Splint | 2 sticks, 1 cord | | 6 | For a sprained ankle |
| Nettle poultice | 1 bandage, 4 nettle leaves or 1 dried | | 8 | Health +15, cures an infection |
| 3 boards | 1 log | Axe | 8 | Building and furniture |
| Mallet | 1 log, 1 stick, 1 cord | Axe | 15 | Building |
| Workbench | 6 boards, 4 sticks, 2 cords | Mallet | 40 | Chest, bed, cut stone |
| Storage basket | 12 reeds, 2 cords | Knife | 30 | Holds 12 stacks |
| Drying rack | 8 sticks, 4 cords | Knife | 25 | Dries berries and nettles |
| Reed mat | 14 reeds, 3 cords | Knife | 30 | Sleep |
| Chest | 8 boards, 2 sticks, 2 cords | Workbench within 14 m | 45 | Holds 24 stacks |
| Bed | 2 logs, 6 boards, 14 reeds, 4 cords | Workbench within 14 m | 60 | Better sleep |
| 2 cut stones | 3 stones | At a workbench | 12 | Stone parts |
| Spear | 3 sticks, 1 flake, 1 cord | | 14 | Thrust 30, thrown 44, 60 uses |
| Copper spear | 2 copper, 3 sticks, 2 cords | At a workbench | 45 | Thrust 42, thrown 58, 170 uses |
| Bow | 4 sticks, 3 cords | Knife | 35 | Up to 40 at full draw, 180 shots |
| 4 arrows | 2 sticks, 1 flake, 2 feathers | Knife | 12 | Most can be found again |
| 2 arrows | 3 sticks, 1 flake, 6 plant fibre | Knife | 16 | Without feathers |
| Fishing rod | 2 sticks, 2 cords, 1 bone | Knife | 18 | 40 catches |
| Snare | 2 sticks, 2 cords | | 10 | Catches hares |
| Fish trap | 14 reeds, 2 cords | Knife | 35 | Lies in shallow water |
| 4 cords | 1 hide | Knife | 8 | |
| Fur bedroll | 4 hides, 3 cords | Knife | 40 | Nearly a bed, and it comes along |
| Hide shield | 1 hide, 6 sticks, 3 cords | Knife | 35 | Blocks 88 %, 45 blows, worn on the arm |
| Bone vest | 2 leather, 8 bones, 4 cords | Knife | 70 | Bites −32 %, +4.5 °C |
| Tusk helmet | 1 leather, 6 tusks, 2 cords | Knife | 60 | Bites −14 % |
| Stone hoe | 1 stone, 2 sticks, 1 cord | | 10 | Digs garden beds |
| Spade | 2 boards, 2 sticks, 1 cord | Knife | 16 | Levels the ground |
| Compost heap | 12 sticks, 2 cords | | 18 | Compost |
| Waterskin | 2 hides, 1 cord | Knife | 20 | Carries 4 drinks |
| Rain barrel | 6 boards, 4 sticks, 2 cords | Workbench within 14 m | 40 | Clean water from the sky |
| Well | 10 cut stones, 4 boards, 3 cords, 1 bowl | Mallet | 90 | Clean water all year |
| Torch holder | 1 board, 1 cord | | 8 | Lets a torch burn on a wall, twice as long as in the hand |
| Tallow lamp | 1 clay, 1 board, 1 plant fibre | At a fire | 20 | Quiet light for the wall, 8 hours for each tallow |
| Hearth | 12 cut stones, 8 clay, 3 boards | | 60 | A fire for the house, see below |
| Smoke rack | 10 sticks, 2 boards, 4 cords, 2 hides, 6 stones | | 40 | Smokes meat and fish |
| 3 sand | 2 stones | Mallet | 12 | For the filter |
| Sand filter | 6 boards, 6 sticks, 3 cords, 6 sand, 2 charcoal | | 35 | Cleans river and lake water |
| 3 salt | 1 pot of sea water | At a fire | 45 | Keeps meat and fish |
| Shell knife | 2 mussel shells, 1 stick, 1 cord | | 8 | Cuts at 0.8 of a stone knife, 30 uses |
| Fishing rod | 2 sticks, 2 cords, 1 mussel shell | Knife | 18 | The same rod, without a bone |
| Bucket | 3 boards, 2 cords, 2 resin | Knife | 25 | Eight drinks or eight times water for a bed |
| Paddle | 1 board, 2 sticks, 1 cord | Knife | 14 | Moves a raft |
| Raft | 8 logs, 4 boards, 8 cords, 4 resin | Axe | 90 | See *On the water* |
| Roasted mussels, and 3 shells | 3 mussels | At a fire | 6 | Hunger 20 |
| 2 dried seaweed | 3 seaweed | Drying rack | 90 | Hunger 8, keeps for good |
| 1 compost | 5 seaweed | Compost heap | 240 | |
| 3 hay | 4 cut grass, on a drying rack | | 60 | Feed for goats and horses, also in winter |
| Halter | 4 cords | | 12 | Without it nobody rides |
| Trough | 2 logs, 4 sticks, 2 cords | | 35 | Feed, and 24 drinks for animals; built on the spot |
| Nest | 4 sticks, 2 cut grass | | 8 | Hens lay and brood in it |
| Saddlebags | 3 leather, 1 hide, 4 cords, at a workbench | | 45 | Twelve stacks on a horse |
| Wool cap | 3 goat hair | | 30 | Keeps the head warm by 4.5 °C |
| 2 compost | 3 dung, in a compost heap | | 120 | Feeds a garden bed |

These have to be learnt first, from a page or by getting better at something (see *Skills and knowledge*):

| Makes | From | Where or with | Time | Learnt at | Use |
| --- | --- | --- | --- | --- | --- |
| Clay kiln | 12 clay, 10 stones, 4 plant fibre | | 45 | Crafting 2 | Hotter than a fire; rain does not reach it |
| Clay pot | 4 clay | Kiln | 40 | Crafting 2 | Boils four drinks at once |
| Storage jar | 8 clay | Kiln | 60 | Farming 3 | 8 stacks; food ages at a third of the pace |
| 4 charcoal | 3 firewood | Kiln | 45 | Crafting 3 | For copper; burns 40 minutes a piece |
| Copper | 3 copper ore, 2 charcoal | Kiln | 60 | Gathering 4 | Tools and lantern |
| Leather | 1 hide, 2 alder bark | Drying rack | 180 | Hunting 3 | Clothes |
| 2 tallow | 3 bones, 1 bowl of water | Campfire | 25 | Hunting 2 | Fuel for the lantern |
| Copper axe, copper pickaxe | 3 copper, 1 stick, 2 cords | Workbench | 50 | Crafting 5 | 1.5 and 1.7 times as fast as stone, 260 and 230 strokes |
| Copper knife | 1 copper, 1 stick, 1 cord | Workbench | 30 | Crafting 5 | 170 uses |
| Lantern | 2 copper, 1 hide, 1 cord, 2 tallow | | 40 | Exploring 4 | 16 hours of light that rain cannot put out. Refilled with 2 tallow (Exploring 1) |
| Leather jacket | 4 leather, 3 cords | Knife | 80 | Hunting 4 | +9.5 °C, keeps off 40 % of the rain |
| Leather boots | 2 leather, 2 cords | Knife | 45 | Crafting 4 | Snow slows half as much |
| Leather gloves | 1 leather, 1 cord | Knife | 30 | Crafting 4 | Work takes 15 % less effort |

A fire holds up to 12 hours of fuel: log 150 minutes, firewood 45, burnt food 20, stick 9, reed 4, cord 2, plant fibre 1.

**The hearth** does all that a campfire does. It stands with its back to a wall, its chimney grows through floors and roof until it is clear of them, wood lasts 1.6 times as long in it, and it
warms a closed room by up to 18 °C instead of 13. It may stand on boards.

**Lights on walls** hang where one looks, inside or outside, on any wall without an opening. They give no warmth. Whoever takes one down gets back what is left of its torch.

**Mending.** A tool gets half of the missing uses back by hand and all of them within three metres of a workbench. It takes little: a stone or flake, a stick or a piece of
copper, and a cord. A tool warns once, with 15 % of its uses left.

**Burnt food.** Roasted food and flatbread that stay on a burning fire burn after three minutes of play; the game warns after two. What is burnt can only go back into the fire, as fuel or in place of charcoal.

### Food and drink

| Food | From, at the fire | Time | Hunger | Thirst | Warmth | Also |
| --- | --- | --- | --- | --- | --- | --- |
| Wild berries | | | 5 | 3 | | |
| Dried meat | | | 22 | | | Stamina +10 |
| Nettle leaves, raw | | | 2 | | | Health −3 |
| Reed root, raw | | | 5 | | | Health −4 |
| Bowl of river or lake water | | | | 16 | | Taint 9 |
| Bowl of clean water | From a barrel or a well | | | 20 | | |
| Raw meat | | | 10 | | | Health −4, taint 34 |
| Raw fish | | | 9 | | | Health −2, taint 20 |
| Roasted meat | 1 raw meat | 15 | 34 | | 6 | Stamina +20 |
| Roasted fish | 1 raw fish | 10 | 25 | | 5 | Health +5 |
| Roasted root | 1 reed root | 8 | 17 | | 5 | |
| Hot water | Bowl of water | 8 | | 26 | 25 | |
| Nettle soup | Bowl of water, 4 nettle leaves, 1 root | 14 | 26 | 22 | 30 | Health +4 |
| Berry compote | Bowl of water, 8 berries | 12 | 30 | 28 | 20 | |
| Nettle tea | Bowl of water, 1 dried nettles | 10 | | 40 | 22 | Stamina +30, health +8, settles the stomach |
| Roasted turnip | 1 turnip | 9 | 22 | | 10 | |
| 2 flatbreads | 5 barley | 16 | 27 | | 4 | |
| Barley porridge | Bowl of water, 4 barley | 18 | 42 | 14 | 26 | |
| Bean stew | Bowl of water, 5 beans, 1 turnip | 24 | 62 | 18 | 30 | Health +5 |
| Hearty stew | Bowl of water, 2 dried meat, 2 roots | 20 | 70 | 20 | 40 | Stamina +30 |
| Egg, raw | | | 6 | | | |
| Baked egg | 1 egg | 5 | 13 | | | |
| Bowl of milk | From a goat | | 9 | 14 | | |
| Cheese | 3 bowls of milk, 1 salt | 40 | 26 | | | Keeps for weeks |

Eating from a bowl leaves the bowl. On a drying rack, 5 berries become 3 dried ones in 180 minutes (hunger 14, stamina
20), 3 nettle leaves become 2 dried ones in 120, and 1 raw meat becomes 2 dried meat in 240.

Three raw meat or fish and one salt become three salted ones by hand. They are still raw (hunger 12 and 9, a little taint) and can be cooked, dried or smoked like fresh ones. On a smoke
rack, one raw meat becomes smoked meat in 50 minutes (hunger 36, stamina 22), one fish in 40 (hunger 28, stamina 16).

The backpack has 8 quick slots and 24 more. Above 35 kg you slow down and can no longer sprint or jump.

### Animals

Twelve kinds live on the island, each where it finds food and cover. The numbers are in `data/species/`.

| Animal | Where, and how many together | What it does about you | Gives |
| --- | --- | --- | --- |
| Hare | Open land above all, 1–2 | Runs early, turns sharply | 1 meat, sometimes hide and bone |
| Deer | Forest and grassland, 2–5 | Sees and hears far, runs with its herd | 4–6 meat, 2 hides, 2–3 bones |
| Boar | Forest and wetland, 1–3 | Stands its ground close up and charges; bites for 17 | 5–7 meat, 2 hides, 2–3 bones |
| Fox | Everywhere, alone | Runs; hunts hares and ducks | 1 meat, 1 hide, sometimes a bone |
| Wolf | Forest, mountains and snow, packs of 2–4 | Hunts deer, hares and boar; when hungry, at night, also you; bites for 12 | 2–3 meat, 2 hides, 2 bones |
| Duck | Lakes and slow rivers, 2–5 | Flies up | 1 meat, 3–5 feathers |
| Goat | Mountains above all, also grassland, 3–6 | Runs, but not from a hand with hay | 2–4 meat, hide, bone, goat hair |
| Wild fowl | Grassland and light forest, 3–6 | Runs and flutters | 1 meat, 3–5 feathers |
| Horse | Grassland, 3–6 | Runs early and far | 5–7 meat, 3 hides, 2–3 bones |
| Pike | Lakes and rivers | Bites on the rod | 2–3 fish |
| Perch | Lakes and still water, 2–5 | Bites on the rod | 1 fish |
| Trout | Streams and rivers, 1–3 | Bites on the rod | 1–2 fish |

- **Noticing.** They see less in the dark, behind trees and when you crouch. They hear steps, louder the faster you go, and blows from
  afar. The wind carries your scent.
- **Hunting.** Where a hit lands matters: the head counts 2.4 times, the chest 1.6 times, a leg little more than half. A wounded animal runs, leaves blood and may tire. Tracks show who passed;
  crouched, they are easier to read. A dead animal is cut up with a knife or another blade. Hunters eat from what is left lying, and after 36 hours it is gone.
- **Wolves** leave a newcomer alone for one day, three days for a Wanderer, not at all for a Hardened one. By day they only dare to come near somebody badly hurt. They fear fire: a torch or a campfire keeps
  them off, and so do walls and a shut door. Sleeping in the open at night is a risk.
- **Fishing.** Cast at the water, wait for the float to go under, then pull. What bites is what lives there: perch in lakes, trout where water flows, pike in both. Snares and fish traps work while you are away.
- **Numbers.** Every kind is counted for each part of the island. Births, deaths, hunger, hunters and wandering move these numbers day by day,
  so a valley can be hunted empty and fills again from its neighbours.
- **The young** are born in spring and grown by the winter. They are smaller and slower, keep to their mother, give less, and fight nobody. A grown boar with piglets charges from nearly twice as far.

### Keeping animals

Goats, wild fowl and horses can be won over. The numbers are in `data/species/`; one can look after 24 of them.

| | Goat | Hen | Horse |
| --- | --- | --- | --- |
| Likes best | Hay | Barley, turnip seeds | Hay |
| Meals until it stays | 4 | 3 | 6 |
| Gives | Bowl of milk every 12 minutes, 2 goat hair every 96, dung | An egg every 18 minutes | 2 dung every 24 |
| Grass one needs | 45 m² | 8 m² | 110 m² |
| Carries or broods | 2 hours | 72 minutes | 3½ hours |
| Grown after | 3 hours | 1½ hours | 5½ hours |

Times are minutes and hours of play awake, for an animal that is well fed. In sleep and on journeys all of it goes on faster, with the clock.

- **Winning one over.** Whoever crouches or stands still with food it likes in the hand is no threat. It comes, and eats out of the hand. A meal counts once every minute and a half. Hits and long
  neglect cost trust. Nothing is won by accident: without food in the hand, a wild animal stays wild.
- **Needs.** Food and water last a day of life, 24 minutes, and an animal takes in up to nearly one and a half days of both. It grazes by itself where grass grows, on a quarter of it in winter and on none under
  snow, and drinks from water within 28 m. A trough within 16 m gives feed and water for all of them. Rain fills it a little.
- **Neglect** never kills. The animal gives nothing more, loses trust, and in the end goes back to the wild and is counted there. The player is warned before.
- **At night,** hunters take what stands in the open, about one time in seven, more where many wolves live. A closed fence, a burning fire within 14 m or the player beside it keeps them off. Where wolves are
  switched off, nothing is ever taken.
- **A pen** is any piece of ground up to 1,500 m² that fences, walls, shut gates, water and steep ground close off. The game finds out by itself, whenever something is built or a gate moves.
- **Young ones** come to pairs that are well fed. Goats and horses need a male of their kind within 24 m, hens a cock and eggs in a nest, which they brood.
- **Far away** all of this goes on in numbers, hour by hour, without bodies.
- **Riding.** A grown horse that is well and wears a halter carries the player. It walks, trots and gallops; its breath lasts 40 seconds of gallop. It goes round trees by itself and stops before cliffs, walls and deep
  water. Hands hold the reins, so nothing can be made, eaten or thrown. Saddlebags hold 12 stacks.
- **Grass.** With a knife in the hand, high grass is cut in squares of 60 cm. It is high again after six days of life, about two and a half hours of play, and never in winter.

### Map

The map (M) starts as blank paper. What you walk past is drawn on it, and from a mountain you see farther. It shows land and water, height, woods
and your own buildings.

- **Markers:** up to 200, each with a name, one of ten signs and one of six colours. A click on the map sets one, N marks the place where you stand.
- **Following:** the compass at the top of the view shows the followed marker with its distance, and a sign floats over the place.
- **Travelling:** a marker on known land can be travelled to. The way leads around lakes and avoids steep ground. The journey passes in
  seconds, but costs the hours, food, water and rest of a steady walk, and the weather is felt on the way. It is not possible when too hungry, thirsty, cold
  or tired for the way, or while something hunts you. At night, wolves can end it.

### Places

About 110 places lie on an island and around it, at least 150 m apart, and never where one starts. The seed decides where; the way there on foot is checked for each.

| Place | How many | What it is good for |
| --- | --- | --- |
| Old camp, resting place | 12, 9 | A chest or sack with things for the road; the first pages. One camp is never far from the start |
| Ruined cottage | 9 | Seeds and boards; walls against the wind |
| Watchtower | 6 | From the top, half the island comes onto the map |
| Wreck | 5 | Rope, boards, sometimes copper |
| Hunter's hide | 10 | Pages about leather; deer are not far |
| Standing stones, cairn, fallen kiln | 6, 16, 6 | Landmarks, pages |
| Hollow, dripstone cave, forked cave, painted cave | 7, 4, 5, 3 | Shelter that never freezes; chests in the deep; copper in the forked one |
| Old mine | 7 | Copper |

Coming close is finding. A found place stays on the map with its sign. A page may tell of another place, which then appears with a broken ring until somebody has been there.
Caves are dark a few steps behind the mouth, sheltered, about 9 °C all year, and they echo.

**The story** is optional and lies on 21 pages. Nine people of the survey ship *Alder Wren* were stranded here. The pages say what they built, what they fell out
about and where they went, in the order in which it happened, whichever place one comes to first. So no page can be missed.

### Skills and knowledge

| Skill | Grows by | Each of its ten levels |
| --- | --- | --- |
| Gathering | Picking, cutting, felling, mining | 3 % less effort, 4 % chance of one more |
| Crafting | Making things | 5 % quicker |
| Farming | Digging, sowing, watering, harvesting | 6 % chance of one more |
| Hunting | Hunting, fishing, trapping, cutting up | 3 % harder to notice, 4 % chance of one more |
| Building | Putting up parts | 5 % less effort |
| Exploring | New land, places, pages, views | 3 % less effort when running, 5 % farther sight |

Skills never fall, and a beginner is as good as everybody was before there were skills. What can be made with stone, wood and reed is known from the start. Fifteen
recipes for clay, leather and copper have to be learnt, and each has two ways: a page that explains it, or a level in a skill. The crafting screen
shows them as not known yet and says both ways. There is no order to follow.

### Journal

K opens it: skills, the pages found so far, the kinds of places, and a sheet for notes of one's own.

### On the water

The shore is a third way to begin, beside the forest and the hunt. Driftwood saves trees, mussels feed whoever has no weapon yet, and their shells replace the bone of the first fish hook.

- **What grows where.** Driftwood lies up to a metre above lakes and the sea, mussels in 25 to 80 cm of water, seaweed in half a metre to 1.4 m of the sea. Everything below the water can be reached
  by somebody who stands. All of it comes back after 3 or 4 days. A felled fir gives 1 or 2 resin.
- **The jetty** costs 2 logs, 4 boards and 2 cords a piece. Its first piece reaches back to dry land by itself, the deck lies 42 cm above the water, and posts reach 4.9 m down. It carries whatever a floor
  carries, and is not a foundation: nothing holds in the air behind its end.
- **The raft** swims in 24 cm of water. Paddled it makes 2.6 m a second, 3.9 with all one's strength, and turns like something heavy: it needs a second to gather way and a few to lose it. A shore turns it
  aside. Rivers carry it along while somebody paddles. It never drifts off alone, because a raft that is gone after a night would be a punishment for sleeping.
- **Climbing out** works at anything flat up to 85 cm above the water. Nobody can be trapped beside a jetty they fell from.

### Under water

Whoever swims can dive, in lakes, rivers and the sea. It is meant to feel like holding one's breath: calm at first, then a decision when to turn back.

- **Breath** lasts 50 seconds while swimming, 70 while keeping still, 26 with all one's strength. A ring shows it, a sentence warns with 28 % left, and without any air one drowns within seconds. It comes back
  in 3.5 seconds at the surface. Whoever comes up late gasps.
- **Moving.** 1.45 m a second where one looks, 2.2 in a hurry, 1.25 straight up or down. The body rises slowly by itself. A load slows one down as on land.
- **Seeing.** Sight ends sooner in lakes, which are green and murky, than in the blue sea. The deeper, the darker. The sun draws moving lines on the ground, and at night there is next to nothing to see.
- **Working.** Everything on the ground can be gathered, searched and picked up as on land. Nobody strikes, throws, builds or makes fire down there. Heavy things that fall into water sink, light ones float.
- **What is there.** Kelp in 3.6 to 7 m of the sea, oysters in 2 to 7.5 m, which take a knife, and pondweed in lakes, which is only to look at. Three ships at 6.4 to 8.8 m, each with two chests and a letter.

### Ice

Lakes, ponds and slow rivers freeze when it stays cold, first at the shore. The ice grows with every cold hour and thaws with every warm one, and it is the same whether somebody is there or not.

| Ice | |
| --- | --- |
| from 2.2 cm | It can be stood on for a moment |
| 4 cm | Carries a person with little on them |
| 8 cm | Carries four times that, such as a horse with its rider |

- **It warns.** Below 1.4 times what the load needs it cracks, with lines that run out from the feet. Below the need it gives way after some seconds. Whoever moves on in time is safe.
- **A hole** takes some blows with an axe or a pickaxe and gives blocks of ice, which melt to clean water. One drinks, fills, fishes and hauls nets through it, and climbs out of the water at its edge. It closes after seven hours.
- **Under the ice** one can dive on, but only a hole leads up. That is dangerous on purpose.
- Water that is quicker than about a metre a second never freezes, and neither does the sea. Rafts and nets are held fast. Animals step onto ice only where it carries their weight.

### Nets and the sea

- **A net** hangs in 1 to 9 m of still or slow water, from a shore, a jetty or a raft. It holds up to 6 fish of whatever lives there and catches 2.4 times as well as a basket trap, but only while nobody is close. Two nets keep 5 m apart.
- **Mackerel, cod and flounder** live in the sea only. A rod reaches them from a beach, a jetty or a raft.
- **The still** needs a fire below it. A pot of sea water becomes a pot of clean water and 3 salt in 30 minutes of its time, a bucket gives 6 salt in 55. It also warms a little.

### The outer islands

Two or three islands lie 350 m or more off the coast. The largest is about 0.6 km² with a hill of 80 to 115 m, which can be seen from the main island and points the way. It has copper, seabirds, hens, goats and hares, no hunters and
no fresh water, so one comes with a full waterskin or a still. A castaway lived there. What he wrote explains two things that people on the main island wondered about.

### Signs of the wild

Birds and crickets fall silent when a wolf is near, and birds also a few minutes before rain. Nothing on the screen says so, unless sounds are described in words. One of the pages does.

### Difficulty in detail

Twelve dials multiply numbers of the chosen level: hunger and thirst, sleep, cold and rain, effort, injuries, healing, illness, hunters, spoiling, tools wearing out, clothes wearing out, houses wearing out. Most go from *off* to
*double*. They can be set when a world begins and at any time from the pause menu, and belong to that world. A dial at *usual* means what the level says.

### Cheats

Whoever wants to build without gathering, look around from above or show the island to somebody can. The console is open to everyone, on every device, and asks for no secret words: it shows what
can be typed. Cheats last until they are switched off, belong to one game, and a small line under the clock says that some are on. The game does not judge, warn or take anything away for it.

### Music

Silence is the rule: one piece of about 80 seconds, then one to three minutes of nothing but nature. Hour and place choose it: forest, shore, heights, evening, night, cave, and a short greeting at
sunrise. A piece plays to its end wherever one walks; only a cave or nightfall cuts it short. When a hunter is close, low drums begin, and strings join when it attacks. They
stop about nine seconds after the danger has gone. All pieces share one short theme, which the main menu plays in full.

### For everybody

Nothing depends on holding a key, on hearing, on telling red from green, or on small text. What the game says with a sound it can also say in words. These choices are never
tied to difficulty, and nothing is locked or lost by using them.

### With fingers

Two thumbs hold the phone, so everything needed while walking lies under them. The left one walks wherever it is put down; the right one looks around and presses one big button, the hand,
which always does what lies nearest. Buttons that would do nothing do not show. Every button also turns the view while it is held, because aiming needs both.

## Not planned

Multiplayer, accounts, purchases, ads, online services.
