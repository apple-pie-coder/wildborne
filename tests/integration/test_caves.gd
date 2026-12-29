extends GameTest
## Walking into the hill without a loading screen.


func _first(kind: StringName) -> Place:
	for place in game.world.places.places:
		if place.definition.id == kind:
			return place
	return null


## Before the mouth, looking in.
func _go_to(place: Place, ahead: float = 6.0) -> void:
	var at := place.frame * Vector3(0.0, 0.0, ahead)
	at.y = game.world.height_at(at.x, at.z) + 0.05
	game._set_the_stage(at)
	player.place_at(at, place.yaw())
	player.camera_rig.yaw = place.yaw()
	await seconds(0.3)


## Squares one could stand in, from the mouth to a spot. The middle of the passage is
## preferred, because that is where people walk.
func _path(cave: CaveShape, to: Vector2) -> Array[Vector3]:
	var field := AStar2D.new()
	@warning_ignore("integer_division")
	var rows := cave.floors.size() / cave.columns
	for i in cave.floors.size():
		if cave.roofs[i] - cave.floors[i] > 1.75:
			var at := cave.corner + Vector2(i % cave.columns, i / cave.columns) * cave.step
			var walls := 0
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var next := cave.index_at(at.x + dx * cave.step, at.y + dz * cave.step)
					walls += int(next < 0 or cave.roofs[next] - cave.floors[next] < 1.75)
			field.add_point(i, at, 1.0 + walls * 1.5)
	for i in field.get_point_ids():
		for step: int in [1, cave.columns, cave.columns + 1, cave.columns - 1]:
			if field.has_point(i + step) and absf(cave.floors[i] - cave.floors[i + step]) < 0.6:
				field.connect_points(i, i + step)
	var path: Array[Vector3] = []
	for point in field.get_point_path(field.get_closest_point(Vector2(0.0, 1.0)), field.get_closest_point(to)):
		path.append(Vector3(point.x, cave.floor_at(point.x, point.y), point.y))
	return path


## Walks along points of a place. Returns how far from the last one it ended.
func _walk(place: Place, path: Array[Vector3]) -> float:
	var next := 0
	var stuck := 0
	while next < path.size() and stuck < 90:
		var aim := place.frame * path[next] - player.global_position
		if Vector2(aim.x, aim.z).length() < 0.45:
			next += 1
			stuck = 0
			continue
		player.camera_rig.yaw = atan2(-aim.x, -aim.z)
		player.input.move = Vector2(0.0, -1.0)
		stuck += 1
		await tree.physics_frame
	player.input.move = Vector2.ZERO
	var gap := place.frame * path[-1] - player.global_position
	return Vector2(gap.x, gap.z).length()


func _walk_everywhere(kind: StringName) -> void:
	var place := _first(kind)
	check(place != null, "%s exists" % kind)
	if place == null:
		return
	var cave := place.definition.cave
	for what: StringName in cave.spots:
		for spot: Vector4 in cave.spots[what]:
			await _go_to(place)
			var path := _path(cave, Vector2(spot.x, spot.z))
			check(not path.is_empty(), "%s: there is a way to its %s" % [kind, what])
			if path.is_empty():
				continue
			var gap := await _walk(place, path)
			var at := player.global_position
			var local := place.to_local * at
			# Ore and chests are solid. One stops before them, close enough to reach.
			check(gap < (1.6 if place.definition.finds.any(func(find: PlaceFind) -> bool: return find.spot == what) else 0.8), "%s: walked to its %s, stopped %.1f m before at %s" % [kind, what, gap, local.snapped(Vector3.ONE * 0.1)])
			check(game.world.is_underground(at) and at.y < game.world.height_at(at.x, at.z) - 1.0, "%s: that is under the hill" % kind)
			check(absf(at.y - game.world.ground_under(at)) < 0.4, "%s: the floor is where the plan says, %.2f and %.2f" % [kind, at.y, game.world.ground_under(at)])
	# And out again.
	var back := _path(cave, Vector2(cave.spots.values()[-1][-1].x, cave.spots.values()[-1][-1].z))
	back.reverse()
	back.append(Vector3(0.0, 0.0, 6.0))
	var left := await _walk(place, back)
	check(left < 0.8 and not game.world.is_underground(player.global_position), "%s: and out again" % kind)


func test_hollow_and_dripstone() -> void:
	await _walk_everywhere(&"cave_den")
	await _walk_everywhere(&"cave_hall")


func test_forked_and_painted() -> void:
	await _walk_everywhere(&"cave_fork")
	await _walk_everywhere(&"cave_painted")


func test_mine() -> void:
	await _walk_everywhere(&"mine")
