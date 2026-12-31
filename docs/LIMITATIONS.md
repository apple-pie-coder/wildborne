# Known limitations of version 1.9.0

Everything that is limited, missing or unproven today. A number in brackets, such as (6), is the
[milestone](MILESTONES.md) that is meant to change it. Points without a number have no date yet.

## Not proven yet

- Frame rate on a real graphics card, on any platform. The development machine draws in software.
- The Windows build passes its check on one of GitHub's Windows computers, which has no graphics card; nobody has played it on Windows yet. On macOS and Android, 1.8.0 passed its checks on GitHub: on Macs with an Intel and with an Apple chip, and in an emulated phone. 1.9.0 has not been there yet.
- Under Wine 10 on Linux, the Windows build is now and then closed when it draws and lets go of the captured mouse, as it does when a save is loaded: 1.9.0 in 3 of 5 runs, 1.8.0 in 1 of 3. The message comes from the X library, which the game does not use, so the fault is taken to be Wine's. With controls for fingers, which leave the mouse alone, it has not happened. With less than 5 GB of memory the game stood still twice while it drew a world with software graphics. Real Windows with a graphics card has not been tried.
- The Android build has never run on a real phone, and is for tests only (9).
- Real controllers, high refresh rate screens and very wide screens.
- Nobody has listened to the music, the sounds, the voices or their balance; the development machine has no speakers. The music was only measured: right notes, no
  clicks, even loudness.
- Text size, contrast, colour help, captions and names for screen readers have not been tried by people who need them.
- Feel, pace and difficulty need more real play. The year of needs was worked out by a test, not lived by a person.
- The cost of rain, snow and fog on a real graphics card.

## World

- One island per world, about 7 km across, with five kinds of country and about 110 places of 16 kinds. Places of one kind look alike, apart from
  how they stand and what lies in them.
- The ground is a height map, so the land itself has no overhangs or arches. Caves are models set into hillsides: four kinds and the mine, about 14 to 35 m
  deep, always dry enough to walk. They cannot be dug further, and nothing can be built inside.
- Nobody lives on the island. What happened there is told on 25 pages, and the story has no end to reach and no reward.
- Chests and sacks are emptied once and never fill again. Copper veins do not grow back.
- Mines, caves, camps and the other places never change, burn or fall down, and no animal lives in a cave.
- The old valley of version 0.1.0 has no places.
- Two or three small islands lie off the coast. Only the largest has a camp, and none of them has fresh water. There is no land beyond them.
- Three ships lie at the bottom of the sea, all of one kind. Their chests are emptied once, like all others.
- There are no waves that lift or drive a raft, and wind does not move it. It only rocks a little.
- Weather is the same for the whole island at a time. Lightning strikes trees within 85 m of the player and roofs, never the player, an animal or a raft, and sets nothing on fire. Storms do not blow over trees that stand.
- Only lakes, ponds and slow rivers freeze. The sea and quick water never do, and neither do barrels, troughs, wells and what is carried in the pack.
- Ice is one sheet that breaks only under the player. Animals step only on ice that carries them, and nothing can be set up or lit on it, except a jetty, whose posts go through. A hole closes again after seven hours.
- A year lasts 40, 80 or 160 hours of play without sleep. That is chosen with a new game and cannot be changed later.
- Songbirds, owls, crickets and insects are only heard. The animals that live here are hare, deer, boar, fox, wolf, goat, wild fowl, horse, duck, pike, perch, trout, mackerel, cod and flounder.
- Felled trees, boulders and loose stones never come back. Bushes, nettles, reeds and fallen branches do, after 3 to 6 days.
- A spade levels the ground, and that is all it does: no pits, tunnels, ditches or walls of earth. The ground goes at most 3 m up or down from how it once was, in steps of a metre along the
  land, so every edge is a bank and never upright.
- Nothing can be dug beside trees, boulders, furniture, camps and other places, over a cave, or close to water. Soil is not carried anywhere: what is cut away is gone, and what is filled up comes from nowhere.
- The map and the land far away show the ground as it once was.
- Games begun in version 0.1.0 stay in their old 512 m valley. They do not move to an island.

## Survival

- Three injuries: open wound, infection, sprained ankle. There are no broken bones or burns with a cure of their own, and no place on the body is shown.
- One illness, of the stomach. There are no colds and no poisonous plants.
- Water comes in two kinds, clean and not. Sea water becomes clean in a still only, not on a campfire.
- Reeds grow only in wetland, often half a kilometre or more from the start. Baskets, mats, capes and thatch have to wait for that walk.
- Nobody can sleep while very hungry, thirsty or cold.
- Hunger goes on faster than the clock, so one eats many times in a day of the game.
- Wolves come for people, nearly always at night. A boar charges only when somebody comes too close or hurts it. Nothing else attacks.
- Falls, bites and blows are all that wounds. There are no human enemies.
- A breath lasts about 50 seconds for everybody, less for whoever hurries. It cannot be trained, and there is nothing to breathe through. Under water one gathers and searches, but does not strike, throw or build.
- There is no climbing, except up stairs, out of the water and onto a horse. Ledges up to 45 cm are stepped onto, higher ones need a jump.
- After death, the only way on is an earlier save or a new game.
- Difficulty can be changed at any time, also in detail, but how soon wolves dare to come follows only from the level.

## Fighting

- One can block, step aside, thrust, throw and shoot. There are no combinations, no aimed parts of the body and no fighting from the raft or while swimming.
- An axe, a pickaxe or a mallet can block, but only spears and bows strike at animals. Nobody fights or shoots from a horse.
- Armour keeps off at most 45 % of a bite and does not wear out. Only the shield does.
- Wolves take turns, one after another. Two never bite at the same moment.
- The buttons for blocking have not been tried with a real controller, nor with thumbs on a real phone.
- The numbers were set by a player made of code who never misses. How hard it feels has to be found out by people.

## Cheats

- Whoever flies stands upright in the air; there is no pose for it. The highest is 120 m above the ground.
- Flying at the highest speed outruns the land ahead. Then the game waits for the ground for a moment instead of letting anyone fall.
- `nowear` does not reach fires and lamps that were set up; they still burn wood and tallow. `stoptime` stops that too.
- Parts and things that cost nothing give nothing back, also after the cheat is switched off.
- What a cheat has already given stays after `off`: things, learnt recipes, skills, known places, finished houses.

## Raft and jetty

- A raft carries the player and a chest. Nothing can be set up on its deck, no fire, lamp or bed, and animals do not come aboard.
- Whoever paddles has both hands full: a torch neither burns nor lights the way meanwhile, and nothing can be made, eaten or thrown.
- A raft needs water about up to the knee under all of it, so it does not go up narrow or shallow rivers. Current pushes it only while somebody paddles; at anchor it lies still in any river.
- What is dropped from a raft falls into the water beside it. Heavy things sink to the bottom, light ones float on the spot; no current carries them away.
- Swimmers cannot push or tow a raft.
- A jetty stands in up to about 4.5 m of water. There are no steps down to the water, and the posts are the same in lakes, rivers and the sea.
- Climbing out has one movement for every edge up to 85 cm above the water. Steep banks and boulders that lean over cannot be climbed.
- A net catches only while nobody is within 22 m, does not wear out and is never torn. It hangs in water between 1 and 9 m deep and not in a strong current.
- Salt takes a clay pot over a fire, or a pot or a bucket in a still. A bucket cannot be boiled over a campfire.

## Items, crafting and cooking

- Food stopped halfway through cooking comes back as fresh as new.
- Stacks that are put together share one freshness, the average of both.
- Salt comes only from the sea and from chests. Smoked and salted food keeps for a month and three weeks, then it spoils like the rest; only what is dried keeps for good.
- Food burns only on a fire that is open to look at: campfire and hearth. Nothing dries out too much or smokes too long.
- Three weapons: spear, bow and whatever blade is in the hand.
- Small things are made in the hands, fifteen big ones where they stand. Mats, bedrolls, baskets, jars, snares, traps, nets and lights for walls are made in the hands and set up from there.
- While something is built on the spot, what was being made in the hands waits.
- Tools can be mended, but one that broke is gone. Mending costs the same at every state of wear, and torches and arrows cannot be mended.
- Clothes go on head, body, hands, feet and back. There is nothing for the legs, and the jacket, shirt and trousers one starts in never wear out.
- Clothes lose their worth evenly. A hole in one place lets in no more cold than one in another, and a mended garment looks as new, without a patch.
- Fifteen recipes have to be learnt, from a page or by practice. All others are open from the start.
- Six skills with ten levels each. They only grow, cannot be reset without a cheat, and no choice between them is asked for. How fast they grow is a guess that needs play.
- Cooked food is either good or burnt, with nothing between, and hides how old its parts were.
- Copper is the only metal. There is no bronze, iron or cloth.
- The backpack always has 32 places. Only the weight that can be carried grows, with the pack basket.
- Lights for walls are the torch holder and the tallow lamp. The lantern cannot be hung up, and nothing hangs from a ceiling or stands on a table.

## Building and storage

- Big things are built by one person in one go or in several. One place is built on at a time, and nobody helps.
- All that a big thing takes has to be in the backpack before the work begins. Parts cannot be brought one by one, as they can to a house.
- A big thing cannot be moved. It has to be taken apart and built again, which takes the whole time once more. Clay that was fired and wood that burnt do not come back.
- Whoever builds has three movements for it: kneeling, bent over and with a hammer. The hand reaches for every piece, but one on the far side of something wide stays out of reach by up to a third of a metre.
- Thirty-seven parts in two materials, timber and stone, with roofs of thatch, shingles and stone slabs, each flat or steep. Doors, floors and stairs exist in one kind only.
- Each building has its own grid. A bridge joins two of them, but no wall or roof reaches from one to the other, and there are no curved or slanted walls.
- A foundation can stand at most 1.8 m above falling ground, a platform on posts 6 m, and in water about up to the hip. Over deeper drops only a bridge leads.
- A bridge is one straight piece of at most 9.6 m that rises at most half as much as it is long. It has no posts in the middle, needs a floor at its beginning, and nothing can stand on it.
- Animals do not walk over bridges or up stairs.
- An open fire cannot be laid on a platform. A hearth can.
- A roof follows the walls of the whole house, and all of it is one shape. Parts of a house with different heights each get a roof of their own. Two roofs cannot share a cell, and a flat roof does not go on into a steep one.
- A window fits into a piece of roof that slopes one way, not into a ridge or a corner. It cannot be opened.
- Houses wear by the hour of the clock and by whether a roof covers them. Trees, hills or other houses do not keep the weather off them. Damage has five looks, the same for every part of one material, and worn floors, stairs and
  fences only look old: they carry and hold as before. At most the last 40 days are caught up with.
- Doors, gates, shutters and furniture do not show their wear. Furniture has none, and neither have the timber and stone below a house.
- Mending makes a part as good as new at once, with one kind of material. There is no patching with something else, and nobody helps.
- A storm presses plants down on open beds. It does not wash soil away or carry anything off.
- Hungry wolves push a plain door open, but no animal breaks a wall, a shutter or a barred door, however worn.
- Wells, chests, beds, fires and other furniture cannot be climbed or used as a step, not even with a jump.
- A door is barred from inside only. There are no keys, so an empty house can be shut but not locked. Shutters have no bar. Windows have three sizes, none of them in a corner or beside a door in the same piece of wall.
- Shelter is one number for a room. A single hole matters little, and draughts have no direction.
- Only rooms up to 80 cells, about 460 m², count as rooms.
- Fires cannot spread, and a campfire on a timber floor does no harm. Its smoke passes through the roof; only a hearth has a chimney. A room never fills with smoke.
- A hearth stands with its back to a wall of a house. Its chimney goes straight up, also through a floor above.
- Eight kinds of workplace: campfire, hearth, workbench, drying rack, smoke rack, compost heap, kiln and still.
- A chest or bench has to be emptied and a fire put out before it can be packed up. Chests and baskets have names of up to 24 letters, but nothing searches through all of them.
- A garden bed that is given up gives nothing back.

## Animals

- Goats, hens and horses can be won over, nothing else. There are no dogs, cows, sheep or pigs, and a grown animal cannot be bought or traded.
- One can look after 24 animals. All horses look like one breed, in five colours, and no animal has marks of its own.
- An animal has two orders, *come along* and *stay here*. It does not guard, hunt, fetch or pull anything, and there are no carts and no leads.
- Animals that are kept never fall ill or grow old, and a wound heals by itself.
- A pen is closed or it is not. No wild animal digs under a fence or breaks it, however weak it looks, and none of one's own ever breaks out.
- Pens larger than about 1,500 m² count as open land.
- Birth, hatching, milking and shearing have no scene of their own. The hands make one movement, and the young one stands there.
- Far away, one's animals live on as numbers and stand where they were left. A hunter that takes one is not seen.
- Horses do not jump, swim or go up stairs, and nobody rides through a door. There is no saddle, and one can neither eat nor work while riding.
- High grass is cut with a knife only, and it is short all at once in squares of 60 cm. On the map and from afar cut grass cannot be told from the rest.
- The young of wild animals appear in spring and are grown by the winter, all of them. In summer a herd is seen with young ones that were not born before the player's eyes. Nobody sees young wolves, foxes or ducks.
- Animals far from the player are numbers for each part of the island, not bodies. One that runs out of sight may
  be another one the next time.
- Births follow lived time, so they are not in step with the season one sees.
- Feet reach for the ground by at most a third of the length of a leg. On steeper ground some still stand a little above it or in it.
- Coats are pictures and a fringe of fur at the edge, not single hairs. Models are simpler than the survivor.
- All fish are caught in the same way, and the rod does not tell them apart before they are ashore. Whatever kind it was, it becomes the same raw fish.
- Arrows and spears fly through leaves and bushes.
- A trap catches at most one animal at a time, a net several, and both only when nobody is near.

## Map

- One map, always with north at the top. It cannot be drawn on, apart from markers, or shared as a file.
- Paths, resources and wild animals do not appear on it by themselves. One's own animals do, and places do, once they are found or a page tells of them.
- The first time a world is opened, the drawing is measured in the background, which takes some seconds. Until then the sheet is blank.
- A journey leads only over known land and never across a lake or the sea, not even a frozen one. Its route is worked out in steps of 32 m, so it can cut a small bay or miss a narrow ford.
- On a journey nothing is seen of the country, and only wolves can interrupt it, not a boar.
- Old saves know only the land around the player and around their buildings.
- In games begun before 0.8.0, a place that would stand in or beside something built is left out for good, and so are clay and copper there.

## Look and animation

- Two bodies, both slim and young in their build; age only shows in the skin. Height, weight and the clothes underneath cannot be chosen, and the clothes are the same for both.
- Hair does not swing in the wind or while running. Under a hat it is pressed flat, and long hair can show through a cape or a basket. Very close up one sees that it is made of narrow strips.
- A face knows how to blink, gasp and strain. It shows no other feelings, and the eyes do not follow what is looked at.
- All movements are recorded from people, but one recording serves for both bodies and for many tasks: whatever is built with a hammer looks alike.
- What is made in the hands has one movement for everything, and only while standing still.
- Garden beds and what is taken down appear and vanish without an animation. Somebody who shuts a door that stands open on the other side takes its handle only when it comes round.
- The survivor lies down on top of a bed, not under a blanket. On a slope the body lies level.
- What is eaten by hand is brought to the mouth with both hands and gets smaller; nobody chews.
- Whoever holds a torch keeps it while eating.
- Only firs have twigs with single needles close up. Leafy trees and bushes keep their pictures of leaves.
- How far twigs are seen depends on the quality: 7 m on Low, 24 m on Ultra.
- Rivers narrower than about 16 m cannot be seen from afar. They appear when the land around them loads.
- Rock is a picture on a smooth slope. It has no real ledges to stand on or to climb.
- One walks through ferns, reeds, berry bushes and low shrubs. Trees, trunks, boulders, clay and everything built are solid.
- The tip of an axe can show a few centimetres through a thin wall when one stands right against it.
- Shadows of clouds are left out on Low; the sun only gets weaker there when a cloud covers it. A phone cannot show land that is brighter than the shade one stands in, so it darkens the shade instead.
- Water mirrors sky, clouds, sun, moon, stars and up to eight fires, but not the shore, trees or houses.
- Light in a room is worked out for each storey from its windows, doors and gaps, in steps of 80 cm. It does not know furniture, does not take up colour from the walls, and does not come down through stairs. Caves and the old cottages keep the simpler light they had.
- Boughs beside a house reach through its walls. They are left out while one is inside; from outside, through an open door, one can still see them.

## Sound

- Ten pieces of music, made by the computer like all sounds. Weather and seasons do not change them.
- Only the voices are recordings: one man and one woman, each in three pitches. They make sounds and speak no words, and the pitch goes up and down as with a tape. Age does not change them.
- The man does not hum over a good meal, as the woman does; there was no free recording of it.
- In a house, wind, rain, water, birds and thunder are muffled. Animals nearby are not. All houses sound alike, whether of timber or stone.

## Controls and interface

- Keys for closing a screen (Esc), for moving through menus (arrows, Enter) and inside the map cannot be changed. Each action has one own key and one own button.
- Controls for fingers have only been tried with a pretended touch screen, not on a phone or tablet (9).
- Notes in the journal are one plain sheet of up to 12,000 characters, without pictures or chapters.
- With a controller, notes need a keyboard.
- Under a roof one looks through the eyes of the survivor, outside from behind. Outside there is no first-person view, and there is no photo mode.
- English only.
- Moving is always by keys or stick; only going straight on works without holding. The world itself is not described to a screen reader, only screens and their controls are.
- Captions name about two dozen sounds that matter, not every one.
- The help with colours changes the whole picture, menus included.

## Saves

- Five places for games, with three backups each. Saves stay on the computer; there is no cloud copy.
- The game saves itself every five minutes, on waking and when its window is closed, but never while swimming, falling, asleep or on a journey. Saving by hand has no such check
  for swimming and falling.
- Saves from a newer version of the game do not open in an older one.
- Changing the island generator or a biome changes existing worlds. After a release that needs a new generator
  version (`LandGenerators`).

## Release and technical

- The Windows build is not signed and the macOS build is not notarised by Apple. Both systems will warn before opening them (9).
- There is no installer or store page (9).
- Updating a downloaded game has been tried on Linux and Windows, by reloading and by quitting. On a Mac with an Intel chip it worked by quitting; by reloading it could not be tried there. Games from a Git clone were only updated on Linux.
- Downloaded games update only within the same Godot version. After a change of Godot, the game says that a fresh download is needed.
- An update of a downloaded game loads only the pieces that changed, but a version older than 0.10.0 still loads the whole file, about 175 MB, once.
- A downloaded game must lie in a folder it may write to. Inside *Program Files*, or on macOS before the app was moved out of the download folder, it can only say
  that there is a new version.
- An update is protected by GitHub's safe line and a checksum, not by a signature of its own. Whoever can publish in the repository can update every game.
- Android builds do not update themselves.
- For iPhone and iPad there is an Xcode project, not an app. Nobody has built it or seen it run yet, and it does not update itself.
- While an update installs, a second Godot runs without a window. This can cost some smoothness on small computers, and
  needs disk space for a second copy of the project in `.cache/update`.
- An update cannot be undone from the game, only with Git or by downloading an older release. Saves have their usual backups.
- The repository is public but has no licence file. Until its owner chooses one, others may look at the code and play, but not reuse it.
- Tests run on GitHub only for a push with a new version number, not for every push.
- When a test run quits, the engine reports a few leaked objects. They appear only at exit. The cause has not been
  found.
- Once, the physics engine warned that it had run out of job slots during a test. It has not come back.
- When a test runs a hundred times faster than a game on an overloaded computer, the engine can crash in its sound mixer: it keeps a changed volume for two frames only, which
  is 30 ms in a game but less than one in such a test. Seen three times in about two hours of such tests, never at the speed of a game. One part of the last
  test run of 1.5.0 crashed on a background thread too, most likely for the same reason. It did not happen again in 36 repeats, so that is not proven.
- One player, offline. Multiplayer, accounts, purchases, ads and online services are not planned.
