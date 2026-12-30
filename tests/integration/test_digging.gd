extends BuildTest
## Levelling the ground with a spade in the running game.


func _take_spade() -> void:
	_have(&"spade")
	player.held_slot = player.actions.take_in_hand(player.inventory.find_tool(&"spade"))
	await seconds(0.2)


## Digs at a spot until nothing is left to do there. Returns the number of strokes.
func _dig_at(spot: Vector3, most: int = 30) -> int:
	var strokes := 0
	while strokes < most:
		await _aim(spot)
		player.survival.stamina = player.survival.rules.max_stamina if "max_stamina" in player.survival.rules else 100.0
		if not player.digger.dig(false):
			break
		await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
		game.world.finish_digging()
		strokes += 1
	return strokes


func _aim(spot: Vector3) -> void:
	spot.y = game.world.height_at(spot.x, spot.z)
	for i in 3:
		var away := spot - (player.global_position + Vector3.UP * 1.55 + Basis(Vector3.UP, player.camera_rig.yaw).x * player.camera_rig.shoulder)
		player.camera_rig.yaw = atan2(-away.x, -away.z)
		player.camera_rig.pitch = atan2(away.y, Vector2(away.x, away.z).length())
		await tree.process_frame
	await tree.physics_frame


## A place in the hillside with a flat floor, by hand. Returns its middle.
func _terrace(down: Vector3) -> Vector3:
	var top := player.global_position
	for i in 12:
		var out := Vector3(sin(i * TAU / 6.0), 0.0, cos(i * TAU / 6.0)) * (1.2 if i < 6 else 2.6)
		await _dig_at(top + out, 12)
		player.place_at(Vector3(top.x, game.world.height_at(top.x, top.z) + 0.02, top.z), 0.0)
		await seconds(0.05)
	check(down.length() > 0.9, "on a slope")
	return top


func test_a_slope_becomes_a_terrace_for_a_house() -> void:
	var down := await _go_to_a_slope(2.4)
	await _take_spade()
	check(player.digger.is_active(), "a spade in the hand")
	var top := player.global_position
	var before := game.world.height_at(top.x + down.x * 3.0, top.z + down.z * 3.0)
	var wear := player.held_stack().durability
	await _terrace(down)
	var level := player.digger.level
	near(level, top.y, "to the height of the first stroke", 0.15)
	for i in 16:
		var spot := top + Vector3(sin(i * TAU / 8.0), 0.0, cos(i * TAU / 8.0)) * (1.0 if i < 8 else 2.2)
		near(game.world.height_at(spot.x, spot.z), level, "level %d" % i, 0.12)
	check(game.world.height_at(top.x + down.x * 3.0, top.z + down.z * 3.0) > before + 0.4, "the low side was filled up")
	check(player.held_stack().durability < wear, "the spade wears")
	# What is seen, what is walked on and what others are told are the same.
	var space := player.get_world_3d().direct_space_state
	for i in 24:
		var at := top + Vector3(sin(i * 1.7), 0.0, cos(i * 1.7)) * (i * 0.25)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 6.0, at - Vector3.UP * 8.0, GameLayers.TERRAIN))
		check(not hit.is_empty(), "ground everywhere")
		if not hit.is_empty():
			near((hit["position"] as Vector3).y, game.world.height_at(at.x, at.z), "solid where it is seen", 0.15)
	var bare := game.world.surface_at(top.x + 1.0, top.z)
	equal(bare, TerrainSampler.Surface.FOREST, "soil underfoot")
	# Banks can still be walked.
	for point in Vector2i(8, 8).x * 2:
		var x := roundi(top.x) - 8 + point
		for z in range(roundi(top.z) - 8, roundi(top.z) + 8):
			if is_nan(game.world.earth.height_of(Vector2i(x, z))):
				continue
			for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
				var rise := absf(game.world.height_at(x, z) - game.world.height_at(x + step.x, z + step.y))
				var natural := absf(game.world.sampler.height(x, z) - game.world.sampler.height(x + step.x, z + step.y))
				check(rise <= maxf(Levelling.STEEPEST, natural) + 0.16, "bank at %d %d: %.2f" % [x, z, rise])
	await _hold_mallet()
	Session.cheats.switch(&"freebuild", true)
	player.builder.choose(game.buildings.find_part(&"foundation"))
	await _look_from(top + Vector3(0.0, 0.05, 1.4), top + Vector3(0.0, 0.0, -0.6))
	equal(player.builder.plan.problem, "", "now a foundation fits")


func test_what_stands_there_stays_as_it_is() -> void:
	var at := await _go_to_open_ground()
	await _take_spade()
	var wish := func(spot: Vector3, level: float) -> Levelling: return Levelling.plan(game.world, game.buildings, game.stations, spot, level)
	var here: Levelling = wish.call(at, at.y - 1.0)
	equal(here.problem, "", "open ground can be dug")
	check(here.points.size() >= 12, "%d points move" % here.points.size())
	for point in here.points:
		check(absf(here.points[point] - here.now[point]) <= Levelling.PER_STROKE + 0.001, "a little with every stroke")
		check(absf(here.goals[point] - here.now[point]) <= 1.01, "never past the wish")
	var flat: Dictionary[Vector2i, float] = {}
	for z in range(-6, 7):
		for x in range(-6, 7):
			flat[Vector2i(roundi(at.x) + x, roundi(at.z) + z)] = at.y
	game.world.dig(flat)
	game.world.finish_digging()
	check((wish.call(at, at.y) as Levelling).problem.begins_with("This ground is level"), "nothing left to do")
	_station("chest", at + Vector3(0.0, 0.0, -1.0))
	var beside: Levelling = wish.call(at + Vector3(0.0, 0.0, -1.0), at.y - 1.0)
	check(not beside.points.has(Vector2i(roundi(at.x), roundi(at.z - 1.0))), "a chest keeps its ground")
	# A house.
	var house := Building.new(at + Vector3(4.0, 0.3, 0.0), 0.3)
	Huts.add(house, &"foundation", 0, 0, 0)
	Huts.add(house, &"platform", 1, 0, 0)
	Huts.add(house, &"fence", 0, 0, 3)
	game.buildings.add(house)
	game.buildings.focus_on(at)
	await seconds(0.1)
	var middle := house.frame * Vector3(1.2, 0.0, 1.2)
	var under: Levelling = wish.call(middle, at.y - 1.0)
	check(not under.goals.has(under.centre), "a foundation keeps the ground under it")
	middle = house.frame * Vector3(3.8, 0.0, 1.2)
	under = wish.call(middle, at.y + 2.0)
	for point in under.goals:
		var local := house.frame.affine_inverse() * Vector3(point.x, 0.0, point.y)
		if local.x > 2.5 and local.x < 4.7 and local.z > 0.1 and local.z < 2.3:
			check(under.goals[point] <= house.frame.origin.y - Levelling.UNDER_DECK + 0.001, "soil stays below the deck of a platform")
	# Trees.
	var tree_ := nearest(&"spruce") if nearest(&"spruce") != null else nearest(&"pine")
	if tree_ != null:
		var foot := tree_.transform.origin
		var plan: Levelling = wish.call(foot, foot.y - 1.0)
		check(not plan.goals.has(plan.centre) or tree_.definition.collider_radius * tree_.scale + 0.45 < foot.distance_to(Vector3(plan.centre.x, foot.y, plan.centre.y)), "no tree loses its ground")
	# Water.
	await _go_to_the_lake()
	var lake := game.world.sampler.lake_centre
	var way := (Vector3(lake.x, 0.0, lake.y) - player.global_position * Vector3(1, 0, 1)).normalized()
	var wet: Levelling = wish.call(player.global_position + way * 3.0, player.global_position.y + 1.0)
	check(wet.points.is_empty(), "nobody fills up a lake")
	check(not wet.problem.is_empty(), "and is told why: %s" % wet.problem)
	var shore: Levelling = wish.call(player.global_position - way * 3.0, player.global_position.y - 3.0)
	for point in shore.goals:
		check(shore.goals[point] >= game.world.water_level_at(point.x, point.y) + Levelling.OVER_WATER - 0.001 or shore.goals[point] == shore.now[point], "nor digs below the water")


func test_plants_and_things_move_with_the_ground() -> void:
	var at := await _go_to_open_ground()
	var plant: PlacedResource
	for resource in game.world.all_resources():
		var gap := resource.transform.origin.distance_to(at)
		if not resource.definition.has_collider() and not resource.definition.is_under_water() and gap < 40.0 and game.world.water_depth(resource.transform.origin.x, resource.transform.origin.z) <= 0.0 \
				and game.world.solid_resources_near(resource.transform.origin, 4.0).is_empty() and (plant == null or gap < plant.transform.origin.distance_to(at)):
			plant = resource
	check(plant != null, "something grows here")
	if plant == null:
		return
	var foot := plant.transform.origin
	game.pickups.drop(ItemStack.new(Session.catalogue.find(&"stone"), 1), foot + Vector3(0.3, 0.0, 0.0))
	var stone: ItemPickup = game.pickups.near(foot, 1.0)[0]
	var before := stone.global_position.y
	var heights: Dictionary[Vector2i, float] = {}
	for z in range(-3, 4):
		for x in range(-3, 4):
			var point := Vector2i(roundi(foot.x) + x, roundi(foot.z) + z)
			heights[point] = game.world.height_at(point.x, point.y) + 0.8
	game.world.dig(heights)
	game.world.finish_digging()
	near(plant.transform.origin.y, foot.y + 0.8, "the plant is on top", 0.05)
	near(stone.global_position.y, before + 0.8, "and so is the stone", 0.06)
	near(game.world.sample_at(foot.x, foot.z).x, game.world.height_at(foot.x, foot.z), "animals are told the same", 0.05)
	# Far away and back again.
	var kept := plant.transform.origin.y
	player.place_at(Vector3(foot.x + 700.0, 200.0, foot.z), 0.0)
	game.world.focus_on(player.global_position)
	await seconds(0.3)
	check(game.world.terrain_chunk_at(foot.x, foot.z) == null, "nothing is loaded there any more")
	player.place_at(foot + Vector3.UP * 2.0, 0.0)
	game.world.focus_on(player.global_position)
	near(game.world.height_at(foot.x, foot.z), kept, "the ground is as it was left", 0.05)
	for resource in game.world.all_resources():
		if resource.id == plant.id:
			near(resource.transform.origin.y, kept, "with its plants on it", 0.01)
	equal(game.save_game(), "", "saved")
	await end_game()
	equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "read")
	await start_game()
	near(game.world.height_at(foot.x, foot.z), kept, "and after loading", 0.05)
	check(player.global_position.y > game.world.height_at(player.global_position.x, player.global_position.z) - 0.1, "nobody is buried")


func test_the_height_is_kept_until_it_is_asked_for_again() -> void:
	var down := await _go_to_a_slope(2.4)
	await _take_spade()
	var top := player.global_position
	await _aim(top + down * 2.0)
	player.digger.look()
	check(not player.digger.has_level, "nothing is fixed before the first stroke")
	equal(DigCard.height_text(player.digger), "To the height you stand at", "says the card")
	player.input.use_held = true
	await seconds(4.0)
	player.input.use_held = false
	await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
	game.world.finish_digging()
	check(player.digger.has_level, "fixed with the first stroke")
	var level := player.digger.level
	check(game.world.earth.size() > 8, "held down it goes on digging: %d points" % game.world.earth.size())
	var lower := top + down * 6.0
	player.place_at(Vector3(lower.x, game.world.height_at(lower.x, lower.z) + 0.05, lower.z), 0.0)
	await seconds(0.3)
	near(player.digger.level, level, "still the same further down")
	check("above where you stand" in DigCard.height_text(player.digger), "the card says so: %s" % DigCard.height_text(player.digger))
	player.input.turn_pressed = true
	await seconds(0.2)
	near(player.digger.level, player.global_position.y, "now the height down here", 0.12)
	# On a floor it is the ground that the next floor needs.
	var deck := Building.new(player.global_position + Vector3(0.0, 0.8, 0.0), 0.0)
	Huts.add(deck, &"platform", 0, 0, 0)
	game.buildings.add(deck)
	game.buildings.focus_on(player.global_position)
	player.place_at(deck.frame * Vector3(1.2, 0.05, 1.2), 0.0)
	await seconds(0.3)
	near(player.digger.level, deck.frame.origin.y - PlayerDigger.UNDER_FLOOR, "a little below the floor", 0.02)


func test_carcasses_and_tracks_on_dug_ground() -> void:
	var down := await _go_to_a_slope(2.4)
	var spot := player.global_position + down * 2.4
	var deer := game.wildlife.summon(&"deer", spot).members[0]
	deer.global_position = Vector3(spot.x, game.world.height_at(spot.x, spot.z), spot.z)
	deer.hurt(5000.0, player.global_position, true)
	check(deer.is_dead(), "a deer lies there")
	await seconds(0.5)
	var lying := deer.global_position
	var trails := game.wildlife.trails
	trails.add(0, Vector3(lying.x, lying.y, lying.z), 0.0, 0.3)
	trails.add(0, Vector3(lying.x, lying.y, lying.z) - down * 9.0, 0.0, 0.3)
	check(trails.near(lying, 1.0) > 0, "with a track beside it")
	await _take_spade()
	var before := game.world.height_at(lying.x, lying.z)
	check(await _dig_at(lying, 10) > 0, "it can be dug: %s" % player.digger.plan.problem)
	await seconds(0.6)
	check(game.world.height_at(lying.x, lying.z) > before + 0.3, "the ground rose")
	near(deer.global_position.y, game.world.height_at(deer.global_position.x, deer.global_position.z), "the deer lies on top", 0.06)
	equal(trails.near(lying, 1.0), 0, "the track is gone")
	check(trails.near(lying - down * 9.0, 1.0) > 0, "the one further away is not")


func test_nobody_digs_through_their_own_floor() -> void:
	var at := await _go_to_open_ground()
	var deck := Building.new(at + Vector3.UP * 0.5, 0.0)
	equal(Huts.add(deck, &"platform", 0, 0, 0), "", "a platform")
	game.buildings.add(deck)
	await _take_spade()
	player.place_at(deck.frame * Vector3(1.2, 0.05, 1.2), 0.0)
	await seconds(0.3)
	player.camera_rig.pitch = -1.3
	await seconds(0.3)
	player.digger.look()
	equal(player.digger.plan.problem, "There is a floor in the way", "not through the boards")
	check(not player.digger.dig(false), "and no stroke is made")
	player.camera_rig.pitch = -0.4
	await seconds(0.3)
	player.digger.look()
	check(player.digger.plan.problem != "There is a floor in the way", "over the edge it is about the ground")


func test_stairs_are_neither_buried_nor_left_hanging() -> void:
	var at := await _go_to_open_ground()
	var level := game.world.height_at(at.x, at.z)
	var house := Building.new(Vector3(at.x, level + 1.25, at.z), 0.0)
	equal(Huts.add(house, &"platform", 0, 0, 0), "", "a platform")
	equal(Huts.add(house, &"stairs", 0, -1, -1, 0, 2), "", "stairs down from it")
	game.buildings.add(house)
	await seconds(0.3)
	var stairs: PlacedPart = house.parts().filter(func(placed: PlacedPart) -> bool: return placed.part.id == &"stairs")[0]
	var middle := house.frame * BuildingGrid.cell_centre(stairs.cell())
	for wish: float in [2.0, -2.0]:
		for i in 14:
			for out: Vector3 in [Vector3.ZERO, Vector3(1.6, 0, 0), Vector3(-1.6, 0, 0), Vector3(0, 0, 1.6), Vector3(0, 0, -1.6)]:
				var stroke := Levelling.plan(game.world, game.buildings, game.stations, middle + out, level + wish)
				if not stroke.points.is_empty():
					game.world.dig(stroke.points)
		game.world.finish_digging()
		var ground := game.world.height_at(middle.x, middle.z)
		check(ground < middle.y + 0.2, "not buried when the ground should be %.0f m up: %.2f above the foot" % [wish, ground - middle.y])
		check(ground > middle.y - 0.45, "nor hanging: %.2f" % (ground - middle.y))
	check(game.world.height_at(middle.x - 4.0, middle.z) < level - 0.3 or game.world.height_at(middle.x + 4.0, middle.z) < level - 0.3 or game.world.earth.to_data().size() > 0, "but the ground around was dug")
