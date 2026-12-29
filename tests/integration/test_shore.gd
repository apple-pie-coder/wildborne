extends BuildTest
## Gathering in the water, the bucket, and building a jetty.

var said: Array[String] = []


func before_each() -> void:
	await super()
	said.clear()
	player.actions.notified.connect(func(text: String) -> void: said.append(text))


func _slot(id: StringName) -> int:
	for slot in player.inventory.size():
		if player.inventory.stack_at(slot) != null and player.inventory.stack_at(slot).item.id == id:
			return slot
	return Inventory.NO_SLOT


## Along the shore of the lake until one of them is loaded.
func _find(kind: StringName) -> PlacedResource:
	await _go_to_the_lake()
	var lake := game.world.sampler.lake_centre
	var from := Vector2(player.global_position.x, player.global_position.z) - lake
	for i in 24:
		var way := from.rotated(i * TAU / 24.0).normalized()
		var out := 4.0
		while out < 400.0 and game.world.water_depth(lake.x + way.x * out, lake.y + way.y * out) > 0.4:
			out += 1.0
		var at := lake + way * out
		player.place_at(Vector3(at.x, game.world.height_at(at.x, at.y) + 0.05, at.y), 0.0)
		game.world.focus_on(player.global_position)
		await wait_until(game.world.is_settled, 6.0)
		var found := nearest(kind)
		if found != null and found.transform.origin.distance_to(player.global_position) < 50.0:
			return found
	return null


func test_mussels_are_gathered_standing_in_the_water() -> void:
	var bed := await _find(&"mussel_bed")
	if bed == null:
		check(false, "there are mussels in the lake")
		return
	var at := bed.transform.origin
	player.place_at(at + Vector3(0.0, 0.1, 1.1), 0.0)
	look_at_point(at)
	await seconds(0.6)
	check(player.global_position.y < game.world.water_level_at(at.x, at.z), "in the water")
	equal(player.mode, PlayerMovement.Mode.GROUND, "but standing")
	check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.resource == bed, 3.0), "the mussels are in reach")
	check(await interact_until(func() -> bool: return player.inventory.count_of(&"mussels") >= 3, 12.0), "gathered")
	check(game.world.is_harvested(bed), "and the bed is bare for some days")


func test_a_bucket_waters_eight_times_and_fills_at_the_lake() -> void:
	await _go_to_the_lake()
	_have(&"bucket")
	player.select_slot(_slot(&"bucket"))
	player.survival.thirst = 100.0
	check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.fills != null, 4.0), "offers to fill it")
	check(await interact_until(func() -> bool: return player.inventory.count_of(&"bucket_raw") == 1, 5.0), "filled")
	equal(player.inventory.stack_at(_slot(&"bucket_raw")).durability, 8, "eight bowls of it")
	var at := await _go_to_open_ground()
	var bed := _station("garden_bed", at + Vector3(1.5, 0.0, 0.0))
	var times := 0
	for i in 20:
		bed.state.garden.moisture = 0.1
		if player.actions.water(bed) != "":
			break
		times += 1
	equal(times, 8, "eight times")
	equal([player.inventory.count_of(&"bucket"), player.inventory.count_of(&"bucket_raw")], [1, 0], "and the bucket is still there")
	check("bucket" in player.actions.water(bed), "says what is missing")
	# A filter takes it all, and gives clean water back.
	player.inventory.add(Session.catalogue.find(&"bucket_raw"), 1)
	var filter := _station("sand_filter", at + Vector3(-1.5, 0.0, 0.0))
	player.select_slot(_slot(&"bucket_raw"))
	look_at_point(filter.focus_point())
	check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.station == filter, 3.0), "the filter is in reach")
	equal(player.actions.target.verb, "Pour water into", "and wants it")
	equal(player.actions.pour_into(filter), "", "poured in")
	check(filter.state.raw_water > 3.0, "all that fits: %.1f" % filter.state.raw_water)
	equal(player.inventory.count_of(&"bucket_raw") + player.inventory.count_of(&"bucket"), 2, "no bucket is lost")


func test_a_jetty_grows_from_the_shore() -> void:
	await _go_to_the_lake()
	await _hold_mallet()
	_have(&"log", 10)
	_have(&"boards", 20)
	_have(&"cord", 10)
	await wait_until(game.world.is_settled, 6.0)
	# What lies on the shore has to be picked up first.
	for lying in game.world.solid_resources_near(player.global_position, 9.0):
		game.world.mark_harvested(lying)
	var part := game.buildings.find_part(&"jetty")
	player.builder.choose(part)
	await seconds(0.3)
	var pieces := 0
	var out := (Vector3(game.world.sampler.lake_centre.x, player.global_position.y, game.world.sampler.lake_centre.y) - player.global_position).normalized()
	for i in 5:
		player.builder.choose(part)
		await seconds(0.25)
		var plan := player.builder.plan
		if plan == null or not plan.problem.is_empty():
			check(false, "piece %d: %s" % [i, plan.problem if plan != null else "no plan"])
			break
		check(player.builder.build(), "piece %d begins" % i)
		await wait_until(func() -> bool: return not player.actions.is_busy(), 4.0)
		await seconds(0.2)
		pieces += 1
		player.place_at(plan.place() * Vector3(0.0, 0.05, 0.0), player.camera_rig.yaw)
		await seconds(0.2)
	equal(game.buildings.buildings.size(), 1, "one jetty")
	if game.buildings.buildings.is_empty():
		return
	equal(game.buildings.buildings[0].size(), pieces, "of so many pieces")
	equal(player.inventory.count_of(&"boards"), 0, "paid for")
	await seconds(0.5)
	check(player.is_on_floor(), "one stands on it")
	var at := player.global_position
	check(game.world.water_depth(at.x, at.z) > 0.8, "over deep water: %.2f m" % game.world.water_depth(at.x, at.z))
	near(at.y, game.world.water_level_at(at.x, at.z) + BuildPlanner.OVER_WATER, "above the water", 0.12)
	equal(player.mode, PlayerMovement.Mode.GROUND, "dry feet")
	player.camera_rig.pitch = -0.3
	look_at_point(at - out * 3.0)
	await seconds(0.4)
	check(player.actions.target == null or player.actions.target.kind != ActionTarget.Kind.WATER, "nothing to drink through the boards")
	check(game.ground_problem() == "", "one can lie down there: %s" % game.ground_problem())
	# Back to the shore on foot, without a jump.
	player.camera_rig.yaw = atan2(out.x, out.z)
	player.input.move = Vector2(0.0, -1.0)
	var lowest := INF
	for i in 40:
		await seconds(0.1)
		lowest = minf(lowest, player.global_position.y - game.world.water_level_at(player.global_position.x, player.global_position.z))
	player.input.move = Vector2.ZERO
	check(game.world.water_depth(player.global_position.x, player.global_position.z) < 0.05, "back on land")
	check(lowest > -0.15, "and never in the water: %.2f" % lowest)


func test_jetties_only_go_over_water() -> void:
	var at := await _go_to_open_ground()
	await _hold_mallet()
	_have(&"log", 4)
	_have(&"boards", 8)
	_have(&"cord", 4)
	player.builder.choose(game.buildings.find_part(&"jetty"))
	player.camera_rig.pitch = -0.5
	await seconds(0.4)
	check(player.builder.plan != null and "edge of the water" in player.builder.plan.problem, "not on a meadow: %s" % (player.builder.plan.problem if player.builder.plan != null else "no plan"))
	check(not player.builder.build(), "nothing is built")
	# And the usual foundation still does not go into the lake.
	await _go_to_the_lake()
	var lake := game.world.sampler.lake_centre
	var way := (Vector3(lake.x, 0, lake.y) - player.global_position * Vector3(1, 0, 1)).normalized()
	player.place_at(player.global_position + way * 2.0, player.camera_rig.yaw)
	player.builder.choose(game.buildings.find_part(&"foundation"))
	await seconds(0.4)
	check(player.builder.plan == null or not player.builder.plan.problem.is_empty(), "no floor in the water")
	check(at.y > 0.0, "above the sea")


func test_a_jetty_carries_a_house_and_outlives_a_save() -> void:
	await _go_to_the_lake()
	var lake := game.world.sampler.lake_centre
	var way := (Vector3(lake.x, 0, lake.y) - player.global_position * Vector3(1, 0, 1)).normalized()
	var at := player.global_position + way * 7.0
	at.y = game.world.water_level_at(at.x, at.z) + BuildPlanner.OVER_WATER
	var jetty := Building.new(at, 0.0)
	for x in 2:
		for z in 2:
			equal(Huts.add(jetty, &"jetty", x, 0, z), "", "a piece")
	equal(Huts.add(jetty, &"wall", 0, 0, 0, 0), "", "carries a wall")
	equal(Huts.add(jetty, &"wall", 0, 0, 0, 1), "", "and another")
	equal(Huts.add(jetty, &"fence", 1, 0, 2, 0), "", "and a railing")
	game.buildings.add(jetty)
	game.buildings.focus_on(at)
	player.place_at(jetty.frame * Vector3(3.6, 0.05, 3.6), 0.0)
	await seconds(0.4)
	equal(game.save_game(), "", "saved")
	await end_game()
	Session.adopt(1, Session.store.read(1)["payload"])
	await start_game()
	equal(game.buildings.buildings.size(), 1, "still there")
	equal(game.buildings.buildings[0].size(), 7, "with everything on it")
	await seconds(0.4)
	check(player.is_on_floor() and player.mode == PlayerMovement.Mode.GROUND, "and the player on it")


func test_out_of_the_water_onto_a_jetty() -> void:
	await _go_to_the_lake()
	var lake := game.world.sampler.lake_centre
	var way := (Vector3(lake.x, 0, lake.y) - player.global_position * Vector3(1, 0, 1)).normalized()
	var at := player.global_position + way * 11.0
	at.y = game.world.water_level_at(at.x, at.z) + BuildPlanner.OVER_WATER
	var jetty := Building.new(at, 0.0)
	Huts.add(jetty, &"jetty", 0, 0, 0)
	game.buildings.add(jetty)
	game.buildings.focus_on(at)
	player.place_at(jetty.frame * Vector3(1.2, -1.8, 3.2), 0.0)
	await seconds(1.5)
	equal(player.mode, PlayerMovement.Mode.SWIMMING, "swims beside it")
	look_at_point(jetty.frame * Vector3(1.2, 0.0, 1.2))
	check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.kind == ActionTarget.Kind.LEDGE, 3.0), "an edge to hold on to")
	equal([player.actions.target.verb, player.actions.target.title], ["Climb out", "Jetty"], "says so")
	player.input.interact_held = true
	await seconds(0.1)
	player.input.interact_held = false
	check(await wait_until(func() -> bool: return player.ledge == null and player.mode == PlayerMovement.Mode.GROUND, 3.0), "climbs out")
	await seconds(0.5)
	check(player.is_on_floor(), "stands")
	near(player.global_position.y, at.y, "on the boards", 0.08)
