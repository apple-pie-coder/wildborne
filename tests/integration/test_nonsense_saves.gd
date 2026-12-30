extends BuildTest
## Saves whose checksum is right but whose contents are not: from a faulty mod, a bad edit or a
## fault in some version of the game. Whatever is in there, the game either says why it cannot
## open it, or it opens, can be played, and can be saved again.

const BREAKS := 40
const ROUNDS := 5
const NONSENSE: Array = [null, true, false, -1, 0, 7, -1.5, 0.5, 1e18, -1e18, 9007199254740993, "", "x", "-3", "stone", "ünïcode 茶", [], {}, [1], [null, null, null, null], {"a": 1}, {"id": "nothing", "count": -5}]

static var _rich: String = ""


## A game with something of everything in it, as text. Made once for all tests here.
func _rich_save() -> String:
	if not _rich.is_empty():
		return _rich
	await _go_to_open_ground()
	var commands := CheatCommands.new(game)
	commands.run("build hut")
	commands.run("give everything")
	commands.run("bring deer 2")
	commands.run("bring wolf 2")
	commands.run("skill everything 4")
	commands.run("learn everything")
	commands.run("speed 2")
	commands.run("nospoil")
	game.atlas.markers.add(Vector2(100.0, 50.0), "Clay Bank")
	for place: Place in game.world.places.places.slice(0, 12):
		game.places.discoveries.find_place(place)
	player.survival.hurt(Injury.Kind.WOUND)
	player.survival.taint = 30.0
	var at := player.global_position
	for kind: Array in [["garden_bed", 3.0], ["hearth", 4.5], ["sand_filter", 6.0], ["rain_barrel", 7.0], ["snare", 8.0], ["smoke_rack", 9.5], ["torch_holder", 11.0]]:
		_station(kind[0], at + Vector3(kind[1], 0.0, 3.0))
	for station in game.stations.all():
		if station.state.garden != null:
			station.state.garden.crop = CropDefinition.find(&"turnip")
			station.state.garden.growth = 0.4
		if station.state.definition.burns:
			station.state.fuel_minutes = 100.0
			station.state.light()
	_have(&"plant_fibre", 9)
	player.crafting.add(Session.recipes.find(&"cord"), 2, player.inventory)
	game.world.changes.progress[&"something"] = 3.0
	for i in 5:
		game.pickups.drop(ItemStack.new(Session.catalogue.find(&"stone"), i + 1), at + Vector3(i, 0.0, -3.0))
	commands.run("bring goat 2")
	commands.run("bring horse 1")
	commands.run("bring fowl 2")
	commands.run("tame")
	for knows in game.livestock.own():
		if knows.kind.can_be_ridden():
			knows.has_halter = true
			knows.bags = Inventory.new(knows.kind.bag_slots)
			knows.bags.add(Session.catalogue.find(&"stone"), 3)
		knows.carrying = 0.4
	check(game.livestock.own().size() >= 5, "animals of the player's own")
	for i in 6:
		game.world.meadow.cut(at + Vector3(i * 0.7, 0.0, -5.0))
	game.notes = "Clay below the big fir."
	equal(game.save_game(), "", "a rich game was saved")
	_rich = JSON.stringify(Session.store.read(1)["payload"])
	return _rich


func _break_and_play(first_seed: int) -> void:
	var text: String = await _rich_save()
	for round_ in ROUNDS:
		var dice := RandomNumberGenerator.new()
		dice.seed = first_seed + round_
		var payload: Dictionary = JSON.parse_string(text)
		var broken := _break(payload, dice)
		await end_game()
		var problem := Session.adopt(1, JSON.parse_string(JSON.stringify(payload)))
		equal(problem, "", "seed %d is taken" % (first_seed + round_))
		await start_game()
		if not game.is_running:
			check(false, "seed %d does not start: %s" % [first_seed + round_, broken])
			return
		await seconds(0.8)
		var body := player.survival
		check(player.global_position.is_finite() and absf(player.global_position.x) <= game.world.sampler.half_size, "seed %d: somewhere on the island" % dice.seed)
		for need: StringName in [&"health", &"hunger", &"thirst", &"stamina", &"warmth", &"rest"]:
			var value: float = body.get(need)
			check(is_finite(value) and value >= 0.0 and value <= 100.0, "seed %d: %s is %s" % [first_seed + round_, need, value])
		check(is_finite(game.world.clock.total_minutes) and game.world.clock.total_minutes >= 0.0, "seed %d: the clock" % (first_seed + round_))
		for slot in player.inventory.size():
			var stack := player.inventory.stack_at(slot)
			check(stack == null or (stack.item != null and stack.count > 0 and stack.count <= stack.item.max_stack), "seed %d: slot %d" % [first_seed + round_, slot])
		for screen: GameUI.Screen in [GameUI.Screen.INVENTORY, GameUI.Screen.MAP, GameUI.Screen.JOURNAL, GameUI.Screen.CRAFTING]:
			(game.get_node("GameUI") as GameUI).open(screen)
			await tree.process_frame
		(game.get_node("GameUI") as GameUI).open(GameUI.Screen.NONE)
		player.reads_devices = false
		if not body.is_dead and game.is_safe_to_save():
			equal(game.save_game(2), "", "seed %d: it can be saved again" % (first_seed + round_))
			check(Session.store.read(2).has("payload"), "seed %d: and read again" % (first_seed + round_))


## Replaces or removes values anywhere in the save. Returns where. Only the large parts as a
## whole and what makes the land stay, see test_what_cannot_be_opened.
func _break(payload: Dictionary, dice: RandomNumberGenerator) -> PackedStringArray:
	var where: PackedStringArray = []
	for i in BREAKS:
		var inside: Variant = payload
		var path := ""
		# A random way down. Short lists and deep ones get their share.
		while true:
			var keys: Array = (inside as Dictionary).keys() if inside is Dictionary else range((inside as Array).size())
			if keys.is_empty():
				break
			var key: Variant = keys[dice.randi() % keys.size()]
			path += "/" + str(key)
			var next: Variant = inside[key]
			if path in ["/world/seed", "/world/generator"]:
				break
			if (next is Dictionary or next is Array) and not next.is_empty() and (path.count("/") == 1 or dice.randf() < 0.93):
				inside = next
				continue
			if inside is Dictionary and dice.randf() < 0.2:
				(inside as Dictionary).erase(key)
			else:
				var value: Variant = NONSENSE[dice.randi() % NONSENSE.size()]
				# The lists of a constant cannot be changed, and a later break may go inside.
				inside[key] = value.duplicate(true) if value is Array or value is Dictionary else value
			where.append(path)
			break
	return where


func test_nonsense_a() -> void:
	await _break_and_play(100)


func test_nonsense_b() -> void:
	await _break_and_play(200)


func test_nonsense_c() -> void:
	await _break_and_play(300)


func test_nonsense_d() -> void:
	await _break_and_play(400)


## Without its land there is no game, and that is said. Any other part may be missing.
func test_what_cannot_be_opened() -> void:
	var text: String = await _rich_save()
	for key: String in ["seed", "generator"]:
		for value: Variant in NONSENSE:
			var payload: Dictionary = JSON.parse_string(text)
			payload["world"][key] = value
			var is_fine: bool = key == "seed" and str(value).is_valid_int()
			if not is_fine and not (key == "generator" and Saved.is_number(value) and LandGenerators.has(int(value))):
				check(not Session.adopt(1, payload).is_empty(), "%s is %s" % [key, value])
	for value: Variant in NONSENSE:
		var payload: Dictionary = JSON.parse_string(text)
		payload["world"] = value
		check(not Session.adopt(1, payload).is_empty(), "the world is %s" % [value])
	for value: Variant in [null, 7, "x", [], {}]:
		var payload: Dictionary = JSON.parse_string(text)
		payload["player"] = value
		payload["summary"] = value
		for part: String in payload["world"].keys():
			if part not in ["seed", "generator"]:
				payload["world"][part] = value
		await end_game()
		equal(Session.adopt(1, payload), "", "a world with nothing but %s in it" % [value])
		await start_game()
		check(game.is_running and not player.survival.is_dead, "starts with %s" % [value])
		await seconds(0.3)
		equal(game.save_game(2), "", "and is saved")
