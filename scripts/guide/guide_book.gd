class_name GuideBook
extends RefCounted
## What the guide teaches, chapter by chapter. A step is done when one of its `done` words
## is true; see Guide.is_true for what they mean. Adding a step means adding an entry.
##
## make: item that is crafted, its ingredients are listed.  need: items to have.
## parts: pieces of a house, their material is listed.  seek: where the pin points to.
## seek may also be place:KIND,KIND for one that was not found yet, or find:chest, find:page.
## A key that begins with @ is an action and shows the key it really has.
## `touch` replaces `how` for players who use their fingers, where the words would not fit.

const CHAPTERS: Array[Dictionary] = [
	{"id": &"feet", "title": "Find your feet", "about": "The keys you need all the time.", "steps": [
		{"id": &"walk", "title": "Walk around", "how": "Hold {sprint} to run, or press {keep_walking} to go on without a hand on the keys.", "touch": "Put your left thumb down and push. All the way out you run. Push up to the arrows and let go to walk on by itself.", "keys": ["@move_forward", "@move_left", "@move_back", "@move_right"], "pad": ["@move_forward"], "done": ["did:walked"]},
		{"id": &"look", "title": "Look around", "how": "The world is as wide as it looks.", "touch": "Move your right thumb over the picture. The world is as wide as it looks.", "keys": ["Mouse"], "pad": ["@look_left"], "done": ["did:looked"]},
		{"id": &"gather", "title": "Gather something", "how": "Go up to a plant, a branch or a stone and hold {key} until you have it.", "keys": ["@interact"], "pad": ["@interact"], "seek": "resource", "done": ["did:gathered"]},
		{"id": &"pack", "title": "Look into your backpack", "how": "Drag what you use often into the first row. Those are the keys 1 to 8.", "touch": "Drag what you use often into the first row. It is always at the bottom of the picture: tap it there to take it in your hand.", "keys": ["@inventory"], "pad": ["@inventory"], "done": ["did:saw_pack"]},
		{"id": &"craft", "title": "See what you can make", "how": "What you can make already stands at the top.", "keys": ["@crafting"], "pad": ["@crafting"], "done": ["did:saw_crafting"]},
		{"id": &"map", "title": "Open the map", "how": "Click on it to set markers. You can follow one, or travel there.", "touch": "Tap it to set markers. You can follow one, or travel there. Two fingers bring it nearer.", "keys": ["@map"], "pad": ["@map"], "done": ["did:saw_map"]},
	]},
	{"id": &"body", "title": "Look after yourself", "about": "Water, food, tools, fire and a place to sleep.", "steps": [
		{"id": &"drink", "title": "Drink", "how": "Stand at the edge of the water, look at it and hold {key}.", "keys": ["@interact"], "pad": ["@interact"], "seek": "water", "done": ["did:drank"]},
		{"id": &"eat", "title": "Eat something", "how": "Pick berries, choose them with {quick_next} or a number key, then {click}.", "touch": "Pick berries, tap them in the quick bar, then tap Use.", "keys": ["@use_item"], "pad": ["@use_item"], "seek": "berry_bush", "done": ["did:ate"]},
		{"id": &"cord", "title": "Twist a cord", "how": "Nettles give the fibre. Almost everything you build needs cord.", "keys": ["@crafting"], "pad": ["@crafting"], "make": &"cord", "done": ["did:made:cord", "has:cord"]},
		{"id": &"knife", "title": "Make a stone knife", "how": "First strike a stone into flakes, then bind a flake to a stick.", "keys": ["@crafting"], "pad": ["@crafting"], "make": &"stone_knife", "done": ["did:made:stone_knife", "has:stone_knife"]},
		{"id": &"fire_kit", "title": "Gather for a campfire", "how": "Stones for the ring, sticks and some fibre. You want to have it before dark.", "keys": ["@crafting"], "pad": ["@crafting"], "make": &"campfire_kit", "done": ["can:campfire_kit", "has:campfire_kit", "stands:campfire", "did:placed:campfire"]},
		{"id": &"fire_place", "title": "Build the campfire", "how": "Choose it in the crafting list, look for level ground and {click}. You put it together right there. Rain puts a fire out, so a roof over it is worth a lot.", "keys": ["@crafting", "@use_item"], "pad": ["@crafting", "@use_item"], "make": &"campfire_kit", "done": ["stands:campfire", "did:placed:campfire"]},
		{"id": &"fire_light", "title": "Light it", "how": "Open the campfire, add sticks or logs, then light it with plant fibre.", "keys": ["@interact"], "pad": ["@interact"], "need": {&"stick": 2, &"plant_fibre": 1}, "seek": "station:campfire", "done": ["did:lit", "lit"]},
		{"id": &"cook", "title": "Cook a meal", "how": "Reeds have roots you can roast. They grow in wet land, often a few minutes away: follow the pin. Then open the fire and choose what to cook.", "keys": ["@interact"], "pad": ["@interact"], "need": {&"reed_root": 1}, "done": ["did:cooked"]},
		{"id": &"mat", "title": "Weave a reed mat", "how": "Reeds grow in wet land, close together.", "keys": ["@crafting"], "pad": ["@crafting"], "make": &"reed_mat", "done": ["has:reed_mat", "stands:reed_mat", "stands:bed", "stands:bedroll", "did:slept"]},
		{"id": &"sleep", "title": "Sleep", "how": "Set the mat up beside the fire. Look at it, open it and sleep. By day you can rest for two hours. Without a mat you can lie down on the ground.", "keys": ["@interact", "@lie_down"], "pad": ["@interact"], "seek": "station:reed_mat", "done": ["did:slept"]},
	]},
	{"id": &"house", "title": "Build a house", "about": "A small hut keeps out rain, wind and wolves, and a fire warms all of it.", "steps": [
		{"id": &"fell", "title": "Fell a tree", "how": "Take the hatchet in your hand and hit the trunk until it falls. Dead trees fall sooner.", "keys": ["@interact"], "pad": ["@interact"], "need": {&"log": 1}, "done": ["did:got:log", "has:log", "did:made:mallet", "has:mallet"]},
		{"id": &"mallet", "title": "Make a mallet", "how": "With a mallet in your hand you build houses.", "keys": ["@crafting"], "pad": ["@crafting"], "make": &"mallet", "done": ["did:made:mallet", "has:mallet"]},
		{"id": &"ground", "title": "Lay two foundations", "how": "Find level ground. Take the mallet, choose Foundation and {click}. Put the second one right beside the first.", "keys": ["@build_menu", "@use_item"], "pad": ["@build_menu", "@use_item"], "parts": {&"foundation": 2}, "done": ["built:ground:2"]},
		{"id": &"doorway", "title": "Put up a doorway", "how": "Stand on the foundation and look at the edge where you want to go in.", "keys": ["@build_menu", "@use_item"], "pad": ["@build_menu", "@use_item"], "parts": {&"doorway": 1}, "done": ["built:doorway:1"]},
		{"id": &"walls", "title": "Close the other sides with walls", "how": "Two foundations have six edges: one doorway and five walls. One log gives three boards. Is one in the wrong place? Look at it and press {take_down}: it comes down and you get all of it back.", "keys": ["@build_menu", "@use_item"], "pad": ["@build_menu", "@use_item"], "parts": {&"wall": 5}, "done": ["built:walls:5"]},
		{"id": &"roof", "title": "Thatch the roof", "how": "Stand inside and look up: the whole roof shows, and every press lays one piece of it. {turn_part} changes its shape: with gables, sloping to all sides or to one.", "keys": ["@build_menu", "@use_item"], "pad": ["@build_menu", "@use_item"], "parts": {&"roof": 2}, "done": ["built:roof:2"]},
		{"id": &"door", "title": "Hang a door", "how": "Choose Door and look at the doorway. Afterwards {interact} opens and closes it.", "keys": ["@build_menu", "@use_item"], "pad": ["@build_menu", "@use_item"], "parts": {&"door": 1}, "done": ["built:door:1", "built:barred_door:1"]},
		{"id": &"gables", "title": "Close the gables", "how": "The triangles at both ends of the roof still let the wind in. When all are closed and the door is shut, the house is sound.", "keys": ["@build_menu", "@use_item"], "pad": ["@build_menu", "@use_item"], "parts": {&"gable": 2}, "done": ["built:gable:2", "sound_room"]},
		{"id": &"home", "title": "Sleep in your own house", "how": "Build a campfire inside and set up a mat or a bed. A fire warms the whole room.", "keys": ["@interact"], "pad": ["@interact"], "done": ["did:slept_inside"]},
		{"id": &"undo", "title": "Take something down", "how": "Nothing you make is for ever. Look at a wall, a chest or a cold fire and press {take_down}: it goes, and what it took is in your pack again. In the build menu you can do it with {use_item}.", "keys": ["@take_down"], "pad": ["@take_down"], "done": ["did:took_down"]},
	]},
	{"id": &"hunt", "title": "Hunt and fish", "about": "Meat, hides, bones and feathers.", "steps": [
		{"id": &"spear", "title": "Make a spear", "how": "Good for a thrust and for a throw.", "keys": ["@crafting"], "pad": ["@crafting"], "make": &"spear", "done": ["did:made:spear", "has:spear", "did:made:bow", "has:bow"]},
		{"id": &"tracks", "title": "Read the ground", "how": "Crouch near tracks. They become clear, and point where the animal went. Deer and hares are out at dawn and dusk.", "keys": ["@crouch"], "pad": ["@crouch"], "done": ["did:read_tracks", "did:killed"]},
		{"id": &"kill", "title": "Bring down an animal", "how": "Crouch and come against the wind, or they smell you. {Hold} to aim, {let go} to throw. Hit the chest. A wounded animal leaves blood to follow.", "keys": ["{Hold}", "@use_item"], "pad": ["{Hold}", "@use_item"], "done": ["did:killed"]},
		{"id": &"butcher", "title": "Cut it up", "how": "You need a knife. Hold {key} beside it.", "keys": ["@interact"], "pad": ["@interact"], "done": ["did:butchered"]},
		{"id": &"roast", "title": "Roast the meat", "how": "Raw meat makes you ill. Open a burning fire and roast it.", "keys": ["@interact"], "pad": ["@interact"], "seek": "station:campfire", "done": ["did:made:roasted_meat", "did:made:roasted_fish", "did:made:hearty_stew"]},
		{"id": &"snare", "title": "Set a snare", "how": "Set it up where you see hare tracks, then go away. It catches while you do something else. Open it to hear how good the place is.", "keys": ["@crafting", "@use_item"], "pad": ["@crafting", "@use_item"], "make": &"snare", "done": ["stands:snare", "did:placed:snare"]},
		{"id": &"bow", "title": "Make a bow and arrows", "how": "Ducks give the feathers. A bow reaches much further than a spear.", "keys": ["@crafting"], "pad": ["@crafting"], "make": &"bow", "done": ["did:made:bow", "has:bow"]},
		{"id": &"rod", "title": "Make a fishing rod", "how": "The hook is a piece of bone.", "keys": ["@crafting"], "pad": ["@crafting"], "make": &"fishing_rod", "done": ["did:made:fishing_rod", "has:fishing_rod"]},
		{"id": &"fish", "title": "Catch a fish", "how": "{Click} to cast out over deep water. Wait until the float goes under, then {click} again at once.", "keys": ["@use_item"], "pad": ["@use_item"], "seek": "water", "done": ["did:fished"]},
	]},
	{"id": &"garden", "title": "Start a garden", "about": "Food that grows beside your door.", "steps": [
		{"id": &"hoe", "title": "Make a stone hoe", "how": "It breaks up the ground.", "keys": ["@crafting"], "pad": ["@crafting"], "make": &"stone_hoe", "done": ["did:made:stone_hoe", "has:stone_hoe", "did:dug"]},
		{"id": &"dig", "title": "Dig a garden bed", "how": "Take the hoe in your hand and {click} on grass or forest ground, best near water. You find wild seeds between the roots.", "keys": ["@use_item"], "pad": ["@use_item"], "done": ["did:dug", "stands:garden_bed"]},
		{"id": &"sow", "title": "Sow the seeds", "how": "Open the bed and choose what to sow. Berries can be planted too.", "keys": ["@interact"], "pad": ["@interact"], "seek": "station:garden_bed", "done": ["did:sowed"]},
		{"id": &"bowl", "title": "Carve a wooden bowl", "how": "To fill it, take it in your hand, look at a lake or a river from the edge, and hold {interact}.", "keys": ["@crafting"], "pad": ["@crafting"], "make": &"wooden_bowl", "done": ["did:made:wooden_bowl", "has:wooden_bowl", "has:bowl_of_water", "did:watered"]},
		{"id": &"water", "title": "Water the bed", "how": "Bring a bowl of water, open the bed and choose Water it. Dry soil stops all growth. Rain waters it for you.", "keys": ["@interact"], "pad": ["@interact"], "need": {&"bowl_of_water": 1}, "done": ["did:watered"]},
		{"id": &"heap", "title": "Build a compost heap", "how": "Every harvest takes something from the soil. The heap turns fibre, nettles and berries into compost.", "keys": ["@crafting", "@use_item"], "pad": ["@crafting", "@use_item"], "make": &"compost_heap", "done": ["stands:compost_heap", "did:placed:compost_heap", "did:fed"]},
		{"id": &"harvest", "title": "Harvest", "how": "Turnips are ripe first, after an hour or so, and sooner if you sleep. Look in now and then and water when the soil is dry. Meanwhile, do something else.", "keys": ["@interact"], "pad": ["@interact"], "seek": "station:garden_bed", "done": ["did:harvested"]},
		{"id": &"feast", "title": "Cook your own harvest", "how": "Flatbread, porridge, roasted turnip or bean stew. Keep a few seeds for the next bed.", "keys": ["@interact"], "pad": ["@interact"], "seek": "station:campfire", "done": ["did:made:flatbread", "did:made:roasted_turnip", "did:made:barley_porridge", "did:made:bean_stew"]},
	]},
	# Saves remember a chapter by its place, so new ones go to the end.
	{"id": &"health", "title": "Stay healthy", "about": "Clean water, food that keeps, and what to do about wounds.", "steps": [
		{"id": &"boil", "title": "Boil water", "how": "Much water from a lake upsets the stomach. Fill a bowl, open a burning fire and choose Hot Water. It is safe.", "keys": ["@interact"], "pad": ["@interact"], "need": {&"bowl_of_water": 1}, "done": ["did:made:hot_water", "did:made:nettle_tea", "did:made:nettle_soup"]},
		{"id": &"barrel", "title": "Build a rain barrel", "how": "Be near a workbench, choose the barrel in the crafting list and then a place for it. Under the open sky the rain fills it with clean water. A well gives water even without rain, but it has to stand low near a lake or a river.", "keys": ["@crafting", "@use_item"], "pad": ["@crafting", "@use_item"], "make": &"rain_barrel", "done": ["stands:rain_barrel", "did:placed:rain_barrel", "stands:well", "did:placed:well"]},
		{"id": &"dry", "title": "Dry something for later", "how": "Fresh food goes bad: a yellow dot means soon, a red one means now. Dried food keeps for good, and a chest or cold air keeps fresh food longer.", "keys": ["@crafting", "@use_item"], "pad": ["@crafting", "@use_item"], "make": &"drying_rack", "done": ["did:made:dried_meat", "did:made:dried_berries", "did:made:dried_nettles"]},
		{"id": &"remedy", "title": "Prepare for a wound", "how": "Bites bleed until you use a bandage, and turn bad if you wait. Then only a nettle poultice helps. A splint carries a sprained ankle.", "keys": ["@crafting"], "pad": ["@crafting"], "make": &"nettle_poultice", "done": ["did:made:nettle_poultice", "has:nettle_poultice"]},
		{"id": &"skin", "title": "Sew a waterskin", "how": "It holds four drinks. Fill it at a barrel or a well, or from bowls of boiled water.", "keys": ["@crafting"], "pad": ["@crafting"], "make": &"waterskin", "done": ["did:made:waterskin", "has:waterskin"]},
	]},
	{"id": &"explore", "title": "Explore the island", "about": "People lived here before you. What they left shows you new things to make.", "steps": [
		{"id": &"camp", "title": "Find an old camp", "how": "Follow the pin. Whatever you find is on your map from then on.", "keys": ["@map"], "pad": ["@map"], "seek": "place:camp,fireplace,cottage", "done": ["did:found_place"]},
		{"id": &"chest", "title": "Search a chest", "how": "Look at a chest or a sack. Each can be emptied once.", "keys": ["@interact"], "pad": ["@interact"], "seek": "find:chest", "done": ["did:searched"]},
		{"id": &"page", "title": "Read what they wrote", "how": "A page explains how to make something, or tells you of another place.", "keys": ["@interact"], "pad": ["@interact"], "seek": "find:page", "done": ["did:read_page"]},
		{"id": &"journal", "title": "Open your journal", "how": "It keeps your pages, your places and your skills. You get better at whatever you do.", "keys": ["@journal"], "pad": ["Start"], "done": ["did:saw_journal"]},
		{"id": &"light", "title": "Make a torch", "how": "Caves are dark a few steps behind the mouth. Take the torch in your hand, and a second one along.", "keys": ["@crafting"], "pad": ["@crafting"], "make": &"torch", "done": ["did:made:torch", "has:torch", "has:lantern"]},
		{"id": &"cave", "title": "Go into a cave", "how": "It is dry in there and never freezes. Watch your light, and remember the way out.", "keys": ["@move_forward"], "pad": ["@move_forward"], "seek": "place:cave_den,cave_hall,cave_fork,cave_painted,mine", "done": ["did:in_cave"]},
		{"id": &"clay", "title": "Dig up clay", "how": "Grey banks lie low beside lakes and rivers. Bare hands are enough.", "keys": ["@interact"], "pad": ["@interact"], "seek": "clay_bank", "done": ["did:got:clay", "has:clay"]},
		{"id": &"kiln", "title": "Build a clay kiln", "how": "It gets hotter than any open fire, and rain does not reach it.", "keys": ["@crafting", "@use_item"], "pad": ["@crafting", "@use_item"], "make": &"kiln", "done": ["stands:kiln", "did:placed:kiln", "has:kiln"]},
		{"id": &"ore", "title": "Break copper out of the rock", "how": "Green stains show it. Mines and forked caves have it, and so have some rocks in the hills. You need a pickaxe.", "keys": ["@interact"], "pad": ["@interact"], "seek": "place:mine,cave_fork", "done": ["did:got:copper_ore", "has:copper_ore", "has:copper"]},
		{"id": &"copper", "title": "Smelt it", "how": "Open the burning kiln and choose Copper. Charcoal is made in it too, out of logs.", "keys": ["@interact"], "pad": ["@interact"], "make": &"copper", "done": ["did:made:copper", "has:copper"]},
	]},
	{"id": &"home_life", "title": "Make it a home", "about": "Light, warmth, a door that holds, and food for the winter.", "steps": [
		{"id": &"mend", "title": "Mend a worn tool", "how": "Choose the tool in your backpack and press Mend. By hand it gets half of its uses back, beside a workbench all of them.", "keys": ["@inventory"], "pad": ["@inventory"], "done": ["did:mended"]},
		{"id": &"wall_light", "title": "Hang up a light", "how": "Take a torch holder in your hand, look at a wall from inside and {click}. Then look at it and press {interact} to put a torch in. A lamp burns tallow instead.", "keys": ["@crafting", "@use_item"], "pad": ["@crafting", "@use_item"], "make": &"torch_holder", "done": ["stands:torch_holder", "stands:clay_lamp"]},
		{"id": &"bar", "title": "Bar your door", "how": "Hungry wolves push a plain door open when no light burns inside. Take the plain door down and hang a barred one: shut it from inside and the bar falls.", "keys": ["@build_menu", "@use_item"], "pad": ["@build_menu", "@use_item"], "parts": {&"barred_door": 1}, "done": ["built:barred_door:1"]},
		{"id": &"window", "title": "Hang shutters", "how": "They go before a window wall. {interact} opens and shuts them, from inside and outside. Shut, they keep the wind out.", "keys": ["@build_menu", "@use_item"], "pad": ["@build_menu", "@use_item"], "parts": {&"shutters": 1}, "done": ["built:shutters:1"]},
		{"id": &"hearth", "title": "Build a hearth", "how": "Choose it in the crafting list, look at a wall from inside and {click}: the chimney grows through the roof by itself. It cooks like a campfire, takes less wood and warms the whole house.", "keys": ["@crafting", "@use_item"], "pad": ["@crafting", "@use_item"], "make": &"hearth", "done": ["stands:hearth"]},
		{"id": &"larder", "title": "Keep meat for the winter", "how": "Boil sea water in a clay pot for salt and rub meat or fish with it, or hang it in a smoke rack. Take cooked food off the fire in time, or it burns.", "keys": ["@crafting"], "pad": ["@crafting"], "done": ["did:made:salted_meat", "did:made:salted_fish", "did:made:smoked_meat", "did:made:smoked_fish"]},
		{"id": &"filter", "title": "Let sand clean your water", "how": "Pour lake or river water into a sand filter. It drips out clean, without a fire.", "keys": ["@crafting", "@use_item"], "pad": ["@crafting", "@use_item"], "make": &"sand_filter", "done": ["stands:sand_filter", "did:placed:sand_filter"]},
		{"id": &"label", "title": "Name a chest", "how": "Open a chest and press Name it. The name shows when you look at the chest.", "keys": ["@interact"], "pad": ["@interact"], "seek": "station:chest", "done": ["did:named"]},
	]},
	{"id": &"shore", "title": "On the water", "about": "What the shore gives, and how to get across a lake.", "steps": [
		{"id": &"driftwood", "title": "Pick up driftwood", "how": "It lies along lakes and beaches. It does wherever a log would, and no tree has to fall.", "keys": ["@interact"], "pad": ["@interact"], "seek": "driftwood", "done": ["did:got:driftwood", "has:driftwood"]},
		{"id": &"mussels", "title": "Gather mussels", "how": "They sit on the bottom where you can still stand. Roast them, and keep the shells: they make a knife and fish hooks.", "keys": ["@interact"], "pad": ["@interact"], "seek": "mussel_bed", "done": ["did:got:mussels", "has:mussels"]},
		{"id": &"resin", "title": "Get resin from a fir tree", "how": "Fell a fir tree and you find some in its bark. Resin makes wood watertight.", "keys": ["@interact"], "pad": ["@interact"], "seek": "fir", "done": ["did:got:resin", "has:resin"]},
		{"id": &"bucket", "title": "Make a bucket", "how": "Fill it like a bowl. One bucket waters a garden bed eight times, or holds eight drinks.", "keys": ["@crafting"], "pad": ["@crafting"], "make": &"bucket", "done": ["did:made:bucket", "has:bucket", "has:bucket_raw", "has:bucket_clean"]},
		{"id": &"jetty", "title": "Build a jetty", "how": "Take a mallet in your hand, choose the jetty and look at the edge of the water. Then build on, piece by piece, as far as posts reach the bottom.", "keys": ["@build_menu", "@use_item"], "pad": ["@build_menu", "@use_item"], "parts": {&"jetty": 1}, "done": ["built:jetty:1"]},
		{"id": &"raft", "title": "Build a raft and launch it", "how": "Choose it in the crafting list, look at the water from its edge and {click}. It is built right there and needs water up to your knees.", "keys": ["@crafting", "@use_item"], "pad": ["@crafting", "@use_item"], "make": &"raft", "done": ["stands:raft", "did:placed:raft"]},
		{"id": &"paddle", "title": "Carve a paddle", "how": "Have it with you when you go aboard. It need not be in your hand.", "keys": ["@crafting"], "pad": ["@crafting"], "make": &"paddle", "done": ["did:made:paddle", "has:paddle"]},
		{"id": &"sail", "title": "Paddle", "how": "Look at the raft and press {interact} to climb aboard, and {interact} again to take the paddle. Then steer with {steer}.", "keys": ["@interact", "@move_forward"], "pad": ["@interact", "@move_forward"], "seek": "station:raft", "done": ["did:paddled"]},
		{"id": &"moor", "title": "Tie up at your jetty", "how": "Come alongside and press {interact} to put the paddle away. Anywhere else you drop an anchor stone, so the raft never drifts off.", "keys": ["@interact"], "pad": ["@interact"], "done": ["did:moored"]},
	]},
	{"id": &"hill", "title": "Build on a slope", "about": "Level the ground, or let your house stand on tall posts.", "steps": [
		{"id": &"spade", "title": "Make a spade", "how": "It cuts soil away and fills hollows up.", "keys": ["@crafting"], "pad": ["@crafting"], "make": &"spade", "done": ["did:made:spade", "has:spade", "did:levelled"]},
		{"id": &"level", "title": "Level the ground", "how": "Stand at the height you want and keep {use_item} pressed. Yellow ground is cut away, green ground is filled up. When you stand somewhere else, {turn_part} takes the height from there.", "keys": ["@use_item"], "pad": ["@use_item"], "done": ["did:levelled"]},
		{"id": &"platform", "title": "Build out over a slope", "how": "Take a mallet, choose Platform on Posts and look over the edge of your floor. The posts reach up to six metres down, and into shallow water too.", "keys": ["@build_menu", "@use_item"], "pad": ["@build_menu", "@use_item"], "parts": {&"platform": 1}, "done": ["built:platform:1"]},
		{"id": &"steps_down", "title": "Lead stairs down to the ground", "how": "Choose Stairs and look down over the edge of the floor. Stand on them to go on: up to six flights hang below each other.", "keys": ["@build_menu", "@use_item"], "pad": ["@build_menu", "@use_item"], "parts": {&"stairs": 1}, "done": ["built:stairs:1"]},
		{"id": &"bridge", "title": "Put up a bridge", "how": "Stand at the edge of a floor or a jetty and look at another floor, or at the ground on the other side. It reaches ten metres and joins houses that stand at odd angles.", "keys": ["@build_menu", "@use_item"], "pad": ["@build_menu", "@use_item"], "parts": {&"bridge": 1}, "done": ["built:bridge:1"]},
	]},
	{"id": &"defend", "title": "Defend yourself", "about": "Boars charge when you come too close, and wolves hunt in packs. Both show what they are about to do.", "steps": [
		{"id": &"shield", "title": "Make a hide shield", "how": "Raw hide dried on a frame of rods. Put it on in the backpack. It hangs on your back until you raise it.", "keys": ["@crafting"], "pad": ["@crafting"], "make": &"hide_shield", "done": ["did:made:hide_shield"]},
		{"id": &"raise", "title": "Hold it up", "how": "{Hold} {guard} when something attacks. The shield stops what comes from the front and costs breath. A spear, an axe or bare arms stop less.", "keys": ["{Hold}", "@guard"], "pad": ["{Hold}", "@guard"], "done": ["did:raised_guard"]},
		{"id": &"dodge", "title": "Step aside", "how": "While you block, move to one side and press {jump}. A charging boar runs straight on, and past you.", "touch": "Hold {guard} and push the stick to one side. Then tap {jump}: the guard stays up long enough for that. A charging boar runs straight on, and past you.", "keys": ["@guard", "@jump"], "pad": ["@guard", "@jump"], "done": ["did:dodged"]},
		{"id": &"stop", "title": "Stop an attack", "how": "A boar scrapes the ground, a wolf crouches, then they come. Block at the last moment and they stagger. That is the time to strike.", "keys": ["@guard", "@use_item"], "pad": ["@guard", "@use_item"], "done": ["did:blocked"]},
		{"id": &"armour", "title": "Wear something against teeth", "how": "Every piece of leather helps a little, bones and tusks sewn onto it help more. Hunters learn how to make them.", "keys": ["@crafting"], "pad": ["@crafting"], "make": &"bone_vest", "done": ["did:made:bone_vest", "did:made:tusk_helmet", "did:made:leather_jacket"]},
	]},
	{"id": &"animals", "title": "Keep animals", "about": "Goats give milk and hair, hens lay eggs, and a horse carries you across the land. First they have to trust you.", "steps": [
		{"id": &"mow", "title": "Cut some grass", "how": "Take a knife in your hand, look down at high grass and {hold} {interact}. Goats and horses love it, and dried on a rack it keeps through the winter.", "keys": ["{Hold}", "@interact"], "pad": ["{Hold}", "@interact"], "done": ["did:cut_grass", "has:cut_grass", "has:hay"]},
		{"id": &"win_over", "title": "Win an animal over", "how": "Goats and horses want grass or hay, hens want grain or berries. Hold it in your hand, {crouch} and keep still until one comes. Feed it with {interact}, and again a minute or two later. After a few meals it stays with you.", "keys": ["@crouch", "@interact"], "pad": ["@crouch", "@interact"], "seek": "animal:goat,fowl,horse", "done": ["did:won_over"]},
		{"id": &"gate", "title": "Build a pen with a gate", "how": "Take a mallet and put fences all around a piece of land, with a gate in one side. Behind a shut gate no wolf reaches your animals at night.", "keys": ["@build_menu", "@use_item"], "pad": ["@build_menu", "@use_item"], "parts": {&"fence": 1, &"gate": 1}, "done": ["built:gate:1"]},
		{"id": &"lead_in", "title": "Bring your animal inside", "how": "Look at it, press {interact} and choose \"Come along\". Walk into the pen, tell it to stay there, and shut the gate behind you.", "keys": ["@interact"], "pad": ["@interact"], "done": ["did:fenced"]},
		{"id": &"trough", "title": "Set up a trough", "how": "Pour water into it and lay hay or grain inside. Animals drink every day, and in winter there is nothing for them to graze.", "keys": ["@crafting", "@use_item"], "pad": ["@crafting", "@use_item"], "make": &"trough", "done": ["stands:trough", "did:placed:trough"]},
		{"id": &"milk", "title": "Milk a goat, or take an egg", "how": "Hold a wooden bowl and press {interact} on a nanny goat. Hens need a nest to lay in.", "keys": ["@interact"], "pad": ["@interact"], "done": ["did:harvested", "did:got:egg"]},
		{"id": &"ride", "title": "Ride a horse", "how": "A horse that trusts you takes a halter. Then press {interact} to get on, steer with {steer} and hold {sprint} to gallop. {crouch} gets you down again.", "keys": ["@interact", "@sprint"], "pad": ["@interact", "@sprint"], "make": &"halter", "seek": "animal:horse", "done": ["did:rode"]},
	]},
]
## Plants and stones that give an item.
const SOURCES: Dictionary[StringName, Array] = {
	&"stick": [&"fallen_branch", &"shrub"], &"plant_fibre": [&"nettles"], &"nettle_leaves": [&"nettles"], &"stone": [&"loose_stone"], &"log": [&"dead_tree", &"driftwood", &"fir", &"alder"],
	&"reed": [&"reeds"], &"reed_root": [&"reeds"], &"wild_berries": [&"berry_bush"], &"bowl_of_water": [&"water"],
	&"clay": [&"clay_bank"], &"alder_bark": [&"alder"], &"copper_ore": [&"copper_vein"],
	&"driftwood": [&"driftwood"], &"mussels": [&"mussel_bed"], &"seaweed": [&"seaweed"], &"resin": [&"fir"],
}
## Where the rest comes from, in words.
const HINTS: Dictionary[StringName, String] = {&"feather": "Ducks on the shore have feathers", &"bone": "Bones come from the animals you hunt", &"bowl_of_water": "Take a wooden bowl in your hand, look at the water and hold {interact}", &"mussel_shells": "Roast mussels over a fire and keep the shells", &"resin": "Fell a fir tree. There is resin in its bark"}


## What to do, with the player's own keys or buttons in the sentence.
static func how(step: Dictionary, gamepad: bool) -> String:
	return InputActions.fill(step["touch"] if InputActions.by_touch and not gamepad and step.has("touch") else step["how"], gamepad)


static func find_step(id: StringName) -> Dictionary:
	for chapter in CHAPTERS:
		for step: Dictionary in chapter["steps"]:
			if step["id"] == id:
				return step
	return {}
