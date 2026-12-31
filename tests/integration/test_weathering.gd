extends BuildTest
## Houses that wear out in rain and storm, and are mended with the mallet.


func _force(wind: float, falling: float = 0.0, storm: float = 0.0, angle: float = 0.0) -> void:
	var sky := SkyState.new()
	sky.wind = wind
	sky.falling = falling
	sky.cloud = 1.0
	sky.storm = storm
	sky.wind_angle = angle
	game.world.weather.forced = sky


func _pass(hours: float, at_once: bool = true) -> void:
	var steps := 1 if at_once else ceili(hours)
	for i in steps:
		game.world.clock.total_minutes += hours * 60.0 / steps
		game.buildings.weathering.advance()


func _sounds(house: Building) -> PackedFloat32Array:
	var found: PackedFloat32Array = []
	for placed in house.parts():
		found.append(placed.sound)
	return found


func _roofs(house: Building) -> Array[PlacedPart]:
	return house.parts().filter(func(placed: PlacedPart) -> bool: return placed.part.layer == BuildingPart.Layer.ROOF)


func test_thirty_days_come_to_the_same_however_they_pass() -> void:
	var house := await _raise_hut()
	var weathering := game.buildings.weathering
	weathering.advance()
	var from := game.world.clock.total_minutes
	_pass(720.0, false)
	var slowly := _sounds(house)
	for placed in house.parts():
		placed.sound = 1.0
	game.world.clock.total_minutes = from
	weathering.hour = floori(from / 60.0)
	_pass(720.0)
	var at_once := _sounds(house)
	var worst := 0.0
	for i in slowly.size():
		worst = maxf(worst, absf(slowly[i] - at_once[i]))
	check(worst < 0.002, "hour by hour and in one go differ by %.4f" % worst)
	var straw := _roofs(house)
	check(straw.all(func(placed: PlacedPart) -> bool: return placed.sound < 0.65), "thatch has got old: %.2f" % straw[0].sound)
	check(house.parts().any(func(placed: PlacedPart) -> bool: return placed.part.id == &"wall" and placed.sound > 0.6 and placed.sound < 0.98), "walls less so")
	equal(house.parts().filter(func(placed: PlacedPart) -> bool: return placed.part.layer == BuildingPart.Layer.FLOOR and placed.sound < 1.0).size(), 0, "the floor stayed dry")
	equal(house.size(), slowly.size(), "nothing has fallen down")
	# Nobody comes back to dust, however long they were away.
	weathering.hour = 0
	game.world.clock.total_minutes += 60.0 * 24.0 * 4000.0
	var before := Time.get_ticks_msec()
	weathering.advance()
	check(Time.get_ticks_msec() - before < 2000, "years are caught up with in %d ms" % (Time.get_ticks_msec() - before))


func test_a_storm_tears_at_the_windward_side_and_the_dial_stops_it() -> void:
	var house := await _raise_hut()
	var weathering := game.buildings.weathering
	weathering.advance()
	game.change_rules(Session.rules_id, {&"weathering": 0.0})
	_force(1.0, 0.9, 0.0)
	_pass(24.0)
	equal(_sounds(house).count(1.0), house.size(), "switched off, nothing happens")
	game.change_rules(Session.rules_id, {})
	var told: Array[String] = []
	game.notified.connect(func(text: String) -> void: told.append(text))
	var lost := {}
	for round_ in 6:
		for placed in house.parts():
			placed.sound = 1.0
		_pass(12.0)
		for one: Array in weathering.open_parts(house):
			var side: int = signi(roundi((one[1] as Vector2).x * 10.0))
			if (one[0] as PlacedPart).part.layer == BuildingPart.Layer.EDGE:
				lost[side] = lost.get(side, 0.0) + 1.0 - (one[0] as PlacedPart).sound
	check(lost.get(-1, 0.0) > lost.get(1, 0.0) * 1.5, "the wind blows to +X, so walls that look to -X suffer: %s" % lost)
	check(await wait_until(func() -> bool: return told.any(func(text: String) -> bool: return "storm tore at your house" in text), 3.0), "the player is told: %s" % [told])


func test_a_worn_wall_is_mended_with_the_mallet_and_the_key_goes_on() -> void:
	var house := await _raise_hut()
	_force(0.1)
	var walls := house.parts().filter(func(placed: PlacedPart) -> bool: return placed.part.id == &"wall")
	for wall: PlacedPart in walls:
		wall.sound = 0.3
	house.show_wear(true)
	await _hold_mallet()
	var first: PlacedPart = walls[0]
	await _look_from(house.frame * Vector3(2.4, 0.05, 2.4), house.frame * first.centre())
	check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.kind == ActionTarget.Kind.MEND, 2.0), "a worn wall can be mended")
	var target := player.actions.target
	equal([target.verb, target.allowed], ["Mend", false], "but not without wood: %s, %s" % [target.title, target.reason])
	check("damaged" in target.title, "it says how bad it is: %s" % target.title)
	var needs := Wear.mending_cost(first)
	var id: StringName = needs.keys()[0]
	_have(id, needs[id] * walls.size())
	player.survival.stamina = 100.0
	check(await interact_until(func() -> bool: return walls.all(func(wall: PlacedPart) -> bool: return is_equal_approx(wall.sound, 1.0)), 40.0), "holding the key mends all %d, now %s" % [walls.size(), walls.map(func(wall: PlacedPart) -> float: return wall.sound)])
	equal(player.inventory.count_of(id), 0, "each took its share")
	check(player.held_stack() == null or player.held_stack().durability < player.held_stack().item.max_durability, "and the mallet is a little worn")
	await seconds(0.3)
	check(player.actions.target == null or player.actions.target.kind != ActionTarget.Kind.MEND, "nothing is left to mend")


func test_a_door_that_is_a_little_worn_still_opens() -> void:
	var house := await _raise_hut()
	_force(0.1)
	var door: PlacedPart = house.parts().filter(func(placed: PlacedPart) -> bool: return placed.part.layer == BuildingPart.Layer.DOOR and not placed.part.is_shutter)[0]
	await _hold_mallet()
	_have(&"boards", 5)
	door.sound = 0.8
	await _look_from(house.frame * (door.transform().origin + Vector3(0.0, 0.05, -1.4)), house.frame * door.centre())
	check(await wait_until(func() -> bool: return player.actions.target != null, 2.0), "something to do")
	equal(player.actions.target.kind, ActionTarget.Kind.DOOR, "one can go out")
	door.sound = 0.3
	check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.kind == ActionTarget.Kind.MEND, 2.0), "a damaged one is mended first")


func test_through_a_broken_roof_it_rains() -> void:
	var house := await _raise_hut()
	var inside := house.frame * Vector3(1.2, 0.1, 1.2)
	var fire := _station("campfire", inside)
	var dry := game.buildings.room_at(inside).cover
	check(dry > 0.95 and game.stations.open_sky(fire) < 0.05, "dry at first: %.2f" % dry)
	for roof in _roofs(house):
		roof.sound = 0.45
	house.show_wear(true)
	near(game.buildings.room_at(inside).cover, dry, "a worn roof still keeps the rain off", 0.01)
	for roof in _roofs(house):
		roof.sound = 0.0
	house.show_wear(true)
	var wet := game.buildings.room_at(inside).cover
	check(wet < 0.5, "a broken one does not: %.2f" % wet)
	check(game.stations.open_sky(fire) > 0.5, "it rains on the fire: %.2f" % game.stations.open_sky(fire))
	_have(&"reed", 40)
	await _hold_mallet()
	for roof in _roofs(house):
		game.buildings.mend(house, roof)
	near(game.buildings.room_at(inside).cover, dry, "mended, it is dry again", 0.01)


func test_lightning_makes_a_hole_and_says_so() -> void:
	var house := await _raise_hut()
	_force(0.3)
	var told: Array[String] = []
	game.notified.connect(func(text: String) -> void: told.append(text))
	var top := Weathering.highest_roof(house)
	game.buildings.weathering.strike(house, true)
	equal(top.sound, 0.0, "the highest part of the roof is broken")
	check(_roofs(house).filter(func(roof: PlacedPart) -> bool: return roof.sound < 0.7).size() > 1, "and some around it")
	check(await wait_until(func() -> bool: return told.any(func(text: String) -> bool: return "Lightning" in text), 4.0), "the player is told: %s" % [told])
	var health := player.survival.health
	await seconds(0.5)
	equal(player.survival.health, health, "nobody is hurt")


func test_lightning_fells_a_tree_away_from_houses() -> void:
	var house := await _raise_hut()
	var before := game.pickups.get_child_count()
	var standing := game.world.harvestable_near(player.global_position, 90.0).filter(func(one: PlacedResource) -> bool: return one.definition.falls_over)
	check(game.storms.strike_tree(), "a tree is hit")
	var gone := standing.filter(func(one: PlacedResource) -> bool: return game.world.is_harvested(one))
	equal(gone.size(), 1, "one tree")
	var at: Vector3 = gone[0].transform.origin
	check(at.distance_to(player.global_position) >= Storms.TREE_REACH.x and game.buildings.near(at, Storms.CLEAR_OF_HOUSES).is_empty(), "not on somebody's head")
	check(game.pickups.get_child_count() >= before + 3, "wood and charcoal lie there")
	check(house.size() > 0, "the house stands")


func test_a_fence_keeps_a_storm_off_the_garden() -> void:
	var at := await _go_to_open_ground()
	var open := _station("garden_bed", at + Vector3(0.0, 0.0, 4.0))
	var kept := _station("garden_bed", at + Vector3(0.0, 0.0, -4.0))
	if open == null or kept == null:
		check(false, "two beds")
		return
	for bed: Station in [open, kept]:
		bed.state.garden.crop = CropDefinition.all()[0]
		bed.state.garden.growth = 0.6
		bed.state.garden.moisture = 0.9
	# The wind blows to +X, so the fence stands on the side of -X.
	var fence := Building.new(kept.global_position + Vector3(-1.8, 0.0, -3.6))
	for z in 3:
		fence.put(PlacedPart.new(Huts.part(&"fence"), Vector4i(0, 0, z, 1)))
	game.buildings.add(fence)
	game.stations._look_up()
	var lee := game.stations.lee_at(kept.global_position)
	check(lee[4] > 0.7 and lee[0] < 0.1, "the lee is behind the fence: %s" % [lee])
	_force(0.95, 0.3)
	game.world.clock.total_minutes += 90.0
	game.stations.advance()
	check(open.state.garden.is_flattened(), "the open bed lies flat: %.2f" % open.state.garden.lodged)
	check(kept.state.garden.lodged < open.state.garden.lodged * 0.5, "the other one stands: %.2f" % kept.state.garden.lodged)


func test_a_save_keeps_the_wear_and_an_older_one_begins_as_new() -> void:
	var house := await _raise_hut()
	for placed in house.parts():
		placed.sound = 0.5
	game.buildings.weathering.advance()
	var hour := game.buildings.weathering.hour
	equal(game.save_game(1), "", "saved")
	var payload: Dictionary = Session.store.read(1)["payload"]
	equal(int(payload["world"]["weathered"]), hour, "the hour is in the save")
	await end_game()
	Session.pending = payload.duplicate(true)
	await start_game()
	equal(game.buildings.buildings.size(), 1, "the house is there")
	check(game.buildings.buildings[0].parts().all(func(placed: PlacedPart) -> bool: return absf(placed.sound - 0.5) < 0.02), "as worn as before")
	# The same as version 1.7.0 wrote it.
	var old := payload.duplicate(true)
	(old["world"] as Dictionary).erase("weathered")
	for entry: Dictionary in old["world"]["buildings"]:
		for part: Dictionary in entry["parts"]:
			part.erase("sound")
	var updated := SaveMigrator.new().migrate(old, 15)
	check(updated.has("payload"), "it can be updated: %s" % updated.get("error", ""))
	equal(updated["payload"]["world"]["weathered"], hour, "the weather begins with now")
	await end_game()
	Session.pending = updated["payload"]
	await start_game()
	check(game.buildings.buildings[0].parts().all(func(placed: PlacedPart) -> bool: return placed.sound > 0.98), "as good as new")


func test_cheats_for_wear() -> void:
	var house := await _raise_hut()
	var cheats := CheatCommands.new(game)
	check("damaged" in cheats.run("age 0.3"), "worn down")
	check(_roofs(house).all(func(roof: PlacedPart) -> bool: return is_equal_approx(roof.sound, 0.3)), "all of the roof")
	cheats.run("mend")
	equal(_sounds(house).count(1.0), house.size(), "all is new again")
	check("roof" in cheats.run("strike house"), "lightning")
	equal(Weathering.highest_roof(house).sound, 0.0, "a hole")
	cheats.run("nowear")
	equal(game.buildings.weathering.factor, 0.0, "nothing wears out")
