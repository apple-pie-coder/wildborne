# Development log

## 31 December 2026: the survivor, version 1.9.0

**Built.** Two bodies with faces, ages, skins, hair, beards and eyes to choose from, and a screen to do it in, for new worlds and while playing. A voice. Recorded movements for crouching, falling, treading water, picking up in the water and three
ways to die, so that no movement is made by hand any more. Food, drink and bandages that are seen in the hands. Hands that go to what they work on: handles, plants, and every piece of what is built. Clothes that wear out, show it and can be mended.

**The heads were made twice.** The first ones had the hair, brows and lashes of the MakeHuman packs, and up close they looked like caps with a parting painted on. Other packs were looked through and were no better. Now `tools/assets/grow.py` grows the hair: a few thousand
narrow bundles leave the skin, lie over each other, fall, are gathered in locks and cut. Beards, brows and lashes are grown the same way, ponytail and braid are tied. Shaders of their own give hair its two bands of light, let light into the skin, and make eyes with depth. Faces got wider open eyes and clearer cheeks and jaws.

**Decided.** Clothes end as rags and never disappear. Looks belong to a world, not to the settings. Whoever is too far away walks up before the hand reaches out. See decisions 114 to 122 in ARCHITECTURE.md.

**Found on the way.**

- Garments had been drawn in up to 75 pieces each, one for every bone, peg and lace. They are 1 to 4 now. With that, and with only what is seen being loaded, 1.9.0 needed 5 MB less graphics memory than 1.8.0 on every level (2 MB less since the new hair), and at most a dozen draw calls more.
- The download grew by a fifth, to 261 MB for a Mac, before the new hair. Most of it was 36 skins: six tones at three ages for two bodies. They could be packed tighter, at the price of blocks on the faces.
- Fingertips had been painted black. The script darkens the inside of the mouth, chose it by its place in the picture of the skin, and some fingertips lie in the same corner. Nobody had seen it before hands were held before the eyes.
- Seen through one's own eyes, a meal took place below the picture, and the hatchet stayed in the fist that held the spoon.
- Stones for a fireplace were laid with the hand that held the axe. The free hand does it now.
- With hands that touch, the distances of old no longer fit: people stood 82 cm from what they built, further than an arm reaches down. And a wild goat ran away from somebody who stepped up to feed it. Animals are not walked up to.
- The door swung open 0.2 seconds after the key, wherever the hand was. It waits for whoever comes to it.
- The picture for the README showed what the wardrobe had not: white hair above a dark beard, and stubble that fell apart into five black dots from four metres away. Stubble is a shade on the skin now.
- Skin called golden was lighter than the one called fair on one of the bodies. All tones are measured on the cheeks now and brought to six even steps, the same at every age.
- Long hair met in one point on each side of the neck, like curtains that are tied, and the fringe fell over one eye. Each strand keeps its own place now, and a fringe is cut above the brows.
- One suite, runs against walls and furniture, had grown to the edge of its time limit and was cut off in the full run. It and the caves run in smaller parts now, all tests as before.
- The recorded swing of a foot in a crouched walk came within 8 mm of the ground for the smaller body, and the test for sliding feet took it for a step.

**Last test run, `tools/test.sh`:** 720 tests, 93,108 checks, no failures, with the new heads. An earlier full run had two: a test about the pack basket still used a function that is gone, and one part was cut off by its time limit. All levels are within their budgets. The Linux build passed its check with
a picture, the Windows build under Wine twice. The macOS and Android builds were made here and have not been started: GitHub tries both.

**The Windows build** failed its drawing check under Wine in two different ways, which were first taken for one. With the mouse captured, the game was closed at the moment it let go of it: `BadWindow, X_UnmapWindow`, a message of the X library, in 3 of 5 runs, and in 1 of 3 with 1.8.0 as published. The check uses the controls for fingers now, which never
capture it. And twice the game stood still while it drew the second world, both times in a container limited to 4.4 GB, never in one with 5.6 GB or more, of which it used up to 4.9. The check has 5.6 GB now and passed twice. That memory was the reason is likely and not proven.

**The download** is 324 MB for a Mac. The grown hair, 26 files with every shape of the head in them, adds about 60 MB to the 261 MB from before it. It could be packed much tighter.

## 31 December 2026: building, version 1.8.0

**Built.** Roofs of shingles and stone slabs beside thatch, each flat or steep, with gables to match. Small and wide windows, panes of thin hide, windows in the roof. Open frames, with or without a railing, for porches, and railings for
platforms, jetties and upper floors: 37 parts instead of 23. Houses that wear in the weather, show it, and let rain, wind and light through where they are worn out. Mending with the mallet. Storms that tear at roofs and flatten beds, lightning
that fells trees and opens roofs. A chapter in the guide, a dial for the difficulty, three cheats.

**Decided.** Nothing falls down through wear, so a long journey never ends in front of a heap of rubble. What the weather does to a part is worked out from the hour, the seed and the place, never from a running clock of its own, so it comes out the
same whether somebody was there, slept or was away. See decisions 104 to 110 in ARCHITECTURE.md.

**Found on the way.**

- White specks on roofs and animals on phones: thousands of faces in 15 models had no width on their pictures, and the phone way of drawing shows that as white. They were in earlier versions too. `tools/assets/mend_uvs.py` gives such faces a little width.
- Indoor light darkened the steps between rows of slabs, which looked like black lines from outside.
- Light came through hairline cracks in the new ceilings. The boards overlap now.
- An open frame and a railing want the same edge, so a porch could not have both. There is a frame with a railing now.
- Lightning opened a roof, but the picture of it changed only with the next part that was built.
- Messages on the screen showed the names of keys in raw form and ran under the small map when they were long.
- While looking at a worn wall, the red outline of the next part to build covered what was to be mended.
- 1.7.0 passed on Windows and on both kinds of Mac, but not on GitHub's emulated phone, so it was not published. The game had been closed a quarter of a second after it was opened. Most likely the phone had just found its network: Godot's
  template does not say that the game sits that out. The package says so now, and the check tells what Android did. Whether that was all, only the next run on GitHub can show.
- A last look at the picture for the front page showed five flaws at once. Dark gaps stood between the stones of every foundation, since the first version. Black spots lay on thin roofs beside a gable: shadows of the invisible boxes that keep the sun
  out of its joints, which climbed in steps and had been hidden in thatch. A stray piece of ridge lay on the edge of each roof. Thick stone walls stood out through slabs at the lower edge. Slabs left narrow gaps beside the strip at a gable. All are
  gone, and tests watch over the boxes and the walls.
- One test of the guide failed by chance. It set a goat into a pen by hand, and the game only looks at the land around an animal again when it has walked there or something was built. So the test passed only if the goat had come from afar or
  went for a walk in time. It says now that the goat was moved.
- The new models put Low and Medium over their budgets of graphics memory. The engine had stored a simplified copy of every part of a house for its shadows, which it never uses for materials that leave out pieces. Without these copies 7 MB are free
  again, and all levels fit without a higher limit. The first measurement had shown 45 MB too much besides: an interface enlarged for a picture was still set. The budget run sets the size itself now.
- When the tests were to be listed for each criterion, it turned out that the new windows, frames and kinds of roof had been checked in pictures only. `unit/test_new_parts` was written for them.

**Last test run, `tools/test.sh`:** 698 tests in 99 parts, 92,329 checks. One test failed in the full run, the one with the goat described above. It was corrected, repeated twenty times and its file run again, without a failure; After the full run only that test and the import settings of the parts of houses were changed; the tests of building, roofs, wear and storms were repeated for that, again without a failure.
The Linux build passed its check with a picture, the Windows build under Wine as well, with and without a screen. The macOS and Android builds were made here and have not been started: GitHub tries both. All levels are within their budgets.

## 30 December 2026: the look, version 1.7.0

**Built.** Firs with twigs and single needles, in three models that melt into each other. Rock that no slope stretches. Shadows of clouds that agree with the sky, and a sun that weakens under one. Moon, stars, fires and torches on the
water at night. Light in rooms that comes from their windows and doors, and glows from their fires. Walls that let no daylight through their joints.

**Decided.** Whatever two sides have to agree on is worked out from the same numbers: near firs are photographs of the close ones, the sun asks the noise that the sky is drawn with, and tests compare the sums in scripts and shaders. Shadows
of clouds and light in rooms are sheets over the finished picture, so no material had to learn about them. See decisions 95 to 103 in ARCHITECTURE.md.

**Found on the way.**

- On phones, sheets that multiply the picture came out half as bright as meant, because that way of drawing halves every colour before it writes it. For the same reason clouds had hard, stepped edges there in every version so far: their transparency had
  only four steps. Both only showed in pictures taken the phone way.
- Walls and floors let daylight through every joint, and boughs of trees beside a house reached into its rooms. Both were there from the start, and stood out only once rooms were dark.
- Beside a hearth the wall stayed blue at dusk. The glow of a fire now warms what it lights.
- An open shelter of two walls came out lighter than the land around it. A test found that.
- Light in a room waited behind the land that was being loaded, so a door could open seconds before it got brighter. It goes first now.
- Alders vanished close up for a while: the shader expected a close model that only firs have.
- 1.6.0 did not get through the tests on GitHub, and was not published. A test asked that the left rein be left of the middle of the horse, and a horse that stands looks around. It compares the two reins now.

**Last test run, `tools/test.sh`:** 666 tests in 96 parts, 88,188 checks. One test failed in the full run, because the release notes still named the files of 1.6.0. That was corrected, and its part of the suite, 272 tests, repeated without a failure. After that the colour of the
glow of fires in rooms was changed once more, which only pictures can check. The Linux build passed its check with a picture, the Windows build under Wine with and without a screen. The macOS build was made here and has not been started on a Mac. The
Android build was not made here; GitHub makes and tries it. All levels are within their budgets, after the one for Medium was raised from 470 to 500 MB (see PERFORMANCE.md).

## 30 December 2026: water, version 1.6.0

**Built.** Diving with breath, sight under water and hands that work there. Kelp, oysters and pondweed, three sunken ships, a letter in a bottle. Two or three islands off the coast, the largest with a hill, copper and the camp of a
castaway, and four pages that tell of him. Ice on lakes and slow rivers that grows, carries, cracks, breaks and can be cut open. Nets for lakes, rivers and the sea, mackerel, cod and flounder, a still. A chapter in the guide,
a ring for the breath, two signs on the buttons for fingers, a cheat for ice, 13 new sounds.

**Decided.** Everything new is laid over the land after all that was there, so no tree and no place in a running world moves. Ice is not a map but a number that follows from the weather and the place, so it is right in sleep and on
journeys as well. Under water is one veil over the picture and works on phones too. See decisions 87 to 94 in ARCHITECTURE.md.

**Found on the way.**

- Animals near a diver made the game stumble: the list of how loud each effort is did not know diving. The first test under water found it.
- In older saves a raft can lie where an island is now, with the player on it. It is moved to the nearest deep water when such a save is opened, and whoever stood on it stands on it again. A save made by the real 1.5.0 checks that.
- The guide looked for the sea in the same small steps as for a bush and needed over a minute to find a bed of oysters. It takes longer steps for the sea.
- When the ice broke, its cracks stayed on the open water, pieces of it looked like plastic, and drops before the eyes were squares. All three only showed in pictures.
- Snow fell before the eyes of divers.
- What was dropped into the water floated, axes and stones as well. Heavy things sink now and can be dived for; on ice both lie on top until it melts.
- One could not set up a fire on ice because "the ground is too wet". The game says the real reason now.
- `test_building` also ran every test of `test_building_sites`, since the runner looked for the name anywhere. That made the slowest part of the suite twice as long as it had to be. A whole name now means one file.
- The Android check of 1.5.0 failed on GitHub because the game was gone from the emulated phone before it had said a word, and the message showed lines of other programs instead of a reason. The check now asks Android why
  the game ended, opens it again if the phone closed it for a reason of its own before it began, and still fails for a crash, a hang or a lack of memory.

**Last test run, `tools/test.sh`:** 633 tests in 94 parts, 81,598 checks, no failures. The full run before it had failures in 5 parts. In
three, lists in the tests and two pages of the castaway did not agree with the new things yet; one passed its time limit, because it ran two files; and one measured an answer as too slow while four parts ran at once. The first four
were put right; the last was not changed, and passed alone and in the final run. The Linux build passed its check with a
picture, the Windows build under Wine as well, with and without a screen. The macOS build was made here and has not been started on a Mac. The Android build was not made here; GitHub makes and tries it. All measured levels are within their budgets.

## 30 December 2026: living with animals, version 1.5.0

**Built.** Goats, wild fowl and horses on the island, perch and trout in its waters. Winning animals over by hand, names, coming along and staying. Gates, pens that the game recognises by itself, troughs, nests, high grass that is cut and
grows again, hay. Milk, eggs, goat hair and dung, and what is made of them. Births, broods, neglect that ends in the wild. Riding with halter, reins and saddlebags. The young of wild animals beside their mothers. New coats for wolf, fox and
boar, feet that follow the slope. A window for each animal, signs on the maps, a chapter in the guide, a cheat, 25 new sounds.

**Decided.** An animal of one's own is a record that borrows a body while the player is near. So it lives on in sleep, on journeys and far away with the same lines, and nothing hangs on whether a body is there. Neglect never
kills. A pen is not declared but found out from the ground and what is built, so a shore or a cliff can be one side of it. See decisions 79 to 86 in ARCHITECTURE.md.

**Found on the way.**

- Fences held nobody but people. A fence counts as a part without height, because nothing can stand on it, and so wolves and boars walked straight through it. That was so in all versions with fences. Parts have the height now that
  they stand in the way with.
- The feet of animals did not follow the ground at all, although the code for it was there: a table of names, written as a typed constant, came out with empty names. A test on a slope asks for the number of legs now.
- Young animals decided to follow their mother and went back to grazing in the same moment, because the older decision was carried out after the newer one.
- When two kinds of fish live in a lake, only the first in the list ever bit. What bites is now drawn by numbers.
- One loop of the halter lay round the chest of the horse and not round its throat: the skin was looked for from the outside, and the chest is farther out.
- Pictures of animals on the map were white squares. Whoever draws a picture has to keep it, or it is gone before the drawing is done.
- Times in the window of an animal were in hours of its life, which nobody can read from a clock. They are minutes of play now.
- The reins passed through the neck, and before that were tied to where the head of a resting model would be.

**Last test run, `tools/test.sh`:** 606 tests in 86 parts, 78,284 checks. The first full run had 8 failures: 7 lists in the tests that did not know the new things yet, and the saddlebags, which
asked for a knife. All were put right. In the second run, on the final state, 85 parts passed (602 tests), and one, half of the raft tests, crashed inside the engine on a background thread.
That half (4 tests) then passed 36 times out of 36, 12 of them under a debugger. It looks like the known crash in the sound mixer, which is not proven, because the log was not kept. From
now on `tools/test.sh` keeps the whole log of a part that fails in `.cache/failed`. The Linux build passed its check with a picture, the Windows build under Wine as well. The macOS build
was made here and has not been started on a Mac. All measured levels are within their budgets.

## 30 December 2026: building on the spot, version 1.4.0

**Built.** Thirteen big things are no longer made in the hands: campfire, workbench, chest, bed, drying and smoke rack, rain barrel, sand filter, compost heap, hearth, kiln, well and raft. They are chosen in the crafting list, placed
with an outline that can be turned, and grow there piece by piece from a heap of their own material. Work can be left and gone on with, and what is half built is saved. Taking down gives back the material instead of a kit.

**Decided.** What is being built is a thing of its own and not an unfinished workbench or fire, so that nothing in the game can sleep in half a bed or light half a fire. Recipes, times and skills stayed as they were. A well no longer needs
a workbench beside it, because it belongs where the water is wanted.

**Found on the way.**

- A hearth said *not enough room* when one stood close to its wall. The point ahead lay outside the house then, at the height of the ground there. That was so before this version too. It is measured from the feet now.
- A last tiny part of a step never came to its end, and the survivor could not turn to the work any more. That could already happen at doors.
- The press that ended the work began it again in the same moment, and a press while the hands were still busy was lost. The first is kept back until the key is let go, the second counts for 0.8 seconds.
- The place followed the feet and not the look, so that it jumped to the side whenever one looked past oneself.
- The faint outline of what was missing covered the pieces that were already there, and the dome of the kiln came all at once. The pieces are laid up in courses now, and of the rest only the edges show.
- Kneeling at a hearth inside a house, one had one's head in the firebox.
- What a cheat had put down gave back real material when it was taken apart.
- After a kiln could no longer be made in the hands, a test that nobody makes one without having learnt it still passed, for the wrong reason. It looks at both ways of making things now.
- The page of 1.3.0 told people to download files called 1.2.0, because the names stood in the notes as plain text. A test compares them with the version now; it came after the full run and passed by itself.

**Last test run, `tools/test.sh`:** 570 tests in 80 parts, 66,956 checks. One failed: the test of learning by doing still tried to make a kiln in the hands. The test was corrected, and its file passed when run again. All
measured levels keep to their budgets, Ultra at a river and at a home only. The first measurement of Ultra at a river ended without a result, most likely because drawing in software needed more than the 3.7 GB of memory it was given; with 4.6 GB it came
through. The exported Linux build of 1.4.0 passed its check, and so did the Windows build under Wine. The macOS build was made, and has not been started on a Mac.


## 30 December 2026: fighting, version 1.3.0

**Built.** Blocking with a shield, a weapon, a tool or bare arms, on one button. A quick step aside. Boars that warn, charge in a line and throw people. Wolves that go round, take turns and give up. A hide shield, a bone vest, a
tusk helmet and a copper spear, all of them seen on the body. New movements recorded from people for the step and the stance, new movements for boar and wolf, new sounds. Bows on the screen for attacks from out of sight. A chapter in
the guide.

**Decided.** An attack is a plan with steps that can be seen, apart from the mind of the animal: whoever loses should know why. The pack takes turns, because several bites at once cannot be answered with one shield. The shield is worn, so
the hand stays free for the spear.

**Found on the way.**

- Two wolves could trot through each other: each was pushed aside more slowly than it walked. The check for it passed twice and failed the third time. The closer they are, the faster they now make room, and three runs in a row had no
  overlap at all.
- The red bow for a bite remembered the place it came from. A boar throws people two metres, so the bow then pointed somewhere else. It remembers the direction now.
- Stabbing without looking beat a whole pack, because every hit stopped a wolf. A hit now throws it back a little, and only one every few seconds stops it.
- A beaten pack came back at once when one wolf left the attack for a moment, because the pack then forgot how many it had been.
- With the triggers of a controller swapped in an older version, the new button got no place at all.
- Both spears were a thin line in the backpack. Their pictures show the tip now.
- On a phone the new button for blocking lay on the bar with the quick slots at two of five shapes of screen. The test for it was there already and found it. And one thumb steers while the other blocks, so nobody had a finger
  left to step aside. The guard now stays up for 0.6 s after the thumb has left it.
- Seen through the eyes of the survivor, inside a house, a raised axe or spear was below the picture. The hands go higher there.
- GitHub did not publish 1.2.0 the second time it was pushed: the computer it got was so slow that the tests ran 30 minutes instead of 18, and a limit against hanging cut one off. With a third of a processor the same happens here. The limits are wide now, and a failing check is
  written where it can be read without signing in.

**Last test run, `tools/test.sh`:** 545 tests in 77 parts, 63,062 checks, no failures. All measured levels keep to their budgets, Ultra at a river and at a home only. The exported Linux build of 1.3.0 passed its check, and so
did the Windows build under Wine. The macOS build was made, and has not been started on a Mac.


## 30 December 2026: building on uneven ground, version 1.2.0

**Built.** A platform on posts for slopes and shallow water. Stairs that go down up to six flights on posts of their own. A plank bridge between floors at any angle, or from a floor to the ground. Floors that line up with
the house beside them. A spade, with a digging movement recorded from a person, that levels the ground, and land that keeps its new shape. A chapter in the guide and a line in the controls.

**Decided.** The land still follows from the seed; what was dug is kept as heights on top of it, one for each metre that was touched. So a save grows only with the work done, and every older world can be dug in. The spade has a
single purpose, level ground at the height where one stood, because one button that always does the same is easier to understand than a set of tools for shaping land.

**Found on the way.**

- Animals, plants, tracks and furniture each asked the original land for its height. They ask the changed land now, or they would have stood in the air or in the soil.
- With a view from behind, the spot in the middle of the picture is often far away, and the spade only complained. It now works on the ground in front of the player, in the direction one looks.
- The preview of the new ground covered the person who stood in it. It lies on the ground now, with a grid and pegs.
- Seen from behind, the blade of the spade had holes, because some of its faces pointed inwards. That showed only on a picture made for something else, the icon.
- In a house, the spade offered to fill up soil under the floor one stood on.
- Stairs could be buried by filling up the ground around them, or left hanging by digging it away. The first cure did not work: the rule that keeps banks from getting too steep pulled the ground up against
  them all the same. What stands on a spot now comes before the shape of the bank.

**Last test run, `tools/test.sh`:** 521 tests in 74 parts, 61,732 checks. One failed: it still expected save version 11 instead of 12. That number was corrected and its file passed when run again. All measured
levels keep to their budgets, Ultra at the two heaviest places only.
The exported Linux build of 1.2.0 passed its check with a picture, and so did the Windows build under Wine. The macOS build was made, and has not been started on a Mac.


## 30 December 2026: on the water, version 1.1.0

**Built.** Driftwood, mussel beds and seaweed along the shores, resin from firs. A bucket. A jetty that is built with the mallet like any other part. A raft with a chest, a paddle to move it, a rope
to tie it to the jetty, and a way to climb out of the water. New sounds, a chapter in the guide, a group in the controls, and the raft on the map.

**Decided.** A raft is a station that floats, so launching, its chest, packing up and saving were there already. It is moved by hand and not by the physics engine: before every step the game asks whether there is
water under all of it and room above, and lets it slide along if not. So it cannot tip, sink or run aground, and it behaves the same on every computer. It never drifts away alone.

**Found on the way.**

- **Seaweed on dry land.** Beside a river the land counts from the level of the river, also where it lies lower than that beyond the bank. For what grows below the water, only real water counts now. A test looks at a
  thousand of them along the shores of two islands.
- The first piece of a jetty ended up to three metres from the shore, wherever one looked. Now it reaches back to dry land by itself.
- Whoever stood on a jetty was offered to drink through its boards.
- Seaweed was meant to grow down to 2.2 m, where nobody who stands can reach it. It ends at 1.4 m.
- On the pictures, seaweed looked like a few stiff leaves. It has twice as many blades now, narrower and bent over at the top. On the mini map its signs keep further apart, because it grows by the hundred.

**Last test run, `tools/test.sh`:** 495 tests in 70 parts, 60,877 checks, no failures. The exported Linux build of 1.1.0 passed its check with a picture,
and so did the Windows build under Wine. The macOS build was made, and has not been started on a Mac. All measured levels keep to their budgets.

## 29 December 2026: walls where one looks, version 1.0.1

Reported from play: walls sink into the ground, and nothing can be put on top of the upper ones.

**Found.** Three faults in how a look is turned into a place for a wall:

- Places were weighed by the middle of the wall, which is 1.2 m above the floor. A look at the floor beside an edge chose the right one of a large floor in 18 of 100 tries. Now the whole
  height of the wall counts, and it is 100 of 100.
- Looking over the top of a wall offered a place next to the player or behind their back, and looking at the wall itself did too. Now a look at a wall offers the place on top of it. Another kind of wall
  still takes its place, except along the upper end.
- Where a foundation lies one step higher than its neighbour, a look at its edge offered a wall on the lower one, with its lower half in the side of the higher one. It then blocked
  the right place. Whoever stands on the higher one is now offered the wall on that floor, and a sunken wall makes way for it and is paid back, unless something rests on it.

**Changed.** The first foundation may stand 60 cm above sloping ground instead of 45, and looks at the ground around it more closely. Where the ground differs by 1.2 to 1.6 m, nine cells fit on
one level in 97% of all places instead of 75%.

**The checks on GitHub.** A trial run of 1.0.0 passed all tests, and for the first time the Windows build started, drew, saved and loaded on a real Windows computer, and updated itself from an older
version by reloading and by quitting. Android opened its menu in the emulator, and then the check gave up on the world after 60 seconds: it now counts in seconds of the game. No Mac with an Apple chip
was free, so one with an Intel chip is asked as well.

**Last test run, `tools/test.sh`:** 476 tests in 66 parts, 60,209 checks, no failures. The Linux build of 1.0.1 passed its check with a picture.

## 29 December 2026: the last round, version 1.0.0

**Built.** Budgets for what each quality level may draw and store, and a scene that measures them in 40 seconds. Pictures shared between models. One careful reader for everything that
comes out of a save. A tidy way out of the game that every exit uses, and that saves when the window is closed. The test of an update now also plays the Windows build under Wine, and
GitHub's Windows and Mac computers update an older game with the files of a release before it is published.

An Xcode project for iPhone and iPad, asked for while the round was going on, with a reader that checks it without a Mac.

**Decided.** A faulty value costs that value, not the world: `Saved` replaces what makes no sense by what a new game would have. Only without its land a save is refused, and that is said.

**Found on the way.**

- **Quitting could hang.** Whoever quit within a moment after something new came into view left a program that never ended. Godot prepares its drawing on worker threads and waits for ever
  when it is told to end while some of that is still queued. The measuring scene did not end, and trying one thing after another led there. `Farewell` lets the queue run empty first.
- A save with nonsense in it, right checksum or not, stopped the loading halfway: forty places turned whatever they found into a number. Twenty rich saves with forty faults each now open,
  can be played, and are saved again.
- Closing the window did not save, though the menu says *Save and return to menu*.
- One of four long lives crashed in the sound mixer. The debugger showed it reading a volume setting that had just been freed: the engine keeps those for two frames, and a frame in such a test
  takes less than a millisecond. A small program that only changes volumes crashed in the same instruction at 120,000 frames per second, and never at 60. The game set the volume of seven
  loops in every frame, needed or not. It no longer does, and mixes none that cannot be heard.
- The same wood lay in seven models, and so seven times in graphics memory. 198 pictures became 122, the game file 46 MB smaller, and level Low needs 68 MB less.
- The careful reader was too careful once. It allowed the ground under a fence ten metres above or below the first piece, and a fence down a hill goes further. Found by reading every limit
  again before the release; a test now takes a fence forty metres down and compares all its pieces after loading.
- With its placeholder for the team taken out, Godot's Xcode project had lines that ended in `= ;`. Xcode would have called it damaged. The new reader found it.
- The first run of the new checks on GitHub stopped at unpacking the Windows build, with a program that is not there. The Mac check found no free computer. The Android check
  waited 50 minutes for a phone: one of Google's tools makes it in one folder, the other looks for it in another.

**Last test run, `tools/test.sh`:** 468 tests in 64 parts, 60,079 checks, no failures. The Linux build of 1.0.0 passed its check with a picture, the Windows build under Wine without and
with one. The game file of the iPhone project passed it without one. `tools/download_test.sh`: reloading and quitting passed for the Linux and the Windows build. `tools/long_play.sh`: 24 days
each on the islands 7, 42, 777 and 1234, all passed. Island 7 is the one that had crashed in the sound mixer.

## 29 December 2026: a home that is looked after, doors that hold, own eyes indoors, a cheat console, version 0.10.0

**Built.** Torch holders and tallow lamps for walls; a hearth whose chimney grows through floors and roof; a barred door, shutters; names for chests; mending by hand and at a bench; salt from the sea,
salted and smoked food, a smoke rack; a sand filter; roasted food that burns; a chapter of the guide about all of it. Before that, after a report from play: closed doors, floors and
walls that hold in a house, the view through one's own eyes under a roof, shoulders that turn, a hand that opens the door. Controls for fingers and updates in pieces came along from
the work on milestone 9. Save version 10.

The console for debug builds became one for everybody: 18 cheats that last, two with a number, some 30 that happen once, suggestions while one types, and buttons for fingers and controllers.
Cheats are kept with the game they were typed in.

**Decided.** Asked for before milestone 9: *Home* and *Tools and food*. A light on a wall is a station with fuel, a hearth counts as a campfire, and salted food as raw food, so recipes, guide and
saves needed nothing of their own. A plain door gives way to hungry wolves in a dark house, or nobody would need a bar. Whoever sleeps behind any shut door stays safe.

Cheats change the rules in one place, so hunger, cold and wear needed no exceptions. `everything` leaves out flying, being unseen, light and standing time, because those change the game more than they help.

**Changed.** Hungry wolves push a plain door open after seven seconds when no light burns inside. Grass no longer grows through fires, tubs and chests.

**Found on the way.**

- The card of the guide lay half under the mini map, so its title could not be read. It hangs below the map now, and what the hands are busy with moved to the lower right.
- The crafting window did not use the height it had, because it asked for its size before it knew what it would show. One of three materials could be seen; now all.
- A lamp hung elsewhere than its preview had shown: kneeling down moves the eyes. The place is now kept from the moment of the click.
- Burnt food came out as nothing, because taking a stack empties it. The test found it.
- A white ball of light in a picture of the smoke rack looked like a fault of the fire. It was the fire's light on the lake: the scene had put the rack into the water, where the game allows nothing.

- "Nothing wears out" did not reach torches, which burn down by the clock and not by use. Landing after a flight over the lake ended on its bed, and gifts stood under water.
- Only gathering tools said that they would break soon. Now every tool does that can be mended.
- A button that was merely chosen looked exactly like a cheat that was switched on.

**Last test run, `tools/test.sh`:** 459 tests in 59 parts, 59,060 checks, no failures. A test of running and flying at ten times the speed came after it and passed with the other cheat tests.
The run before had two failures, both in tests that expected the old order of the guide and of the food list.

**Exports.** Linux, Windows, macOS and Android were built. The Linux build played itself and passed, and its definitions are those of the project. The Windows build passed under Wine, for the first time with
a drawn picture. macOS and Android were built only; nothing here can start them.

## 29 December 2026: movement, music, own keys, easier to use, difficulty in detail, version 0.9.0 (milestone 8)

**Built.** Feet that reach for slopes and stairs; recorded movements for chopping, breaking stone, gathering, picking, drinking, eating, hammering, jumping, swimming, lying down and
getting up; ten pieces of music that follow place, hour and danger; rooms that muffle the outside; own keys and buttons; one press instead of holding, and walking on by itself; three
sizes of text, strong contrast, help with colours, captions, calm camera and light, names of controls for screen readers; ten dials for the difficulty. Save version 9.

**Decided.** A key that is taken swaps places. One press becomes holding in the input, so that no action has to know about it. Dials multiply the chosen level. Music is rare on
purpose.

**Changed.** Thirst on Settler 3.6 to 3.3 and on Hardened 5.2 to 4.8 per hour, running from 1.6 to 1.4 times the need at rest. Most people run all the time, and enough water for 17
minutes of it left little time to explore. This was calculated; no players have reported on it.

**Found on the way.** The left hand was up to 14 cm off the handle while chopping. With one press instead of holding, a press during another movement got stuck and it took two more to
open a fire; only real work goes on now. The centre dot lay over open screens. Long names of keys were cut off with the biggest text.

**A review of everything solid** came before the release, after a report from play: things that were built could not be taken down, roofs did not close, and one could go through what was placed.

- *Going through.* Walls held in every test, also in 0.8.0. The gap was the furniture: at most 45 cm high for the feet, so one ran over a well, a bed, a chest or a compost heap. It has a steep
  outline now that stops only people. A new test compares what one sees with what is solid for every model. It found clay banks without any outline, fences that hung in the air on slopes, and
  holes in the wreck, the tent, the hide and the watchtower. Animals ignored furniture and fires, and the survivor walked through animals.
- *Roofs.* Every piece was planned by itself, so a house three cells wide got slopes of one height in four directions, and a corner could not be closed. A roof is now
  worked out for the whole house. The first models had 20 MB of straw and cord; with lighter ones the file grew from 8.6 to 11.3 MB.
- *Taking down.* It worked, but only with the mallet in the hand, and a small line at the edge was all that told of it. Furniture could be packed up only on its own screen, where the button was missing
  while something was inside. Now the hint stands in the middle, one key works for everything, and buttons say why they do not.
- *Falling onto things.* The first outline ended in a point, and whoever fell exactly onto it stayed there, two metres above the ground. The old test of the campfire found it. One slides off now.
- *Speed.* Planning a roof took up to 32 ms in a hall of 315 parts, sixteen times a second. The plans are kept until the house changes: 3.4 ms once, then 0.5 ms.
- A building that was taken down stayed in memory for good, 22 small objects each. Its own signal held it.

**Not checked by a person:** how music and rooms sound, and whether the help for eyes, ears and hands really helps those who need it.

**Last test run, `tools/test.sh`:** 378 tests passed, 0 failed.

The plans of roofs were made faster after that. Then the tests of building, roofs, taking down, the guide and the project files ran again and passed.

| Suite | Tests |
| --- | --- |
| Units | 202 |
| Building | 11 |
| Caves | 3 |
| Comfort | 8 |
| Crafting | 13 |
| Downloads | 10 |
| Exploring | 10 |
| Gardening | 5 |
| Gathering | 8 |
| Guide | 7 |
| Hunting | 7 |
| Map | 11 |
| Moving | 5 |
| Outlines | 3 |
| Player | 6 |
| Roofing | 5 |
| Saving | 6 |
| Screens | 14 |
| Streaming | 5 |
| Taking down | 5 |
| Updates | 9 |
| Water | 7 |
| What is solid | 6 |
| Wildlife | 12 |

## 29 December 2026: places, caves, skills, copper and leather, version 0.8.0 (milestone 7)

**Built.** Fourteen kinds of places, about 105 on each island, placed by the seed; caves and mines that are walked into without loading; chests, 21 pages with the story of
the *Alder Wren*, rumours on the map; six skills; fifteen recipes to learn, each in two ways; clay, kiln, pots, charcoal, leather, tallow, copper, a lantern, clothes for hands
and feet; a journal with notes; paintings in a cave; silence as a warning; a guide chapter about exploring. Save version 8.

**Decided.** Pages belong to kinds of places and come in order, so none can be missed. What an old game built wins over new places. Skills only grow and start where everybody
was before.

**Found on the way.** The test of ten islands found places too close together, a cave that opened into water and a cairn on a peak nobody can climb; now a way on foot is
part of the plan. Walking up the watchtower showed that its flights turned the wrong way and that the last landing was too low for a head: pictures had not shown it. Chests were
low enough to step onto. The guide hardly ever noticed that somebody read tracks, since 0.6.0. The first cave cost 24 ms in one frame, and is now prepared while loading.

**Last test run, `tools/test.sh`:** 318 tests passed, 0 failed.

| Suite | Tests |
| --- | --- |
| Units | 174 |
| Building | 11 |
| Caves | 3 |
| Crafting | 13 |
| Downloads | 10 |
| Exploring | 10 |
| Gardening | 5 |
| Gathering | 8 |
| Guide | 7 |
| Hunting | 7 |
| Map | 11 |
| Player | 6 |
| Saving | 6 |
| Screens | 14 |
| Streaming | 5 |
| Updates | 9 |
| Water | 7 |
| Wildlife | 12 |

## 29 December 2026: water, food and injuries, version 0.7.0 (second part of milestone 6)

**Built.** Tainted and clean water with rain barrel, well, waterskin and boiling; an illness of the stomach; food that ages by the warmth of its place, in the
backpack, chests, fires and on the ground; what one eats changes healing and stamina; bleeding wounds, infection, sprained ankles and their cures; signs
for all of it above the needs; seasons of a chosen length; snow on furniture; tracks that rain washes away; a last guide chapter about staying healthy. Save version 7.

**Decided.** Tainted water adds up instead of striking by chance, so that it can be learnt. Illness weakens but never kills alone. Reeds stay a plant of the
wetlands, and the guide leads there.

**Found on the way.** The guide of 0.6.0 sent people looking for reeds beside the lake, where none grow: a test of a whole year noticed that the nearest stand is 600 m away.
A rain barrel ran dry in a dry winter and now fills faster. The filled waterskin had pushed the meals from the top of the food recipes.

**Last test run, `tools/test.sh`:** 288 tests passed, 0 failed.

| Suite | Tests |
| --- | --- |
| Units | 158 |
| Building | 11 |
| Crafting | 12 |
| Downloads | 10 |
| Gardening | 5 |
| Gathering | 8 |
| Guide | 7 |
| Hunting | 7 |
| Map | 11 |
| Player | 6 |
| Saving | 6 |
| Screens | 14 |
| Streaming | 5 |
| Updates | 9 |
| Water | 7 |
| Wildlife | 12 |
## 29 December 2026: guide, weather, farming, crafting screen, version 0.6.0 (first part of milestone 6)

**Built, asked for by the owner.** A guide from the first step to a house, a garden and the hunt; a mini map; fires nobody can walk through; easier filling of
bowls; lying down anywhere; a new crafting screen that shows what is made from what and makes the parts too; animations for making and building instead
of a bar; a day of two real hours without a setting.

**Built for milestone 6.** Weather and seasons that are seen and heard, rain on fires and gardens, farming with three crops and berry bushes. Save version 6.

**Decided.** With a two-hour day everything alive would nearly stand still, so there are two times: the clock and lived time (`WorldClock`). A 20-hour day was
tried on paper and dropped by the owner.

**Found on the way.** The mini map had taken the key that marks the place one stands at. It moved to V, and a test now refuses two actions on one key.

## 29 December 2026: help in the game, version 0.5.1

**Built,** after the owner found no help anywhere: a screen with all controls and a page about the first day (H, main menu, pause menu), a card with first steps
that ticks itself off, and a line about how the thing in the hand is used.

**Found on the way.** The release workflow on GitHub ran for the first time and published 0.5.0 without a fault.

## 29 December 2026: milestone 5, version 0.5.0

**Built.** Seven kinds of animals with senses, moods, herds, tracks and blood, counted for the whole island and given bodies near the player; spear,
bow, arrows, fishing rod, snare, fish trap, cutting up, roasting and drying, fur bedroll; wolves at night that fear fire. Asked for by the owner: a map that
fills in, markers with name, sign and colour, a compass, following and travelling; downloads that update themselves from GitHub releases. Also a
credits screen with every licence, a workflow that tests, exports and publishes a new version, save version 5.

**Last test run, `tools/test.sh`:** 223 tests passed, 0 failed.

| Suite | Tests |
| --- | --- |
| Units | 123 |
| Building | 11 |
| Crafting | 9 |
| Downloads | 10 |
| Gathering | 8 |
| Hunting | 7 |
| Map | 11 |
| Player | 6 |
| Saving | 5 |
| Screens | 9 |
| Streaming | 5 |
| Updates | 9 |
| Wildlife | 10 |

`tools/download_test.sh`: an exported Linux game updated itself to a newer export, once by reloading and once by quitting; both passed.

**Exports.** Linux, Windows and macOS were exported. The Linux release build passed the smoke test, which now also meets deer, draws the map
and finds a marker again after loading. The other two were not started.

**Problems worth remembering**

- Released Godot programs refuse `--main-pack` and `--path`. A game that wants to update itself has to replace its own `.pck`.
- `HTTPClient` hands out the headers of an answer only once.
- Tests at a fixed frame rate run faster than the clock. Work on other threads has to be waited for in real time.
- An empty folder for the user's files hides nothing: a test that only passed with a filled cache failed there.
- Footprints smaller than a few pixels vanish without mipmaps, and dark prints on dark ground need a lighter rim.

## 29 December 2026: updates, version 0.4.1

**Built.** A game that runs from its Git clone notices a new push, installs and checks it in a side folder, says so on a small
card, and on Reload saves, switches, restarts in the same window place and goes on in the same save. A switch in the settings. A full list of known limitations.

**Last test run, `tools/test.sh`:** 151 tests passed, 0 failed. `tools/update_test.sh`: from the menu and from a running game, both passed.

**Found on the way.** Two test games at once used up the development machine's 8 GB, so test programs now run inside a memory limit.

## 28 December 2026: milestone 4, version 0.4.0

**Built.** Seventeen building parts in timber and stone on a grid per building, with support, a preview that says why
something does not fit, a warning before other parts fall, full refunds and stone in the place of timber; doors that
open away from you; shelter measured from the parts, and rooms warmed by a fire; chest, storage basket, workbench,
drying rack, reed mat and bed; rest as a fifth need and sleep through the night; boards, cut stone, dried berries and nettles, nettle tea; a mallet;
new sounds; brighter rooms by day; steps up to 45 cm without a jump; save version 4.

**Last test run, `tools/test.sh`:** 142 tests passed, 0 failed.

| Suite | Tests |
| --- | --- |
| unit | 89 |
| test_building | 11 |
| test_crafting | 9 |
| test_player | 6 |
| test_gathering | 8 |
| test_saving | 5 |
| test_screens | 9 |
| test_streaming | 5 |

**Exports.** Linux, Windows and macOS were exported. The Linux release build passed the smoke test, which now also
builds a hut, fills a chest and finds both after loading. The other two were not started.

**Problems worth remembering**

- Searching only the cells near the end of the view misses what one looks at. The planner follows the whole line of sight.
- Floors level with the tops of walls flicker. The boards are drawn 12 mm higher.
- Things under a roof must not mirror the sky, or they shine blue.
- The engine's figure for physics time is the longest step of the last second, so a measurement has to wait first.
- The smoke test printed PASS and "took too long" together, and the export script saw only the first. Any FAIL now counts.
- An exported game compiles its shaders again in an empty home folder, which takes two minutes in software. The smoke
  test keeps that cache between runs.

## 28 December 2026: milestone 3, version 0.3.0

**Built.** Eighteen recipes as data and a queue for hands and stations; stone knife, axe and pickaxe; campfire with
fuel, tinder, flames, light and cooking; torch; bowls and boiled water; six cooked foods and drinks; hat, cape and pack basket, worn
and visible; warmth, wetness and air temperature; breakable boulders; crafting and campfire screens; worn row in the
backpack; save version 3. Water has a faint sheen at night. Screens now fit the window at every interface size: before, the crafting screen
and the list of saves were cut off at the largest.

**Last test run, `tools/test.sh`:** 112 tests passed, 0 failed.

| Suite | Tests |
| --- | --- |
| unit | 73 |
| test_crafting | 9 |
| test_player | 6 |
| test_gathering | 8 |
| test_saving | 5 |
| test_screens | 6 |
| test_streaming | 5 |

**Exports.** Linux, Windows and macOS were exported. The Linux release build passed the smoke test, which now also
makes a cord, lights a fire and finds it burning after loading. The other two were not started.

**Problems worth remembering**

- Keep the real pieces of wood in a fire, not only the minutes. Otherwise taking it apart can create wood.
- A shader that places its own vertices needs `skip_vertex_transform`, or they are moved twice.
- Jumping the clock in a photo script burns down every fire on the island.
- The smoke test ran out of time because software drawing drew the world behind the loading screen. It now draws
  only where that proves something.
- Release builds hold back their output unless they run in a terminal (`docker run -t`).

## 28 December 2026: milestone 2, version 0.2.0

**Built.** An island generator with climate, five biomes, rivers, lakes and a coast; streaming of chunks, distant land
and forests; generator versions and save version 2; reeds, dead trees and scrub; steps on snow and mud; region names;
`find` for biomes. The walk was replaced after the user said it looked like a robot: standing, walking,
running, sprinting and the crouched walk are now recorded from people, the body leans into turns, and speeding up
takes a moment longer. Shadows by day and the whole night are brighter.

**Last test run, `tools/test.sh`:** 84 tests passed, 0 failed.

| Suite | Tests |
| --- | --- |
| unit | 55 |
| test_player | 6 |
| test_gathering | 8 |
| test_saving | 5 |
| test_screens | 5 |
| test_streaming | 5 |

**Exports.** Linux, Windows and macOS were exported. The Linux release build passed the smoke test. The other two were not
started.

**Problems worth remembering**

- Hollows on a coarse grid flood into square lakes. Keep only deep ones and let the shore follow the real land.
- A river may not drain the lake it runs into. Raise the river there instead.
- After a teleport the player stands nowhere until the ground was touched, or an autosave can slip in while swimming.
- A photo run that is stopped leaves the old pictures. `tools/photos.sh` now removes them first.
- New sounds go at the end of `build_audio.py`, or the random numbers of all others change.

## 28 December 2026: milestones 0 and 1, version 0.1.0

**Inspection.** The workspace held no game project, engine or assets. The project was started from an empty folder,
and nothing existing was changed.

**Built.** World generation, player, camera, animation, gathering, backpack, survival, day and night, sound, HUD,
menus, saves, settings, debug console, smoke test, asset scripts, tests, exports for three systems.

**Last test run, `tools/test.sh`:** 70 tests passed, 0 failed.

| Suite | Tests |
| --- | --- |
| unit | 46 |
| test_player | 6 |
| test_gathering | 8 |
| test_saving | 5 |
| test_screens | 5 |

**Exports.** Linux, Windows and macOS were exported. The Linux release build passed the smoke test. The other two were not
started, because no such computer was available.

**Problems worth remembering**

- Vertex colours in a glTF file tint the material. Only foliage may carry them.
- Setting anchors in code keeps the old offsets. Use `set_anchors_and_offsets_preset`.
- Making convex collision shapes is slow. Do it while loading, once per model.
- Setting the parts of a graphics batch one by one is slow. Write the whole buffer at once and keep its size.
- With software drawing, one frame can take more than half a second. Switch 3D drawing off while waiting, before
  suspecting the game.
