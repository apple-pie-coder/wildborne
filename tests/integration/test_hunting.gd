extends HuntTest
## Hunting, fishing and trapping, done the way a player does it.


func test_a_deer_is_shot_and_cut_up() -> void:
	await go_to_the_heath()
	await take_only(&"bow", {&"arrow": 12, &"stone_knife": 1})
	var carcass: Animal
	for attempt in 6:
		send_all_away()
		var deer: Animal = life.summon(&"deer", ahead(13.0), 1).members[0]
		await shoot_at(deer)
		if life.carcasses.is_empty() and is_instance_valid(deer) and deer.bleeding > 0.0:
			check(deer.state == AnimalMind.State.FLEE, "a wounded deer runs")
			check(await wait_until(func() -> bool: return life.trails.near(deer.global_position, 30.0, TrailField.BLOOD) > 0, 3.0), "and leaves blood behind")
			await wait_until(func() -> bool: return deer.is_dead(), 30.0)
		if not life.carcasses.is_empty():
			carcass = life.carcasses[0]
			break
	check(player.inventory.count_of(&"arrow") >= 8, "within four well aimed shots, %d arrows are left" % player.inventory.count_of(&"arrow"))
	check(carcass != null, "a deer was killed")
	if carcass == null:
		return
	player.input.clear()
	await stand_by(carcass.global_position, 1.3)
	player.camera_rig.pitch = -0.7
	await seconds(0.3)
	check(player.actions.target != null and player.actions.target.kind == ActionTarget.Kind.CARCASS, "the dead deer can be cut up")
	check(await interact_until(func() -> bool: return life.carcasses.is_empty(), 40.0), "it was cut up")
	check(player.inventory.count_of(&"raw_meat") >= 3, "there is meat")
	check(player.inventory.count_of(&"hide") >= 1, "and a hide")
	check(player.inventory.count_of(&"bone") >= 1, "and bones")


func test_a_kill_is_missing_from_the_numbers() -> void:
	await go_to_the_heath()
	var index := life.habitat.index_of(&"deer")
	var square := life.habitat.square_at(HEATH.x, HEATH.y)
	life.population.numbers[index][square] = 6.0
	var deer := life.summon(&"deer", ahead(12.0), 2)
	(deer.members[0] as Animal).die(true)
	near(life.population.numbers[index][square], 5.0, "one deer less lives here")
	equal(life.population.count(index, square), 5, "and one body less will be shown")


func test_the_spear_is_thrust_and_thrown() -> void:
	await go_to_the_heath()
	await take_only(&"spear")
	var hare: Animal = life.summon(&"boar", ahead(1.7), 1).members[0]
	var before := hare.health
	await follow(hare, 0.1)
	player.input.use_held = true
	await seconds(0.05)
	player.input.use_held = false
	check(await wait_until(func() -> bool: return hare.health < before, 1.5), "a quick press thrusts")
	equal(player.inventory.count_of(&"spear"), 1, "and keeps the spear")
	send_all_away()
	await seconds(1.0)
	player.camera_rig.pitch = -0.12
	player.input.use_held = true
	await seconds(0.7)
	check(player.weapons.is_aiming(), "holding takes aim")
	player.input.use_held = false
	await seconds(1.6)
	equal(player.inventory.count_of(&"spear"), 0, "letting go throws it")
	var lying: Array[ItemPickup] = []
	for child in game.pickups.get_children():
		if child is ItemPickup and (child as ItemPickup).stack.item.id == &"spear":
			lying.append(child)
	equal(lying.size(), 1, "it is somewhere out there")
	if lying.is_empty():
		return
	check(lying[0].global_position.distance_to(player.global_position) > 4.0, "a good way off")
	var saved := JSON.stringify(game.pickups.to_data())
	check(saved.contains("spear"), "and is saved where it sticks")
	await stand_by(lying[0].global_position, 1.0)
	check(await interact_until(func() -> bool: return player.inventory.count_of(&"spear") == 1, 6.0), "and can be picked up again")


func test_no_arrows_no_shot() -> void:
	await go_to_the_heath()
	await take_only(&"bow")
	var told: Array[String] = []
	player.weapons.notified.connect(func(text: String) -> void: told.append(text))
	player.input.use_held = true
	await seconds(0.3)
	player.input.use_held = false
	check(not player.weapons.is_aiming(), "nothing to aim with")
	equal(told, ["You have no arrows"] as Array[String], "and it says why")


func test_a_fish_is_caught_with_the_rod() -> void:
	life = game.wildlife
	var sampler := game.world.sampler
	var from := sampler.spawn_point
	var way := (sampler.lake_centre - Vector2(from.x, from.z)).normalized()
	var spot := Vector2(from.x, from.z)
	while game.world.water_depth(spot.x + way.x * 1.2, spot.y + way.y * 1.2) < 0.05:
		spot += way * 0.5
	player.place_at(Vector3(spot.x, game.world.height_at(spot.x, spot.y) + 0.05, spot.y), 0.0)
	player.camera_rig.yaw = atan2(-way.x, -way.y)
	player.camera_rig.pitch = -0.2
	game.world.focus_on(player.global_position)
	await take_only(&"fishing_rod")
	await seconds(0.5)
	var angler := player.angler
	player.input.use_held = true
	await seconds(0.1)
	player.input.use_held = false
	check(await wait_until(func() -> bool: return angler.step == PlayerAngler.Step.WAITING, 4.0), "the float lies on the water")
	check(game.world.water_depth(angler.float_at.x, angler.float_at.z) > 0.5, "where it is deep")
	var all_fish := func() -> float:
		var sum := 0.0
		for i in life.habitat.species.size():
			if life.habitat.species[i].medium == SpeciesDefinition.Medium.UNDERWATER:
				sum += life.population.total(i)
		return sum
	var before: float = all_fish.call()
	# Too slow the first time.
	check(await wait_until(func() -> bool: return angler.step == PlayerAngler.Step.BITING, 90.0), "a fish bites")
	check(await wait_until(func() -> bool: return angler.step == PlayerAngler.Step.WAITING, 5.0), "whoever sleeps loses it")
	equal(player.inventory.count_of(&"raw_fish"), 0, "nothing caught")
	check(await wait_until(func() -> bool: return angler.step == PlayerAngler.Step.BITING, 90.0), "another one bites")
	player.input.use_held = true
	await seconds(0.1)
	player.input.use_held = false
	check(await wait_until(func() -> bool: return player.inventory.count_of(&"raw_fish") > 0, 5.0), "and is landed")
	near(all_fish.call(), before - 1.0, "one fish less in the lake", 0.01)
	player.camera_rig.yaw += PI
	player.input.use_held = true
	await seconds(0.1)
	player.input.use_held = false
	await seconds(0.2)
	equal(angler.step, PlayerAngler.Step.READY, "no casting onto land")


func test_a_snare_catches_while_nobody_is_near() -> void:
	await go_to_the_heath()
	await take_only(&"stone_knife")
	var index := life.habitat.index_of(&"hare")
	var square := life.habitat.square_at(HEATH.x, HEATH.y)
	life.population.numbers[index][square] = maxf(life.habitat.room[index][square], 4.0)
	var snare := game.stations.place(load("res://data/stations/snare.tres") as StationDefinition, ahead(1.4), 0.3)
	player.actions.station_opened.emit(snare)
	equal((game.get_node("GameUI") as GameUI).screen, GameUI.Screen.TRAP, "it tells how good the place is")
	(game.get_node("GameUI") as GameUI).open(GameUI.Screen.NONE)
	player.reads_devices = false
	for hour in 72:
		game.traps._on_hour(3 + hour / 24, hour % 24, hour % 24)
	check(not snare.has_catch(), "nothing walks into it beside a person")
	var home := player.global_position
	life.presence.at = home + Vector3(300, 0, 0)
	var hours := 0
	while not snare.has_catch() and hours < 24 * 20:
		game.traps._on_hour(3 + hours / 24, hours % 24, hours % 24)
		hours += 1
	check(snare.has_catch(), "a hare is caught within %d hours" % hours)
	check(hours > 2, "but not at once")
	check(snare.get_node_or_null(^"Catch") != null, "and lies there")
	await seconds(0.3)
	look_at_point(snare.global_position)
	player.camera_rig.pitch = -0.7
	await seconds(0.3)
	equal(player.actions.target.verb if player.actions.target != null else "", "Take the catch", "it can be taken")
	check(await interact_until(func() -> bool: return not snare.has_catch(), 3.0), "with one press")
	check(player.inventory.count_of(&"raw_meat") + player.inventory.count_of(&"hide") > 0, "into the pack")
	await tree.process_frame
	equal(snare.get_node_or_null(^"Catch"), null, "the snare is empty again")


func test_a_fish_trap_belongs_in_the_water() -> void:
	var trap := load("res://data/stations/basket_trap.tres") as StationDefinition
	await go_to_the_heath()
	check(not game.stations.problem_at(trap, ahead(2.0)).is_empty(), "not on dry land")
	var sampler := game.world.sampler
	var from := Vector2(sampler.spawn_point.x, sampler.spawn_point.z)
	var way := (sampler.lake_centre - from).normalized()
	var spot := from
	while game.world.water_depth(spot.x, spot.y) < 0.4:
		spot += way * 0.25
	var at := Vector3(spot.x, game.world.height_at(spot.x, spot.y), spot.y)
	player.place_at(at + Vector3.UP * 0.1, 0.0)
	game.world.focus_on(at)
	await seconds(0.3)
	equal(game.stations.problem_at(trap, at + Vector3(way.x, 0, way.y) * 0.1), "", "but in the shallows")
	var set_up := game.stations.place(trap, at, 0.0)
	check(game.traps.chance(&"pike", at, 6) > 0.0, "where pike pass by")
	equal(game.traps.outlook(set_up)[1], true, "a place worth waiting at")
