# Asset and licence register

Everything in the game is original work, public domain (CC0), free motion capture, or under the SIL Open Font License
or CC BY 4.0. The two motion libraries below must be named in the credits; the game does so under *Credits* in the main menu,
from `assets/credits.txt`. Nothing needs
to be paid for, and nothing was taken from another game.

## Poly Haven, CC0 1.0

Downloaded at 1K resolution through Poly Haven's public API. `tools/assets/manifest.json` lists the address, size
and checksum of all 116 files. `tools/assets/build_nature.py`, `build_crafted.py` and `build_building.py` turn them into the game's own models.

| Source | Kind | Used for |
| --- | --- | --- |
| [island_tree_02](https://polyhaven.com/a/island_tree_02) | Model | Leaves of the alders |
| [fern_02](https://polyhaven.com/a/fern_02) | Model | Ferns |
| [shrub_03](https://polyhaven.com/a/shrub_03) | Model | Berry bushes, scrub |
| [dry_branches_medium_01](https://polyhaven.com/a/dry_branches_medium_01) | Model | Fallen branches and sticks |
| [wooden_axe_03](https://polyhaven.com/a/wooden_axe_03) | Model | The hatchet |
| [grass_medium_01](https://polyhaven.com/a/grass_medium_01) | Model | Grass tufts |
| [nettle_plant](https://polyhaven.com/a/nettle_plant) | Model | Nettles |
| [rock_moss_set_01](https://polyhaven.com/a/rock_moss_set_01) | Model | Boulders |
| [rock_moss_set_02](https://polyhaven.com/a/rock_moss_set_02) | Model | Boulders |
| [wicker_basket_02](https://polyhaven.com/a/wicker_basket_02) | Model | Pack basket, storage basket |
| [sweet_potato](https://polyhaven.com/a/sweet_potato) | Model | Reed root, raw and roasted |
| [forrest_ground_01](https://polyhaven.com/a/forrest_ground_01) | Texture | Meadow soil |
| [forest_leaves_03](https://polyhaven.com/a/forest_leaves_03) | Texture | Forest floor |
| [rock_face_03](https://polyhaven.com/a/rock_face_03) | Texture | Mountains and rocky ground |
| [river_small_rocks](https://polyhaven.com/a/river_small_rocks) | Texture | Shore |
| [pine_bark](https://polyhaven.com/a/pine_bark) | Texture | Fir bark and logs |
| [bark_brown_02](https://polyhaven.com/a/bark_brown_02) | Texture | Alder bark, dead trees, surface of the dried meat |
| [aerial_rocks_02](https://polyhaven.com/a/aerial_rocks_02) | Texture | Loose stones |
| [burned_ground_01](https://polyhaven.com/a/burned_ground_01) | Texture | Ash and charred wood of the campfire |
| [raw_plank_wall](https://polyhaven.com/a/raw_plank_wall) | Texture | Split wood, handles, bowls, boards, beams |
| [rustic_stone_wall_02](https://polyhaven.com/a/rustic_stone_wall_02) | Texture | Stone walls and foundations |
| [thatch_roof_angled](https://polyhaven.com/a/thatch_roof_angled) | Texture | Thatched roofs |

Licence: <https://polyhaven.com/license>

## MakeHuman, CC0 1.0

Used by `tools/assets/build_character.py` for the survivor. Only data released as CC0 is used. MakeHuman's program
code is AGPL; it is neither used nor shipped.

| Source | Used for |
| --- | --- |
| [makehuman](https://github.com/makehumancommunity/makehuman), commit `a8bc2d54` | Base body, body shapes, skeleton and skin weights |
| [System asset pack](https://files.makehumancommunity.org/asset_packs/makehuman_system_assets/makehuman_system_assets_cc0.zip), SHA-256 `b542127a…` | Skins of three ages, eyeballs, `male_casualsuit05`, `shoes01`. Of the eyebrows and lashes only where they grow |

## Animals, OpenGameArt, CC0 1.0

Fetched by `tools/assets/fetch_animals.py`, each file checked by SHA-256. `tools/assets/build_animals.py` runs in Blender
(`tools/docker/blender`) and turns them into the game's own models: with new proportions, coats and movements.

| Source | By | Used for |
| --- | --- | --- |
| [Old deer, male](https://opengameart.org/content/old-deer-male) | CDmir | Stag |
| [Deer, female](https://opengameart.org/content/deer-female) | CDmir | Doe, and changed into the goat |
| [Rigged horse](https://opengameart.org/content/rigged-horse) | Lyndon Daniels | Horse |
| Chicken, animated, and Rooster, animated (opengameart.org) | CDmir; their pictures come from photographs by Rick Hoppmann | Hen and cock |
| [Rabbit](https://opengameart.org/content/rabbit-0) | CDmir | Hare |
| [Esox, animated fish](https://opengameart.org/content/esox-animated-fish) | CDmir | Pike, and changed into perch and trout |
| [Boar](https://opengameart.org/content/boar) | Teh_Bucket | Boar |
| [Wolf](https://opengameart.org/content/wolf-1) | Micket | Wolf, and changed into the fox. Offered under several licences; used under CC0 |

The duck was modelled by the script itself.

## Motion capture

Fetched by `tools/assets/fetch_motion.py`, put onto the survivor by `tools/assets/motion.py`.

| Source | Terms | Used for |
| --- | --- | --- |
| [Carnegie Mellon Motion Capture Database](http://mocap.cs.cmu.edu), BVH conversion by Bruce Hahne, [copy at commit `09a07f54`](https://github.com/una-dinosauria/cmu-mocap/tree/09a07f54f3bbb58797325f009282d0b2048a2871) | "Free for use in research and commercial projects worldwide" | Walk (`08_03`), run (`09_09`), sprint (`127_06`), leap (`127_25`), jump and landing (`16_01`), chopping (`79_01`), digging (`79_04`), breaking stone (`80_71`), gathering and drinking (`111_18`), picking (`80_08`), eating (`79_15`), hammering (`62_07`), swimming (`126_03`), lying down and getting up (`113_08`), stepping aside, ahead and back (`83_13`, `83_16`, `83_49`), standing on guard (`76_04`), falling (`127_25`), dying (`140_04`, `90_18`, `139_16`). Eating from a bowl, drinking and bandaging build on `79_15`, treading water and picking up in it on `126_03`. All were changed: hands put on handles, feet on the ground, ends joined |
| [100STYLE](https://zenodo.org/records/8127870) by Ian Mason, Sebastian Starke and Taku Komura | CC BY 4.0, changes were made | Standing (`Neutral_ID`), crouching (`Crouched_ID`), crouched walk (`Crouched_FW`) |

Text for the credits: "The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with
funding from NSF EIA-0196217." and "100STYLE dataset, Ian Mason, Sebastian Starke, Taku Komura, CC BY 4.0, adapted."

## Voices, CC0 1.0

Fetched by `tools/assets/fetch_voice.py`, made readable by `decode_voice.py` (in Blender) and cut, cleaned and brought to one loudness by `build_voice.py`.

| Source | By | Used for |
| --- | --- | --- |
| [15 vocal male strain, hurt, pain and jump sounds](https://opengameart.org/content/15-vocal-male-strainhurtpainjump-sounds) | qubodup | Man: effort, jumps, pain |
| Clips of the collection [FSD50K](https://zenodo.org/records/4060432), from Freesound; only those released as CC0 | SoundsForHim, Drkvixn91, Artmasterrich, georgisound, ckvoiceover, qubodup | Man: gasping, panting, coughing, sneezing, yawning, sighing, dying |
| [Female RPG voice starter pack](https://opengameart.org/content/female-rpg-voice-starter-pack) | cicifyre | Woman: effort, jumps, pain |
| Clips of FSD50K, from Freesound, CC0 | Reitanna | Woman: everything else |

The numbers of the clips are in `fetch_voice.py`.

## Fonts, SIL Open Font License 1.1

| Font | Copyright | Licence text |
| --- | --- | --- |
| Marcellus | 2012 Brian J. Bonislawsky, Astigmatic | `assets/fonts/Marcellus-OFL.txt` |
| Alegreya Sans | 2013 The Alegreya Sans Project Authors | `assets/fonts/AlegreyaSans-OFL.txt` |

The licence texts must stay with the game. The fonts may not be sold on their own.

## Original work

| What | Made by |
| --- | --- |
| Every sound but the voices: wind, water, crickets, birds, owl, steps, tools, mending, building, doors, bars, shutters, fire, blows on shield and wood, boar and wolf, goats, hens, horses and their hooves, milking, shearing, interface | Synthesised by `tools/assets/build_audio.py`. No recordings are used |
| Ten pieces of music and their theme | Composed and played by `tools/assets/build_music.py`, packed with `oggenc` (vorbis-tools). No recordings or samples are used |
| All hair, beards, eyebrows and lashes, with the pictures of hairs, of the iris and of pores (`strands.png`, `eye.png`, `pores.png`) | Grown and painted by `tools/assets/grow.py`. `shaders/hair.gdshader`, `fine_hair.gdshader`, `skin.gdshader` and `eye.gdshader` colour and light them |
| Tones between the skins | Mixed by `tools/assets/build_character.py` from the sources above |
| Worn, stained and torn clothes | `shaders/worn_cloth.gdshader` |
| Spoon | `tools/assets/build_garden.py`, dressed with the sources above |
| Reed cape, straps of the basket | Made by `tools/assets/build_character.py` |
| Hide shield, tusk helmet, copper spear, tusks | `tools/assets/build_fighting.py`, dressed with the sources above |
| Bone vest | `tools/assets/build_character.py` |
| Warning, reeling and rushing of boar and wolf; movements of horse, goat, hen and cock; coats of wolf, fox, boar and goat; halter, reins and saddlebags | Generated and painted by `tools/assets/build_animals.py` |
| Fringe of the coats | `shaders/fur.gdshader` |
| Cut grass, hay, egg, cheese, goat hair, dung, halter, saddlebags, wool cap, trough, nest, gate | `tools/assets/build_keeping.py`, dressed with the sources above; knitting, shells and fleece are painted by the same script |
| Stone tools, cord, torch, campfire, bowls and meals | `tools/assets/build_crafted.py`, dressed with the sources above |
| Walls, floors, roofs, stairs, fences, doors and furniture | `tools/assets/build_building.py`, dressed with the sources above |
| Shingle and slab roofs, steep roofs | `tools/assets/build_roofs.py`, dressed with the sources above |
| Small and wide windows, panes, roof window, open and railed frames, railing, steep gables | `tools/assets/build_openings.py`, dressed with the sources above |
| Grey wood, moss, holes and missing boards of worn houses; lightning | `shaders/wear.gdshaderinc`, `bolt.gdshader` and `scripts/weather/bolt.gd` |
| Torch holder, lamp, hearth, chimney, barred door, shutters, smoke rack, sand filter, salted, smoked and burnt food | `tools/assets/build_home.py`, dressed with the sources above |
| Driftwood, mussels, seaweed, resin, bucket, paddle, shell knife, jetty and raft | `tools/assets/build_shore.py`, dressed with the sources above; the seaweed is painted by the same script |
| Kelp, pondweed, oysters, ice, net, still, bottle | `tools/assets/build_sea.py`, dressed with the sources above; plants, net, shells and ice are painted by the same script |
| Mackerel, cod and flounder | `tools/assets/build_animals.py`, on the body of the pike, with painted coats |
| Water seen from below, cracks and broken ice | `shaders/under_water.gdshader`, `ice_cracks.gdshader`, `broken_ice.gdshader` |
| Reaching for something while swimming and diving | Generated by `tools/assets/build_character.py` |
| Spade, platform, posts, bridge | `tools/assets/build_hillside.py`, dressed with the sources above |
| Rain barrel, well, waterskin, splint, poultice, spoiled food | `tools/assets/build_water.py` and `build_care.py`, dressed with the sources above |
| Duck, spear, bow, arrows, rod, traps, hide, meat, bone, feather | `tools/assets/build_animals.py` and `build_hunt.py` |
| Caves and mines | Shapes by `tools/assets/build_caves.py`, dressed with the sources above |
| Camps, cottages, wreck, tower, standing stones, hide, cairn, kilns, chests, pages | `tools/assets/build_places.py`, dressed with the sources above |
| Cave paintings | Drawn by `tools/assets/build_paintings.py` |
| Clay, copper, leather, lantern, pots, kiln | `tools/assets/build_finds.py`, dressed with the sources above |
| Jacket, boots and gloves of leather | Made by `tools/assets/build_character.py` |
| The stories of the *Alder Wren* and the *Sabine* and their pages | Written for this game, `data/pages/` |
| Tracks and blood on the ground | Drawn by `build_hunt.py`, `shaders/trail.gdshader` |
| The map | Measured from the land by `scripts/map/map_survey.gd`, drawn by `shaders/map.gdshader` |
| Reeds | Drawn by `tools/assets/build_nature.py` |
| Twigs, needles and boughs of the firs | Drawn needle by needle by `tools/assets/fir.py`, which also photographs its own boughs for the simpler models |
| Shapes of trees, plants, boulders and items | `tools/assets/build_nature.py`, dressed with the sources above |
| Terrain, water, sky, foliage, flame and smoke shaders | `shaders/` |
| Game icon, interface symbols, signs of the markers, symbols on the buttons for fingers | SVG files in the project root and `assets/ui/` |
| Icons for the Android launcher | Drawn from the game icon by `tools/assets/launcher_icons.gd` |
| Item icons, menu picture, pictures in the documents | Rendered from the game itself |

## Engine

Godot Engine 4.8, MIT licence. A release must show Godot's licence and those of its third-party parts. The game shows
them under *Credits*, taken from the engine itself, together with the texts of the font licences.

## Adding an asset

1. Check that the licence allows commercial use, changes and redistribution. CC0 is preferred.
2. Add the source to `tools/assets/sources.json`, or to a pinned fetch script with a checksum.
3. Convert it with a script in `tools/assets/`, so the result can be made again.
4. Add a row here in the same change, and a line in `assets/credits.txt`.
