class_name BuildTest
extends GameTest
## Base for tests that build houses the way a player does.


func _have(id: StringName, amount: int = 1) -> void:
	var item := Session.catalogue.find(id)
	var left := player.inventory.add(item, amount)
	equal(left, 0, "room for %d %s" % [amount, id])


func _hold_mallet() -> void:
	_have(&"mallet")
	check(player.builder.take_mallet(), "a mallet in the hand")
	await seconds(0.2)


## Clear, fairly level ground near the start.
func _go_to_open_ground() -> Vector3:
	var start := game.world.sampler.spawn_point
	# Whoever builds picks up the driftwood first.
	for lying in game.world.all_resources():
		if lying.definition.id == &"driftwood":
			game.world.mark_harvested(lying)
	for i in 400:
		var at := Vector2(start.x, start.z) + Vector2.from_angle(i * 2.4) * sqrt(i) * 3.0
		var level := game.world.height_at(at.x, at.y)
		var fits := game.world.solid_resources_near(Vector3(at.x, level, at.y), 9.0).is_empty()
		for k in 16:
			var side := at + Vector2.from_angle(k * TAU / 8.0) * (3.0 if k < 8 else 6.0)
			fits = fits and absf(game.world.height_at(side.x, side.y) - level) < 0.45 and game.world.water_depth(side.x, side.y) < 0.01
		if fits:
			player.place_at(Vector3(at.x, level + 0.05, at.y), 0.0)
			game.world.focus_on(player.global_position)
			await seconds(0.4)
			return player.global_position
	check(false, "there is open ground")
	return start


## The top of a slope where the ground falls by about as much within 7 m, looking down.
## Returns the way down. Trees and rocks are cleared away.
func _go_to_a_slope(drop: float) -> Vector3:
	var land := game.world.sampler
	var start := land.spawn_point
	for i in 9000:
		var at := Vector2(start.x, start.z) + Vector2.from_angle(i * 2.4) * sqrt(i) * 14.0
		var here := land.height(at.x, at.y)
		if game.world.water_depth(at.x, at.y) > 0.0 or game.world.water_level_at(at.x, at.y) > here - 1.0 or game.world.is_underground(Vector3(at.x, here, at.y)):
			continue
		var fall := land.normal(at.x, at.y)
		var way := Vector2(fall.x, fall.z).normalized()
		var heights := PackedFloat32Array()
		for k in 9:
			heights.append(land.height(at.x + way.x * k, at.y + way.y * k) - here)
		var is_dry := game.world.water_depth(at.x + way.x * 8.0, at.y + way.y * 8.0) <= 0.0
		if not is_dry or heights[1] < -0.6 or heights[7] > 0.4 - drop or heights[7] < -drop - 1.2 or heights[8] > heights[7]:
			continue
		if absf(land.height(at.x + way.y * 3.0, at.y - way.x * 3.0) - land.height(at.x - way.y * 3.0, at.y + way.x * 3.0)) > 1.6 or game.world.places.taken_by(at, 14.0) != null:
			continue
		player.place_at(Vector3(at.x, here + 0.1, at.y), atan2(-way.x, -way.y))
		game.world.focus_on(player.global_position)
		await wait_until(func() -> bool: return game.world.is_solid_at(at.x, at.y), 20.0)
		for thing in game.world.solid_resources_near(player.global_position, 22.0):
			game.world.mark_harvested(thing)
		player.place_at(Vector3(at.x, game.world.height_at(at.x, at.y) + 0.1, at.y), atan2(-way.x, -way.y))
		await seconds(0.3)
		return Vector3(way.x, 0.0, way.y)
	check(false, "there is a slope of %.1f m" % drop)
	return Vector3.FORWARD


## Puts up a finished hut around the player's place, without paying.
func _raise_hut(kind: String = "") -> Building:
	var at := await _go_to_open_ground()
	var top := -INF
	for i in 25:
		top = maxf(top, game.world.height_at(at.x + (i % 5 - 2) * 1.2, at.z + (floorf(i / 5.0) - 2.0) * 1.2))
	var building := Building.new(Vector3(at.x - 2.4, top + 0.1, at.z - 2.4), 0.0)
	equal(Huts.hut(building, kind), PackedStringArray(), "the hut stands")
	game.buildings.add(building)
	game.buildings.focus_on(at)
	player.place_at(building.frame * Vector3(1.2, 0.05, 1.2), 0.0)
	await seconds(0.3)
	return building


func _station(id: String, at: Vector3) -> Station:
	return game.stations.place(load("res://data/stations/%s.tres" % id) as StationDefinition, at, 0.0)


func _look_from(at: Vector3, to: Vector3) -> void:
	player.place_at(at, 0.0)
	await seconds(0.1)
	for i in 3:
		# The camera stands beside the head, so aiming takes a second look.
		var away := to - (player.global_position + Vector3.UP * 1.55 + Basis(Vector3.UP, player.camera_rig.yaw).x * player.camera_rig.shoulder)
		player.camera_rig.yaw = atan2(-away.x, -away.z)
		player.camera_rig.pitch = atan2(away.y, Vector2(away.x, away.z).length())
		await tree.process_frame
	await seconds(0.12)


## Aims at a spot from a place and builds there, the way a player does.
func _build_at(id: StringName, from: Vector3, spot: Vector3, wanted: Vector4i) -> bool:
	player.builder.choose(game.buildings.find_part(id))
	await _look_from(from, spot)
	var plan := player.builder.plan
	if plan == null or plan.problem != "" or plan.placed.at != wanted:
		var meant := BuildPlan.new()
		meant.building = game.buildings.buildings[0]
		meant.placed = PlacedPart.new(player.builder.chosen, wanted)
		check(false, "%s at %s, but planned %s: %s. There: %s / %s" % [id, wanted, plan.placed.at if plan != null else null, plan.problem if plan != null else "nothing",
			meant.building.problem_with(meant.placed), player.builder._planner._problem_in_world(meant, player.global_position)])
		return false
	var before := game.buildings.buildings.reduce(func(sum: int, one: Building) -> int: return sum + one.size(), 0) as int
	check(player.builder.build(), "%s begins" % id)
	await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
	return game.buildings.buildings.reduce(func(sum: int, one: Building) -> int: return sum + one.size(), 0) == before + 1


## To the edge of the lake at the start, looking at the water.
func _go_to_the_lake() -> void:
	CheatCommands.new(game).run("go start")
	var lake := game.world.sampler.lake_centre
	var spot := Vector2(player.global_position.x, player.global_position.z)
	var way := (lake - spot).normalized()
	while game.world.water_depth(spot.x + way.x, spot.y + way.y) < 0.1:
		spot += way * 0.5
	player.place_at(Vector3(spot.x, game.world.height_at(spot.x, spot.y) + 0.05, spot.y), 0.0)
	look_at_point(Vector3(lake.x, player.global_position.y, lake.y))
	game.world.focus_on(player.global_position)
