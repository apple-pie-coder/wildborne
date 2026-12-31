class_name CheatCommands
extends RefCounted
## What can be typed into the cheat console: one line of text in, one answer out. Cheats that
## last are in Cheats. Everything here uses the same public functions as the game itself.

## The word, an example of the whole line, and what it does. The help keeps this order.
const COMMANDS: Array[Array] = [
	["everything", "everything", "All helpful cheats at once"],
	["off", "off", "Ends all cheats"],
	["give", "give stone_axe 1", "Puts things into your pack. Also food, tools, clothes, materials or everything"],
	["heal", "heal", "Health and all needs are full, wounds and illness are gone"],
	["go", "go home", "Takes you home, to a lake, a cave, a mine, one of your markers or X Z"],
	["find", "find fir", "Takes you to the nearest plant, stone or kind of country"],
	["time", "time 18:30", "Goes on to that hour"],
	["weather", "weather clear", "Holds that weather until \"weather off\""],
	["ice", "ice 20", "Freezes lakes this many centimetres thick, or \"ice 0\""],
	["season", "season winter", "Goes on to that season"],
	["learn", "learn everything", "Teaches you a recipe, or all of them"],
	["skill", "skill hunting 10", "Sets a skill, or \"skill everything 10\""],
	["map", "map", "Shows the whole land and every place on it"],
	["mend", "mend", "All your tools, your clothes, and the houses around you, are as good as new"],
	["age", "age 0.5", "Wears your clothes and the houses around you down to this share, 0 is broken"],
	["strike", "strike", "Lightning hits a tree near you, or \"strike house\""],
	["grow", "grow", "Everything in your garden is ripe"],
	["fires", "fires", "All your fires and lamps burn, with fuel to the brim"],
	["fire", "fire", "A burning campfire in front of you"],
	["build", "build hut", "A finished house: hut, stone_hut or hall"],
	["bring", "bring deer 3", "Animals in front of you"],
	["tame", "tame", "Goats, hens and horses near you become yours"],
	["kill", "kill", "All animals near you die"],
	["sleep", "sleep", "Lies down and sleeps, anywhere"],
	["set", "set hunger 40", "Sets health, hunger, thirst, stamina, warmth or rest"],
	["hurt", "hurt 20", "Takes away health"],
	["spawn", "spawn log 5", "Puts things on the ground"],
	["empty", "empty", "Empties your pack"],
	["regrow", "regrow", "Thirty days go by, and the forest grows back"],
	["day_length", "day_length 120", "Real minutes in a day, usually 120"],
	["animals", "animals", "Counts the animals around you"],
	["info", "info", "Seed, position and speed of the game"],
	["cheats", "cheats", "Which cheats are on"],
	["help", "help", "Everything you can type"],
]
## Other words for the same.
const ALIASES: Dictionary[String, String] = {
	"all": "everything", "god": "everything", "godmode": "everything", "none": "off", "stop": "off", "reset": "off",
	"item": "give", "get": "give", "tp": "go", "teleport": "go", "goto": "go", "cure": "heal", "repair": "mend", "skills": "skill", "unlock": "learn", "recipes": "learn",
	"noclip": "fly", "nosleep": "notired", "nofatigue": "notired", "nofood": "nohunger", "nowater": "nothirst", "invisible": "unseen", "immortal": "nodamage",
	"list": "cheats", "?": "help", "summon": "bring", "befriend": "tame", "ripe": "grow", "house": "build",
}
## Groups of things that can be given together.
const GROUPS: Dictionary[String, Array] = {
	"food": [ItemDefinition.Category.FOOD, ItemDefinition.Category.MEDICAL], "tools": [ItemDefinition.Category.TOOL, ItemDefinition.Category.WEAPON],
	"clothes": [ItemDefinition.Category.CLOTHING], "materials": [ItemDefinition.Category.MATERIAL, ItemDefinition.Category.BUILDING],
	"seeds": [ItemDefinition.Category.SEED], "furniture": [ItemDefinition.Category.FURNITURE],
}
## Cloud, what falls, storm, fog and wind.
const WEATHERS: Dictionary[String, Array] = {
	"clear": [0.05, 0.0, 0.0, 0.0, 0.15], "cloudy": [0.55, 0.0, 0.0, 0.0, 0.35], "drizzle": [0.8, 0.2, 0.0, 0.1, 0.2], "rain": [0.95, 0.5, 0.0, 0.0, 0.4],
	"storm": [1.0, 0.95, 0.9, 0.0, 0.9], "fog": [0.5, 0.0, 0.0, 0.8, 0.05], "wind": [0.5, 0.0, 0.0, 0.0, 0.95],
}
const NEEDS: PackedStringArray = ["health", "hunger", "thirst", "stamina", "warmth", "rest"]
## Words that say nothing without another one.
const NEED_MORE: PackedStringArray = ["give", "spawn", "go", "find", "time", "weather", "ice", "season", "learn", "skill", "build", "age", "bring", "set", "hurt", "day_length", "speed", "jump"]
const HOURS: Dictionary[String, String] = {"morning": "8", "noon": "12", "evening": "18:30", "night": "23"}
const HOUSES: PackedStringArray = ["hut", "stone_hut", "hall"]
const KILL_REACH := 80.0
const HOUSE_REACH := 60.0
## How many places in front of the player are tried for chests.
const CHEST_SPOTS := 80
## How alike two words have to be for one to be taken for the other.
const ALIKE := 0.5

var _game: Game


func _init(game: Game) -> void:
	_game = game


func run(line: String) -> String:
	var words := line.strip_edges().to_lower().split(" ", false)
	if words.is_empty():
		return _help()
	var word := _meant(words[0])
	var rest := words.slice(1)
	if Cheats.LASTING.has(StringName(word)):
		return _switch(StringName(word), rest)
	if Cheats.NUMBERS.has(StringName(word)):
		return _number(StringName(word), rest)
	match word:
		"help": return _help()
		"cheats": return _cheats()
		"everything": return _everything(rest)
		"off": return _off()
		"time": return _time(rest)
		"weather": return _weather(rest)
		"season": return _season(rest)
		"ice": return _ice(rest)
		"day_length": return _day_length(rest)
		"give": return _give(rest)
		"spawn": return _spawn(rest)
		"empty": return _empty()
		"learn": return _learn(rest)
		"skill": return _skill(rest)
		"mend": return _mend()
		"age": return _age(rest)
		"strike": return _strike(rest)
		"grow": return _grow()
		"fires": return _fires()
		"kill": return _kill()
		"set": return _set_need(rest)
		"hurt": return _hurt(rest)
		"heal": return _heal()
		"go": return _go(rest)
		"find": return _find(rest)
		"fire": return _fire()
		"build": return _build(rest)
		"sleep": return _sleep()
		"regrow": return _regrow()
		"animals": return _animals()
		"bring": return _bring(rest)
		"tame": return _tame()
		"map": return _map()
		"info": return _info()
	var near := _closest(words[0], _all_words())
	return "There is no cheat \"%s\". %s" % [words[0], "Did you mean \"%s\"?" % near if not near.is_empty() else "Type help to see all."]


## What a line that is still being typed may become: pairs of the whole line and what it does.
func suggest(line: String, most: int = 6) -> Array[PackedStringArray]:
	var found: Array[PackedStringArray] = []
	var text := line.to_lower().strip_edges(true, false)
	var words := text.split(" ", false)
	if words.is_empty():
		return found
	if words.size() == 1 and not text.ends_with(" "):
		var later: Array[PackedStringArray] = []
		for word in _all_words():
			var pair: PackedStringArray = [word, about(word)]
			if word.begins_with(words[0]):
				found.append(pair)
			elif word.contains(words[0]) or (words[0].length() > 2 and pair[1].to_lower().contains(words[0])):
				later.append(pair)
		found.append_array(later)
		if ALIASES.has(words[0]):
			found.push_front([ALIASES[words[0]], about(ALIASES[words[0]])] as PackedStringArray)
		return found.slice(0, most)
	var typed := words.slice(1)
	if typed.size() > 1 and typed[-1].is_valid_float():
		typed.resize(typed.size() - 1)
	var wanted := "_".join(typed)
	var later: Array[PackedStringArray] = []
	for choice in _choices(_meant(words[0])):
		var pair: PackedStringArray = ["%s %s" % [words[0], choice[0]], choice[1]]
		if choice[0].begins_with(wanted):
			found.append(pair)
		elif choice[0].contains(wanted) or choice[1].to_lower().contains(wanted.replace("_", " ")):
			later.append(pair)
	found.append_array(later)
	return found.slice(0, most)


## Whether a line cannot be run as it is.
func needs_more(line: String) -> bool:
	var words := line.to_lower().split(" ", false)
	return words.size() == 1 and _meant(words[0]) in NEED_MORE or words.size() == 2 and _meant(words[0]) == "set"


## What can follow a word, with what it is.
func _choices(word: String) -> Array[PackedStringArray]:
	var found: Array[PackedStringArray] = []
	var add := func(value: String, about: String) -> void: found.append([value, about] as PackedStringArray)
	match word:
		"give", "spawn":
			if word == "give":
				add.call("everything", "Chests with one stack of all there is")
				for group in GROUPS:
					add.call(group, "One stack of each")
			for id in Session.catalogue.ids():
				add.call(String(id), Session.catalogue.find(id).display_name)
		"learn":
			add.call("everything", "All recipes")
			for recipe in Session.recipes.all():
				if recipe.must_learn:
					add.call(String(recipe.id), Session.recipes.title(recipe))
		"skill":
			add.call("everything", "All skills")
			for skill in _game.player.skills.definitions:
				add.call(String(skill.id), skill.display_name)
		"bring":
			for kind: SpeciesDefinition in _game.wildlife.habitat.species:
				add.call(String(kind.id), kind.display_name)
		"go":
			for pair: Array in [["home", "Your nearest house"], ["start", "Where you woke up"], ["lake", "The lake"]]:
				add.call(pair[0], pair[1])
			for marker in _game.atlas.markers.all:
				add.call(marker.title.to_lower().replace(" ", "_"), "Your marker")
			for definition in PlacePlan.load_definitions():
				add.call(String(definition.id), definition.display_name)
		"find":
			if _game.world.sampler is IslandSampler:
				for biome in (_game.world.sampler as IslandSampler).biomes:
					add.call(String(biome.id), biome.display_name)
			for definition in GameWorld.load_definitions():
				add.call(String(definition.id), definition.display_name)
		"weather":
			for kind in WEATHERS:
				add.call(kind, "Holds it")
			add.call("off", "As it comes")
		"time":
			for hour in HOURS:
				add.call(hour, HOURS[hour])
		"speed", "jump":
			for value: String in ["2", "4", "10", "off"]:
				add.call(value, "")
		"season":
			for title in Calendar.NAMES:
				add.call(title.to_lower(), "")
		"build":
			for kind in HOUSES:
				add.call(kind, "")
		"set":
			for need in NEEDS:
				add.call(need, "0 to 100")
		_:
			if Cheats.LASTING.has(StringName(word)):
				add.call("on", about(word))
				add.call("off", "")
	return found


func _meant(word: String) -> String:
	return ALIASES.get(word, word)


func _all_words() -> PackedStringArray:
	var words: PackedStringArray = []
	for command in COMMANDS:
		words.append(command[0])
	for id: StringName in Cheats.LASTING.keys() + Cheats.NUMBERS.keys():
		words.append(String(id))
	return words


func about(word: String) -> String:
	for command in COMMANDS:
		if command[0] == word:
			return command[2]
	var id := StringName(word)
	return Cheats.LASTING[id][1] if Cheats.LASTING.has(id) else (Cheats.NUMBERS[id][1] if Cheats.NUMBERS.has(id) else "")


static func _closest(word: String, among: PackedStringArray) -> String:
	var best := ""
	var most := ALIKE
	for other in among:
		var alike := word.similarity(other)
		if alike > most:
			most = alike
			best = other
	return best


func _help() -> String:
	var lines: PackedStringArray = ["These last until you switch them off:"]
	for id: StringName in Cheats.LASTING.keys() + Cheats.NUMBERS.keys():
		lines.append("  %s  ·  %s" % [id if Cheats.LASTING.has(id) else String(id) + " 3", about(String(id))])
	lines.append("These happen once:")
	for command in COMMANDS:
		lines.append("  %s  ·  %s" % [command[1], command[2]])
	return "\n".join(lines)


func _cheats() -> String:
	return "On now: %s" % ", ".join(Session.cheats.names()) if Session.cheats.are_any() else "No cheats are on"


func _switch(id: StringName, words: PackedStringArray) -> String:
	if words.size() > 1 or (words.size() == 1 and words[0] not in ["on", "off"]):
		return "Use: %s, %s on or %s off" % [id, id, id]
	var on := not Session.cheats.is_on(id) if words.is_empty() else words[0] == "on"
	Session.cheats.switch(id, on)
	_give_mallet()
	return "%s: %s" % [Cheats.LASTING[id][0], "on. " + Cheats.LASTING[id][1] if on else "off"]


func _number(id: StringName, words: PackedStringArray) -> String:
	if words.size() == 1 and words[0] == "off":
		Session.cheats.set_number(id, 1.0)
	elif words.size() == 1 and words[0].is_valid_float():
		Session.cheats.set_number(id, words[0].to_float())
	elif not words.is_empty():
		return "Use: %s 3, or %s off" % [id, id]
	return "%s ×%s" % [Cheats.NUMBERS[id][0], Cheats.plain(Session.cheats.number(id))]


func _everything(words: PackedStringArray) -> String:
	if words.size() == 1 and words[0] == "off":
		return _off()
	Session.cheats.switch_all(true)
	_give_mallet()
	return "Everything is on: %s. Flying, speed and light are extra" % ", ".join(Session.cheats.names()).to_lower()


## Whoever builds for nothing should not have to find the tool first.
func _give_mallet() -> void:
	if Session.cheats.is_on(&"freebuild") and _game.player.inventory.find_tool(PlayerBuilder.TOOL) == Inventory.NO_SLOT:
		_game.player.actions.give(Session.catalogue.find(&"mallet"), 1)


func _off() -> String:
	Session.cheats.switch_all(false)
	_game.world.weather.forced = null
	return "All cheats are off"


## Time only moves forward, so everything that grows stays consistent.
func _time(words: PackedStringArray) -> String:
	var parts: PackedStringArray = HOURS.get(words[0], words[0]).split(":") if words.size() == 1 else PackedStringArray()
	if parts.is_empty() or not parts[0].is_valid_int() or (parts.size() > 1 and not parts[1].is_valid_int()):
		return "Use: time 18:30"
	var minutes := parts[0].to_int() * 60 + (parts[1].to_int() if parts.size() > 1 else 0)
	if minutes < 0 or minutes >= 1440:
		return "Use a time between 0:00 and 23:59"
	var clock := _game.world.clock
	clock.advance_minutes(fposmod(minutes - clock.hour() * 60.0, 1440.0))
	return "It is now %s on day %d" % [clock.clock_text(), clock.day()]


## Holds one kind of weather until "weather off".
func _weather(words: PackedStringArray) -> String:
	var weather := _game.world.weather
	if words.size() == 1 and words[0] == "off":
		weather.forced = null
	elif words.size() == 1 and WEATHERS.has(words[0]):
		var sky := SkyState.new()
		var numbers := WEATHERS[words[0]]
		sky.cloud = numbers[0]
		sky.falling = numbers[1]
		sky.storm = numbers[2]
		sky.fog = numbers[3]
		sky.wind = numbers[4]
		sky.wind_angle = weather.now.wind_angle
		weather.forced = sky
	else:
		return "Use: weather %s off" % " ".join(PackedStringArray(WEATHERS.keys()))
	weather.advance()
	return "%s, %d °C" % [weather.now.describe(_game.air_c), roundi(_game.air_c)]


## Goes on to the middle of the next such season.
func _season(words: PackedStringArray) -> String:
	var wanted := -1
	for i in Calendar.NAMES.size():
		if words.size() == 1 and Calendar.NAMES[i].to_lower() == words[0]:
			wanted = i
	if wanted < 0:
		return "Use: season spring, summer, autumn or winter"
	var clock := _game.world.clock
	var days := fposmod((wanted + 0.5) / 4.0 - clock.year(), 1.0) * clock.season_days * 4.0
	clock.advance_minutes(roundf(days) * WorldClock.MINUTES_PER_DAY)
	_game.world.weather.advance()
	return "%s, day %d" % [Calendar.NAMES[clock.season()], clock.day()]


func _day_length(words: PackedStringArray) -> String:
	if words.size() != 1 or not words[0].is_valid_float() or words[0].to_float() < 0.1:
		return "Use: day_length 120 (real minutes)"
	_game.world.clock.day_length_minutes = words[0].to_float()
	return "A day now takes %s real minutes" % words[0]


func _give(words: PackedStringArray) -> String:
	if words.size() == 1 and words[0] in ["everything", "all"]:
		return _give_chests()
	if words.size() <= 2 and not words.is_empty() and GROUPS.has(words[0]):
		var sorts := 0
		for item in _in_group(words[0]):
			_game.player.actions.give(item, _amount(words) if words.size() > 1 else item.max_stack)
			sorts += 1
		return "%d kinds of %s. What does not fit lies on the ground" % [sorts, words[0]]
	var item := _item(words)
	if item == null:
		return _item_help("give", words)
	var amount := _amount(words)
	var left := _game.player.inventory.add(item, amount)
	return "%d × %s added" % [amount - left, item.display_name] + (", %d did not fit" % left if left > 0 else "")


func _in_group(group: String) -> Array[ItemDefinition]:
	var found: Array[ItemDefinition] = []
	for id in Session.catalogue.ids():
		if Session.catalogue.find(id).category in GROUPS[group]:
			found.append(Session.catalogue.find(id))
	return found


## A row of chests with a name on each, because nobody can carry all of it.
func _give_chests() -> String:
	var player := _game.player
	var definition := load("res://data/stations/chest.tres") as StationDefinition
	var side := Basis(Vector3.UP, player.facing())
	var chests: Array[Station] = []
	var spot := 0
	for group in GROUPS:
		var left := _in_group(group)
		while not left.is_empty():
			var at := Vector3.INF
			while at == Vector3.INF:
				if spot >= CHEST_SPOTS:
					return "There is no room for more chests. Try it on open, dry ground"
				at = _dry_spot(player.global_position + side * Vector3((spot % 4 - 1.5) * 1.5, 0.0, -2.2 - floorf(spot / 4.0) * 1.5))
				spot += 1
			var chest := _game.stations.place(definition, at, player.facing())
			chest.state.label = group.capitalize()
			chest.state.is_gift = true
			chests.append(chest)
			while not left.is_empty() and chest.state.storage.add(left[0], left[0].max_stack) == 0:
				left.pop_front()
	return "%d chests with everything there is stand in front of you" % chests.size()


## Where nothing stands and no water is, or INF.
func _dry_spot(at: Vector3) -> Vector3:
	var world := _game.world
	at.y = world.ground_under(at)
	if world.water_depth_around(at) > 0.05 or absf(at.y - _game.player.global_position.y) > 6.0:
		return Vector3.INF
	var room := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.1, 0.7, 0.8)
	room.shape = box
	room.transform = Transform3D(Basis(Vector3.UP, _game.player.facing()), at + Vector3.UP * 0.9)
	room.collision_mask = GameLayers.SOLID
	return at if _game.player.get_world_3d().direct_space_state.intersect_shape(room, 1).is_empty() else Vector3.INF


func _spawn(words: PackedStringArray) -> String:
	var item := _item(words)
	if item == null:
		return _item_help("spawn", words)
	var amount := mini(_amount(words), item.max_stack)
	var player := _game.player
	var ahead := player.global_position + Vector3(sin(player.facing()), 0.0, cos(player.facing())) * -1.2
	ahead.y = _game.world.height_at(ahead.x, ahead.z)
	_game.pickups.drop(ItemStack.new(item, amount), ahead)
	return "%d × %s on the ground" % [amount, item.display_name]


func _empty() -> String:
	var inventory := _game.player.inventory
	for slot in inventory.size():
		if inventory.stack_at(slot) != null:
			inventory.take(slot)
	return "The backpack is empty"


func _learn(words: PackedStringArray) -> String:
	var wanted := "_".join(words)
	var ids: Array[StringName] = []
	for recipe in Session.recipes.all():
		if recipe.must_learn and (wanted in ["everything", "all"] or recipe.id == StringName(wanted) or Session.recipes.title(recipe).to_lower().replace(" ", "_") == wanted):
			ids.append(recipe.id)
	if ids.is_empty():
		var near := _closest(wanted, _values("learn"))
		return "There is nothing to learn about that. %s" % ("Did you mean \"learn %s\"?" % near if not near.is_empty() else "Use: learn everything")
	_game.player.knowledge.learn(ids)
	return "You know how to make %s" % ("everything" if ids.size() > 1 else Session.recipes.title(Session.recipes.find(ids[0])).to_lower())


func _skill(words: PackedStringArray) -> String:
	var skills := _game.player.skills
	var wanted := words.duplicate()
	var level := Skills.MOST
	if not wanted.is_empty() and wanted[-1].is_valid_int():
		level = clampi(wanted[-1].to_int(), 0, Skills.MOST)
		wanted.resize(wanted.size() - 1)
	var is_all := not wanted.is_empty() and wanted[0] in ["everything", "all"]
	if wanted.is_empty() or not is_all and skills.find(StringName(wanted[0])) == null:
		return "Use: skill hunting 10 (%s)" % ", ".join(_values("skill"))
	for skill in skills.definitions:
		if is_all or skill.id == StringName(wanted[0]):
			skills.set_level(skill.id, level)
	return "%s: level %d" % ["All skills" if is_all else skills.find(StringName(wanted[0])).display_name, level]


func _mend() -> String:
	var inventory := _game.player.inventory
	var count := 0
	for slot in inventory.size():
		var stack := inventory.stack_at(slot)
		if stack != null and (stack.item.tool_tag != &"" or stack.item.is_clothing()) and stack.durability >= 0 and stack.durability < stack.item.max_durability:
			inventory.mend(slot, stack.item.max_durability)
			count += 1
	for place in Equipment.SLOTS:
		var worn := _game.player.equipment.worn_at(place)
		if worn != null and worn.soundness() < 1.0:
			_game.player.equipment.mend(place, worn.item.max_durability)
			count += 1
	var houses := 0
	for building in _game.buildings.near(_game.player.global_position, HOUSE_REACH):
		if building.parts().any(func(placed: PlacedPart) -> bool: return placed.sound < 1.0):
			houses += 1
			for placed in building.parts():
				placed.sound = 1.0
			building.show_wear(true)
	var said := "%d things are as good as new" % count if count != 1 else "One thing is as good as new"
	return said if houses == 0 else "%s, and so is everything you built here" % said


func _age(words: PackedStringArray) -> String:
	if words.size() != 1 or not words[0].is_valid_float():
		return "Use: age 0.5"
	var sound := clampf(words[0].to_float(), 0.0, 1.0)
	var count := 0
	for building in _game.buildings.near(_game.player.global_position, HOUSE_REACH):
		for one: Array in _game.buildings.weathering.open_parts(building):
			(one[0] as PlacedPart).sound = sound
			count += 1
		building.show_wear(true)
	for place in Equipment.SLOTS:
		var worn := _game.player.equipment.worn_at(place)
		if worn != null and worn.item.wears_thin():
			worn.durability = roundi(worn.item.max_durability * sound)
			_game.player.equipment.condition_changed.emit()
			count += 1
	return "%d parts are %s now" % [count, Wear.words(sound)] if count > 0 else "You have built nothing here"


func _strike(words: PackedStringArray) -> String:
	if words.size() == 1 and words[0] == "house":
		for building in _game.buildings.near(_game.player.global_position, HOUSE_REACH):
			if Weathering.highest_roof(building) != null:
				_game.buildings.weathering.strike(building, true)
				return "It hit the roof"
		return "There is no house here"
	return "It hit a tree" if _game.storms.strike_tree() else "There is no tree near enough"


func _grow() -> String:
	var count := 0
	for station in _game.stations.all():
		var garden := station.state.garden
		if garden != null and garden.crop != null:
			garden.growth = 1.0
			garden.health = 1.0
			garden.moisture = maxf(garden.moisture, 0.6)
			garden.changed.emit()
			count += 1
	return "%d beds are ripe" % count if count > 0 else "Nothing is sown yet"


func _fires() -> String:
	var count := 0
	for station in _game.stations.all():
		if station.state.definition.burns:
			station.state.fuel_minutes = station.state.definition.most_fuel_minutes
			count += int(station.state.light() or station.state.is_lit)
			station.state.changed.emit()
	return "%d fires and lights burn" % count


func _kill() -> String:
	var count := 0
	for animal in _game.wildlife.animals.duplicate():
		if not animal.is_dead() and animal.global_position.distance_to(_game.player.global_position) < KILL_REACH:
			animal.die(true)
			count += 1
	return "%d animals died" % count


func _values(word: String) -> PackedStringArray:
	var values: PackedStringArray = []
	for choice in _choices(word):
		values.append(choice[0])
	return values


func _set_need(words: PackedStringArray) -> String:
	if words.size() != 2 or words[0] not in NEEDS or not words[1].is_valid_float():
		return "Use: set hunger 40 (health, hunger, thirst, stamina, warmth or rest)"
	var value := clampf(words[1].to_float(), 1.0 if words[0] == "health" else 0.0, SurvivalState.MAXIMUM)
	_game.player.survival.set(words[0], value)
	return "%s is now %d" % [words[0].capitalize(), roundi(value)]


func _hurt(words: PackedStringArray) -> String:
	if words.size() != 1 or not words[0].is_valid_float() or words[0].to_float() <= 0.0:
		return "Use: hurt 20"
	_game.player.survival.damage(words[0].to_float(), "You were hurt by a debug command")
	return "Health is now %d" % roundi(_game.player.survival.health)


func _heal() -> String:
	var body := _game.player.survival
	if body.is_dead:
		return "Too late"
	for need in NEEDS:
		body.set(need, SurvivalState.MAXIMUM)
	body.cure()
	body.is_exhausted = false
	return "All needs are full"


func _go(words: PackedStringArray) -> String:
	var sampler := _game.world.sampler
	if words.size() == 1 and words[0] == "lake":
		return _move_to(sampler.lake_centre)
	if words.size() == 1 and words[0] == "start":
		return _move_to(Vector2(sampler.spawn_point.x, sampler.spawn_point.z))
	if words.size() == 2 and words[0].is_valid_float() and words[1].is_valid_float():
		return _move_to(Vector2(words[0].to_float(), words[1].to_float()))
	if words.size() == 1 and words[0] == "home":
		return _go_home()
	var wanted := "_".join(words)
	for marker in _game.atlas.markers.all:
		if not wanted.is_empty() and marker.title.to_lower().replace(" ", "_") == wanted:
			return _move_to(marker.at)
	var here := Vector2(_game.player.global_position.x, _game.player.global_position.z)
	var best: Place
	for place in _game.world.places.places:
		if (String(place.definition.id) == wanted or (wanted == "cave" and place.definition.cave != null)) and (best == null or place.at().distance_to(here) < best.at().distance_to(here)):
			best = place
	if best != null:
		# In front of it, not in the middle of its rocks.
		var ahead := best.frame.basis.z.normalized() * (4.0 if best.definition.cave != null else best.definition.radius * 0.8)
		return "%s. %s" % [best.definition.display_name, _move_to(best.at() + Vector2(ahead.x, ahead.z))]
	var near := _closest(wanted, _values("go"))
	return "Did you mean \"go %s\"?" % near if not near.is_empty() else "Use: go home, go lake, go start, go cave, go mine, a marker of yours, or X Z"


## Weather goes on from there: it thaws or grows as the days are.
func _ice(words: PackedStringArray) -> String:
	if words.size() != 1 or not words[0].is_valid_float():
		return "Use: ice 20, in centimetres"
	var metres := clampf(words[0].to_float(), 0.0, 60.0) * 0.01
	var ground := _game.world.weather.ground
	for i in ground.ice.size():
		ground.ice[i] = metres
	_game.world.ice.holes.clear()
	_game.ice_field.rebuild(_game.player.global_position)
	return "Lakes and slow rivers are open" if metres <= 0.0 else "Lakes and slow rivers are frozen, up to %d cm" % roundi(metres * 100.0)


## Onto the first floor or foundation of the nearest house.
func _go_home() -> String:
	var player := _game.player
	var best := Vector3.INF
	for building in _game.buildings.buildings:
		for placed in building.parts():
			if placed.part.layer == BuildingPart.Layer.FLOOR and placed.part.on_ground:
				var at := building.frame * (placed.transform().origin + Vector3.UP * 0.08)
				if best == Vector3.INF or player.global_position.distance_to(at) < player.global_position.distance_to(best):
					best = at
				break
	if best == Vector3.INF:
		return "You have no house yet"
	_game.world.focus_on(best)
	_game.buildings.focus_on(best)
	player.place_at(best, player.facing())
	return "Home"


func _find(words: PackedStringArray) -> String:
	if words.size() == 1 and _game.world.sampler is IslandSampler:
		var island := _game.world.sampler as IslandSampler
		for biome in island.biomes:
			if biome.id == StringName(words[0]):
				var spot: Variant = island.nearest_place(biome, Vector2(_game.player.global_position.x, _game.player.global_position.z))
				return _move_to(spot) if spot is Vector2 else "This island has no %s" % biome.display_name
	var here := _game.player.global_position
	var best: PlacedResource
	for resource in _game.world.all_resources():
		if words.size() == 1 and resource.definition.id == StringName(words[0]) and not _game.world.is_harvested(resource) \
				and (best == null or here.distance_squared_to(resource.transform.origin) < here.distance_squared_to(best.transform.origin)):
			best = resource
	if best == null:
		return "None nearby. Use: find forest, grassland, wetland, mountains or snow, or find fir, alder, boulder, reeds and so on"
	var at := best.transform.origin
	return _move_to(Vector2(at.x + 1.6, at.z))


func _move_to(at: Vector2) -> String:
	var edge := _game.world.sampler.half_size - 12.0
	var spot := at.clamp(Vector2(-edge, -edge), Vector2(edge, edge))
	var world := _game.world
	var height := maxf(world.height_at(spot.x, spot.y) + 0.1, world.water_level_at(spot.x, spot.y) - 1.2)
	_game.player.place_at(Vector3(spot.x, height, spot.y), _game.player.facing())
	world.focus_on(_game.player.global_position)
	return "You are at %d, %d" % [roundi(spot.x), roundi(spot.y)]


func _fire() -> String:
	var station := _game.stations.place(load("res://data/stations/campfire.tres") as StationDefinition, _game.player.actions.placement_spot(), 0.0)
	station.state.fuel_minutes = 360.0
	station.state.is_gift = true
	station.state.light()
	return "A fire burns in front of you"


func _build(words: PackedStringArray) -> String:
	var kind := words[0] if words.size() == 1 else ""
	if kind not in HOUSES:
		return "Use: build hut, build stone_hut or build hall"
	var player := _game.player
	var building := Building.new(Vector3.ZERO, player.facing())
	if kind == "hall":
		Huts.hall(building, 300)
	else:
		Huts.hut(building, "stone_" if kind == "stone_hut" else "")
	# In front of the player, with its door towards them.
	var ahead := Basis(Vector3.UP, player.facing())
	var middle := player.global_position + ahead * Vector3(0.0, 0.0, -4.5 - BuildingGrid.CELL)
	var origin := middle - ahead * Vector3(BuildingGrid.CELL, 0.0, BuildingGrid.CELL)
	origin.y = -INF
	for placed in building.parts():
		if placed.part.on_ground:
			for i in 9:
				var spot := building.frame.basis * (placed.transform().origin + Vector3(i % 3 - 1.0, 0.0, floorf(i / 3.0) - 1.0) * BuildingGrid.CELL * 0.5) + origin * Vector3(1, 0, 1)
				origin.y = maxf(origin.y, _game.world.height_at(spot.x, spot.z) + 0.12)
	building.frame.origin = origin
	_game.buildings.add(building)
	_game.buildings.focus_on(player.global_position)
	return "%d parts were put up" % building.size()


func _sleep() -> String:
	return "You lie down" if _game.sleeper.begin(1.0) else _game.sleeper.problem()


func _regrow() -> String:
	_game.world.clock.advance_minutes(30 * 1440.0)
	_game.world.regrow()
	return "Thirty days went by. It is day %d." % _game.world.clock.day()


func _animals() -> String:
	var life := _game.wildlife
	var square := life.habitat.square_at(_game.player.global_position.x, _game.player.global_position.z)
	var words: PackedStringArray = []
	for i in life.habitat.species.size():
		words.append("%s %d here, %d in all" % [life.habitat.species[i].display_name, life.population.count(i, square), roundi(life.population.total(i))])
	return "%s · %d shown" % [" · ".join(words), life.animals.size()]


func _bring(words: PackedStringArray) -> String:
	if words.is_empty() or _game.wildlife.habitat.index_of(StringName(words[0])) < 0:
		return "Use: bring deer 3 (%s)" % ", ".join(_game.wildlife.habitat.species.map(func(kind: SpeciesDefinition) -> String: return String(kind.id)))
	var player := _game.player
	var ahead := player.global_position + Basis(Vector3.UP, player.facing()) * Vector3(0.0, 0.0, -14.0)
	var amount := clampi(_amount(words), 1, 12)
	_game.wildlife.summon(StringName(words[0]), ahead, amount)
	return "%d of them stand ahead of you" % amount


func _tame() -> String:
	var won := 0
	for animal: Animal in _game.wildlife.animals.duplicate():
		var is_near := animal.global_position.distance_to(_game.player.global_position) < 60.0
		if is_near and animal.kind.can_be_kept() and not animal.is_dead() and (animal.kept == null or not animal.kept.is_own) and _game.livestock.own().size() < Livestock.MOST:
			_game.livestock.win(animal)
			won += 1
	return "%d of them are yours now" % won if won > 0 else "No goat, hen or horse is near. Try: bring goat 2"


func _map() -> String:
	_game.atlas.explored.reveal(Vector2.ZERO, _game.world.sampler.half_size * 2.0)
	for place in _game.world.places.places:
		_game.places.discoveries.find_place(place)
	return "You know the whole land"


func _info() -> String:
	var at := _game.player.global_position
	return "Seed %d · %s at %d, %d, %d · %d frames per second · %d draw calls · %d MB" % [Session.world_seed, _game.world.sampler.region_name(at.x, at.z), roundi(at.x), roundi(at.y), roundi(at.z),
		Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), OS.get_static_memory_usage() / 1048576]


## The thing somebody means by "stone axe 2" or "stone_axe".
func _item(words: PackedStringArray) -> ItemDefinition:
	var parts := words.duplicate()
	if parts.size() > 1 and parts[-1].is_valid_int():
		parts.resize(parts.size() - 1)
	var wanted := "_".join(parts)
	if wanted.is_empty():
		return null
	if Session.catalogue.has(StringName(wanted)):
		return Session.catalogue.find(StringName(wanted))
	for id in Session.catalogue.ids():
		if Session.catalogue.find(id).display_name.to_lower().replace(" ", "_") == wanted:
			return Session.catalogue.find(id)
	return null


func _amount(words: PackedStringArray) -> int:
	return clampi(words[-1].to_int(), 1, 999) if words.size() > 1 and words[-1].is_valid_int() else 1


func _item_help(command: String, words: PackedStringArray) -> String:
	var typed := words.duplicate()
	if typed.size() > 1 and typed[-1].is_valid_int():
		typed.resize(typed.size() - 1)
	var near := _closest("_".join(typed), PackedStringArray(Session.catalogue.ids().map(func(id: StringName) -> String: return String(id))))
	return "There is no such thing. Did you mean \"%s %s\"?" % [command, near] if not near.is_empty() else "Use: %s ITEM AMOUNT, such as %s firewood 10" % [command, command]
