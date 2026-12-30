extends BuildTest
## Building on uneven ground in the running game: platforms, long stairs, houses in line and
## bridges.


func _stock() -> void:
	for id: StringName in [&"log", &"boards", &"cord", &"stone"]:
		CheatCommands.new(game).run("give %s 40" % id)
	Session.cheats.switch(&"freebuild", true)


func _press_turn() -> void:
	player.input.turn_pressed = true
	await seconds(0.1)


func test_a_house_grows_out_over_a_slope_and_stairs_lead_down() -> void:
	var down := await _go_to_a_slope(3.4)
	var top := player.global_position
	await _hold_mallet()
	_stock()
	player.builder.choose(game.buildings.find_part(&"platform"))
	await _look_from(top, top + down * 1.6)
	equal(player.builder.plan.problem, "", "a platform begins at the top")
	check(player.builder.build(), "it is built")
	await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
	var house := game.buildings.buildings[0]
	# Straight downhill on its own grid.
	var way := 0
	for turn in 4:
		var ahead := house.frame.basis * Vector3(BuildingGrid.DIRECTIONS[turn].x, 0.0, BuildingGrid.DIRECTIONS[turn].y)
		if ahead.dot(down) > 0.8:
			way = turn
	var cell := Vector3i.ZERO
	for i in 2:
		var stand := house.frame * (BuildingGrid.cell_centre(cell) + Vector3.UP * 0.05)
		var next := BuildingGrid.ahead(cell, way)
		await _build_at(&"platform", stand, house.frame * BuildingGrid.cell_centre(next), Vector4i(next.x, next.y, next.z, 0))
		cell = next
	equal(house.size(), 3, "three platforms, all at one height")
	var end := house.frame * BuildingGrid.cell_centre(cell)
	var gap := end.y - game.world.height_at(end.x, end.z)
	check(gap > 1.6, "the last one stands %.1f m above the ground" % gap)
	var stony := BuildPlan.new()
	stony.building = house
	stony.placed = PlacedPart.new(game.buildings.find_part(&"foundation"), Vector4i(BuildingGrid.ahead(cell, way).x, 0, BuildingGrid.ahead(cell, way).z, 0))
	check(not player.builder._planner._problem_in_world(stony, player.global_position).is_empty(), "a foundation could not go there")
	# One walks out onto it.
	var out := house.frame.basis * Vector3(BuildingGrid.DIRECTIONS[way].x, 0.0, BuildingGrid.DIRECTIONS[way].y)
	var yaw := atan2(-out.x, -out.z)
	player.place_at(house.frame * (BuildingGrid.cell_centre(Vector3i.ZERO) + Vector3.UP * 0.05), yaw)
	player.camera_rig.yaw = yaw
	player.input.move = Vector2(0, -1)
	await wait_until(func() -> bool: return Vector2(player.global_position.x - end.x, player.global_position.z - end.z).length() < 1.0, 6.0)
	player.input.move = Vector2.ZERO
	near(player.global_position.y, house.frame.origin.y, "level all the way", 0.1)
	# Stairs, flight by flight, until they reach the ground.
	var flight := BuildingGrid.ahead(cell, way, -1)
	var flights := 0
	while flights < 5:
		var middle := house.frame * (BuildingGrid.cell_centre(flight) + Vector3.UP * 0.6)
		var stand := end + Vector3.UP * 0.05 if flights == 0 else house.frame * (BuildingGrid.cell_centre(BuildingGrid.ahead(flight, way + 2, 1)) + Vector3.UP * 0.65)
		if not await _build_at(&"stairs", stand, middle, Vector4i(flight.x, flight.y, flight.z, 0)):
			break
		flights += 1
		equal(house.find(BuildingPart.Layer.STAIRS, Vector4i(flight.x, flight.y, flight.z, 0)).turn, posmod(way + 2, 4), "it rises towards the platform")
		var foot := house.frame * (BuildingGrid.cell_centre(flight) + Vector3(BuildingGrid.DIRECTIONS[way].x, 0.0, BuildingGrid.DIRECTIONS[way].y) * 1.2)
		if game.world.height_at(foot.x, foot.z) > foot.y - 0.1:
			break
		flight = BuildingGrid.ahead(flight, way, -1)
	check(flights >= 2, "%d flights" % flights)
	player.place_at(end + Vector3.UP * 0.05, yaw)
	player.camera_rig.yaw = yaw
	var health := player.survival.health
	player.input.move = Vector2(0, -1)
	await wait_until(func() -> bool: return player.global_position.y < end.y - flights * 1.2 + 0.5, 12.0)
	player.input.move = Vector2.ZERO
	await seconds(0.5)
	check(player.global_position.y < end.y - (flights - 1) * 1.2, "down the stairs on foot, %.1f m" % (end.y - player.global_position.y))
	check(player.survival.health > health - 0.5, "without a fall")


func test_posts_are_solid_and_fires_stay_off_the_boards() -> void:
	var down := await _go_to_a_slope(3.4)
	var building := Building.new(player.global_position + Vector3.UP * 0.4, player.facing())
	for z in 3:
		equal(Huts.add(building, &"platform", 0, 0, -z), "", "platform %d" % z)
	game.buildings.add(building)
	game.buildings.focus_on(player.global_position)
	await seconds(0.2)
	var corner := building.frame * Vector3(0.0, -1.2, -4.8)
	var side := building.frame.basis.x
	var space := player.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(corner - side * 1.0, corner + side * 1.0, GameLayers.SCENERY))
	check(not hit.is_empty(), "one bumps into a post")
	if not hit.is_empty():
		var found := game.buildings.part_hit(hit)
		check(found != null and found.placed.part.id == &"platform", "which belongs to its platform")
	building.take(building.floor_at(Vector3i(0, 0, -2)))
	await seconds(0.1)
	corner = building.frame * Vector3(0.0, -1.2, -7.2)
	check(space.intersect_ray(PhysicsRayQueryParameters3D.create(corner - side, corner + side, GameLayers.SCENERY)).is_empty(), "posts go with the platform")
	var deck := building.frame * (BuildingGrid.cell_centre(Vector3i(0, 0, -1)) + Vector3.UP * 0.02)
	var fire := load("res://data/stations/campfire.tres") as StationDefinition
	check("burn" in game.stations.problem_at(fire, deck, 0.0), "no open fire on it")
	var bed := load("res://data/stations/bed.tres") as StationDefinition
	equal(game.stations.problem_at(bed, deck, 0.0), "", "but a bed")
	check(down.length() > 0.9, "on a slope")


func test_a_floor_near_a_house_lies_in_line_until_it_is_turned() -> void:
	var at := await _go_to_open_ground()
	var building := Building.new(at + Vector3(0.0, 0.12, 0.0), 0.35)
	Huts.add(building, &"foundation", 0, 0, 0)
	game.buildings.add(building)
	game.buildings.focus_on(at)
	await _hold_mallet()
	_stock()
	player.builder.choose(game.buildings.find_part(&"foundation"))
	var away := building.frame * Vector3(1.2, 0.0, -9.6)
	var from := building.frame * Vector3(1.2, 0.0, -6.4)
	from.y = game.world.height_at(from.x, from.z) + 0.05
	away.y = game.world.height_at(away.x, away.z)
	await _look_from(from, away)
	var plan := player.builder.plan
	equal(plan.problem, "", "it fits")
	check(plan.way.begins_with("In line"), "the card says so: %s" % plan.way)
	var turn := (plan.building.frame if plan.building != null else plan.frame).basis.get_euler().y
	near(angle_difference(turn, 0.35), 0.0, "as straight as the house", 0.001)
	var gap := building.frame.affine_inverse() * plan.place().origin
	near(fposmod(gap.x + 0.001, 2.4), 1.201, "on the same lines", 0.01)
	near(fposmod(gap.z + 0.001, 2.4), 1.201, "both ways", 0.01)
	await _press_turn()
	plan = player.builder.plan
	check(plan.building == null and plan.way.is_empty(), "turned by hand it is on its own")
	player.builder.turns = 0
	# Far away from any house nothing changes.
	var far := building.frame * Vector3(1.2, 0.0, -22.0)
	far.y = game.world.height_at(far.x, far.z)
	await _look_from(far + Vector3(0, 0.05, 0), far + building.frame.basis.z * -3.0)
	equal(player.builder.plan.way, "", "nothing to be in line with")


func test_a_bridge_joins_two_houses_that_stand_askew() -> void:
	var at := await _go_to_open_ground()
	var one := Building.new(at + Vector3(0.0, 1.0, 0.0), 0.0)
	var other := Building.new(at + Vector3(0.6, 1.6, -9.0), 0.45)
	for house: Building in [one, other]:
		Huts.add(house, &"platform", 0, 0, 0)
		game.buildings.add(house)
	game.buildings.focus_on(at)
	await _hold_mallet()
	_stock()
	player.builder.choose(game.buildings.find_part(&"bridge"))
	var stand := one.frame * Vector3(1.2, 0.05, 1.0)
	var target := other.frame * Vector3(1.2, 0.0, 2.4)
	await _look_from(stand, target)
	var plan := player.builder.plan
	equal(plan.problem, "", "a bridge fits between them")
	if not plan.problem.is_empty():
		return
	near((plan.place() * Vector3(0, 0, -0.5)).distance_to(target), 0.0, "it ends at the edge of the other floor", 0.6)
	check(player.builder.build(), "it is built")
	await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
	equal(one.bridges().size(), 1, "it belongs to the first house")
	var way := (target - stand) * Vector3(1, 0, 1)
	player.place_at(stand, atan2(-way.x, -way.z))
	player.camera_rig.yaw = atan2(-way.x, -way.z)
	player.input.move = Vector2(0, -1)
	var lowest := [INF]
	var there := await wait_until(func() -> bool:
		lowest[0] = minf(lowest[0], player.global_position.y)
		return other.floor_below(other.frame.affine_inverse() * (player.global_position + Vector3.UP * 0.1)) != null, 8.0)
	player.input.move = Vector2.ZERO
	check(there, "one walks over to the other house")
	check(lowest[0] > at.y + 0.85, "without falling through: %.2f" % (lowest[0] - at.y))
	# The ropes hold whoever walks against them.
	var middle := plan.place() * Vector3(0.0, 0.1, 0.0)
	player.place_at(middle, atan2(-way.x, -way.z))
	player.camera_rig.yaw = atan2(-way.x, -way.z)
	player.input.move = Vector2(1, 0)
	await seconds(1.0)
	player.input.move = Vector2.ZERO
	check(player.global_position.y > at.y + 0.9, "nobody falls off its side")
	check("bridge" in game.stations.problem_at(load("res://data/stations/chest.tres") as StationDefinition, middle, 0.0), "no furniture on it")
	equal(game.buildings.part_below(middle).part.id, &"bridge", "feet are on a bridge")
	# It survives saving, and falls with the floor it hangs on.
	equal(game.save_game(), "", "saved")
	await end_game()
	equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "read")
	await start_game()
	equal(game.buildings.buildings.size(), 2, "both houses are there again")
	if game.buildings.buildings.is_empty():
		return
	var house := game.buildings.buildings[0]
	equal(house.bridges().size(), 1, "with the bridge")
	equal(game.buildings.take_down(house, house.floor_at(Vector3i.ZERO)).size(), 2, "it comes down with its floor")


func test_a_bridge_says_why_it_does_not_fit() -> void:
	var at := await _go_to_open_ground()
	await _hold_mallet()
	_stock()
	player.builder.choose(game.buildings.find_part(&"bridge"))
	await _look_from(at, at + Vector3(0, 0, -4))
	check("Stand on a floor" in player.builder.plan.problem, "from bare ground: %s" % player.builder.plan.problem)
	var house := Building.new(at + Vector3(0.0, 0.9, 0.0), 0.0)
	Huts.add(house, &"platform", 0, 0, 0)
	game.buildings.add(house)
	game.buildings.focus_on(at)
	var stand := house.frame * Vector3(1.2, 0.05, 1.2)
	var ahead := func(far: float) -> Vector3:
		var spot := house.frame * Vector3(1.2, 0.0, -far)
		return Vector3(spot.x, game.world.height_at(spot.x, spot.z), spot.z)
	await _look_from(stand, ahead.call(4.0))
	equal(player.builder.plan.problem, "", "down to the ground")
	await _look_from(stand, ahead.call(1.0))
	check("too close" in player.builder.plan.problem or "steep" in player.builder.plan.problem, "right at the edge: %s" % player.builder.plan.problem)
	await _look_from(stand, stand + Vector3(0, 3.0, -4.0))
	check("other side" in player.builder.plan.problem, "into the sky: %s" % player.builder.plan.problem)
	Huts.add(house, &"wall", 0, 0, 0)
	await _look_from(stand, ahead.call(4.0))
	check(not player.builder.plan.problem.is_empty(), "through a wall: %s" % player.builder.plan.problem)


func test_a_save_from_version_11_still_opens_and_can_be_dug_in() -> void:
	await end_game()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.copy_absolute("res://tests/fixtures/version_11.save", Session.store.slot_path(1))
	equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "accepted")
	await start_game()
	equal([game.buildings.buildings.size(), player.inventory.count_of(&"bucket"), player.inventory.count_of(&"log")], [1, 1, 3], "the same house and pack")
	near(player.survival.hunger, 61.0, "as hungry", 0.6)
	var house: Building = game.buildings.buildings[0]
	var stairs := house.parts().filter(func(placed: PlacedPart) -> bool: return placed.part.id == &"stairs")
	equal(stairs.size(), 1, "its stairs stay")
	equal(game.world.earth.to_data().size(), 0, "no ground was dug yet")
	player.inventory.add(Session.catalogue.find(&"spade"), 1)
	player.held_slot = player.actions.take_in_hand(player.inventory.find_tool(&"spade"))
	await seconds(0.3)
	check(player.digger.plan != null, "the spade shows its work")
	equal(game.save_game(), "", "and it can be saved again")
