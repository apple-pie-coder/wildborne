extends BuildTest
## A garden bed from the first cut of the hoe to the meal.


var ui: GameUI


func before_each() -> void:
	await super()
	ui = game.get_node("GameUI") as GameUI


func _slot(id: StringName) -> int:
	for slot in player.inventory.size():
		if player.inventory.stack_at(slot) != null and player.inventory.stack_at(slot).item.id == id:
			return slot
	return Inventory.NO_SLOT


## Digs a bed right in front of the player with the hoe in the hand.
func _dig() -> Station:
	if _slot(&"stone_hoe") == Inventory.NO_SLOT:
		_have(&"stone_hoe")
	player.held_slot = player.actions.take_in_hand(_slot(&"stone_hoe"))
	var before := game.stations.all().size()
	player.input.use_held = true
	await seconds(0.05)
	player.input.use_held = false
	check(await wait_until(func() -> bool: return game.stations.all().size() > before, 4.0), "the ground is dug: %s" % game.stations.problem_at(load("res://data/stations/garden_bed.tres") as StationDefinition, player.actions.placement_spot()))
	await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
	return game.stations.all()[-1] if game.stations.all().size() > before else null


## Open ground with grass on it.
func _go_to_soft_ground() -> Vector3:
	var start := game.world.sampler.spawn_point
	var bed := load("res://data/stations/garden_bed.tres") as StationDefinition
	for i in 900:
		var at := Vector2(start.x, start.z) + Vector2.from_angle(i * 2.4) * sqrt(i) * 3.0
		var place := Vector3(at.x, game.world.height_at(at.x, at.y), at.y)
		if not Digging.problem_at(game.world, place).is_empty() or not Digging.problem_at(game.world, place + Vector3(0, 0, -2)).is_empty():
			continue
		player.place_at(place + Vector3.UP * 0.05, 0.0)
		game.world.focus_on(player.global_position)
		await seconds(0.4)
		if game.stations.problem_at(bed, place + Vector3(0, 0, -1.4)).is_empty() and game.stations.problem_at(bed, place + Vector3(0, 0, -2.0)).is_empty() and game.stations.problem_at(bed, player.actions.placement_spot()).is_empty():
			return player.global_position
	check(false, "there is soft ground")
	return start


func _pass_days(days: float) -> void:
	game.world.clock.advance_minutes(days * 1440.0)
	game.stations.advance()


func test_from_the_hoe_to_the_harvest() -> void:
	await _go_to_soft_ground()
	var bed := await _dig()
	if bed == null:
		return
	equal(player.inventory.count_of(&"stone_hoe"), 1, "the hoe is not used up")
	check(player.inventory.stack_at(_slot(&"stone_hoe")).durability < Session.catalogue.find(&"stone_hoe").max_durability, "but wears")
	var sown: CropDefinition
	for crop in CropDefinition.all():
		if player.inventory.count_of(crop.seed_item) >= crop.seeds_needed and crop.id != &"berry_bush":
			sown = crop
	check(sown != null, "there were seeds in the ground")
	if sown == null:
		return
	ui.use_station(bed)
	equal(ui.screen, GameUI.Screen.GARDEN, "the bed has its own screen")
	equal(player.actions.sow(bed, sown), "", "sown")
	check(not player.actions.sow(bed, sown).is_empty(), "not twice")
	bed.state.garden.moisture = 0.1
	check(not player.actions.water(bed).is_empty(), "no water without a bowl")
	_have(&"bowl_of_water", 1)
	equal(player.actions.water(bed), "", "watered")
	equal(player.inventory.count_of(&"wooden_bowl"), 1, "the bowl comes back")
	check(bed.state.garden.moisture > 0.4, "it went into the soil")
	ui.open(GameUI.Screen.NONE)
	player.reads_devices = false
	var days := 0.0
	while not bed.is_ripe() and days < 14.0:
		_pass_days(0.5)
		days += 0.5
		bed.state.garden.water(0.4)
	check(bed.is_ripe(), "%s is ripe after %.1f days: %.2f" % [sown.id, days, bed.state.garden.growth])
	print("    %s: ripe after %.1f days" % [sown.id, days])
	var before := player.inventory.count_of(sown.seed_item)
	await stand_by(bed.global_position, 1.1)
	player.camera_rig.pitch = -0.8
	await seconds(0.3)
	check(await interact_until(func() -> bool: return bed.state.garden.is_empty(), 5.0), "harvested by hand, target %s" % player.actions.target)
	check(player.inventory.count_of(sown.seed_item) > before, "with new seeds")


func test_beds_need_open_soft_ground() -> void:
	var bed := load("res://data/stations/garden_bed.tres") as StationDefinition
	var at := await _go_to_soft_ground()
	equal(game.stations.problem_at(bed, at + Vector3(0, 0, -1.4)), "", "grass is fine")
	var lake := Vector3.ZERO
	for i in 3000:
		var spot := Vector2.from_angle(i * 2.4) * sqrt(i) * 3.0 + Vector2(at.x, at.z)
		if game.world.water_depth(spot.x, spot.y) > 0.6:
			lake = Vector3(spot.x, game.world.height_at(spot.x, spot.y), spot.y)
			break
	check(not game.stations.problem_at(bed, lake).is_empty(), "not in the lake")
	var hut := await _raise_hut()
	check(not game.stations.problem_at(bed, hut.frame * Vector3(2.4, 0.05, 2.4)).is_empty(), "nor on a floor")


func test_a_garden_grows_the_same_near_far_and_through_a_save() -> void:
	var at := await _go_to_soft_ground()
	var one := _station("garden_bed", at + Vector3(0, 0, -2.0))
	one.state.garden.sow(CropDefinition.find(&"turnip"), _with_seeds())
	one.state.garden.moisture = 0.8
	equal(game.save_game(), "", "saved")
	# One long sleep.
	_pass_days(1.0)
	var growth := one.state.garden.growth
	var moisture := one.state.garden.moisture
	check(growth > 0.02, "it grew: %.2f" % growth)
	equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "opened")
	await end_game()
	await start_game()
	equal(game.stations.all().size(), 1, "the bed is still there")
	var again := game.stations.all()[0]
	equal(again.state.garden.crop.id, &"turnip", "with its turnips")
	# The same day bit by bit, from far away.
	player.place_at(player.global_position + Vector3(0, 60, 0), 0.0)
	var goal := game.world.clock.total_minutes + 1440.0
	while game.world.clock.total_minutes < goal - 0.01:
		game.world.clock.advance_minutes(minf(5.0, goal - game.world.clock.total_minutes))
		game.stations.advance()
	near(again.state.garden.growth, growth, "growth", 0.02)
	near(again.state.garden.moisture, moisture, "water", 0.05)


func _with_seeds() -> Inventory:
	var pack := Inventory.new(10)
	for crop in CropDefinition.all():
		pack.add(Session.catalogue.find(crop.seed_item), crop.seeds_needed)
	return pack


func test_grass_gives_way_and_comes_back() -> void:
	var at := await _go_to_soft_ground()
	var bed := _station("garden_bed", at + Vector3(0, 0, -2.0))
	var where := bed.global_position
	check(game.world.cover.covers(Vector2(where.x, where.z)), "no grass on the bed")
	player.place_at(where + Vector3(0, 0.05, 1.5), 0.0)
	check(game.stations.pack_up(bed, player), "given up")
	check(not game.world.cover.covers(Vector2(where.x, where.z)), "it may grow again")


func test_the_garden_screen_does_everything() -> void:
	var at := await _go_to_soft_ground()
	var bed := _station("garden_bed", at + Vector3(0, 0, -1.4))
	var panel: GardenPanel = ui._garden
	ui.use_station(bed)
	check(panel._no_seeds.visible, "says where seeds come from")
	_have(&"beans", 5)
	_have(&"bowl_of_water", 1)
	_have(&"compost", 1)
	(panel._seeds.get_child(0) as Button).pressed.emit()
	equal(bed.state.garden.crop.id, &"beans", "sown by a button")
	bed.state.garden.moisture = 0.1
	bed.state.garden.fertility = 0.3
	panel._water.pressed.emit()
	check(bed.state.garden.moisture > 0.4, "watered")
	panel._feed.pressed.emit()
	check(bed.state.garden.fertility > 0.4, "fed")
	equal(player.inventory.count_of(&"compost"), 0, "compost is used")
	check(panel.get_viewport().gui_get_focus_owner() != null and panel.is_ancestor_of(panel.get_viewport().gui_get_focus_owner()), "the keyboard still has a place")
	panel._clear.pressed.emit()
	check(bed.state.garden.is_empty(), "cleared")
	panel._remove.pressed.emit()
	equal(game.stations.all().size(), 0, "given up")
	ui.open(GameUI.Screen.NONE)
