extends BuildTest
## Walls on walls and walls on uneven floors: the place that is offered is the one a player means.

const AIMS: Array[float] = [0.4, 0.9, 1.4, 1.9, 2.3, 2.6, 3.0, 3.6, 4.4]


## Foundations at the given levels in a row, on open ground, with nothing on them yet.
func _row(levels: Array[int]) -> Building:
	var at := await _go_to_open_ground()
	var top := -INF
	for i in 49:
		top = maxf(top, game.world.height_at(at.x + (i % 7 - 3) * 1.2, at.z + (floorf(i / 7.0) - 3.0) * 1.2))
	var house := Building.new(Vector3(at.x - levels.size() * 1.2, top + 0.1, at.z - 1.2), 0.0)
	for x in levels.size():
		Huts.add(house, &"foundation", x, levels[x], 0)
	game.buildings.add(house)
	game.buildings.focus_on(at)
	if player.inventory.count_of(&"mallet") == 0:
		_have(&"mallet")
	check(player.builder.take_mallet(), "a mallet in the hand")
	player.builder.choose(game.buildings.find_part(&"wall"))
	return house


func _planned(house: Building, feet: Vector3, spot: Vector3) -> String:
	await _look_from(house.frame * feet, house.frame * spot)
	var plan := player.builder.plan
	return "%s %s" % [plan.placed.at, plan.problem] if plan != null else "nothing"


func test_a_wall_goes_on_top_wherever_one_looks_at_it() -> void:
	var house := await _row([0, 0])
	for edge: Vector4i in [Vector4i(0, 0, 0, 0), Vector4i(1, 0, 0, 0), Vector4i(0, 0, 0, 1)]:
		Huts.add(house, &"wall", edge.x, edge.y, edge.z, edge.w)
	house.changed.emit()
	await seconds(0.1)
	# Inside, close and far, and outside, close and far.
	for z: float in [0.7, 1.3, 2.1, -1.2, -2.6, -4.0]:
		var ground := game.world.height_at((house.frame * Vector3(1.2, 0.0, z)).x, (house.frame * Vector3(1.2, 0.0, z)).z) - house.frame.origin.y
		for aim in AIMS:
			equal(await _planned(house, Vector3(1.2, 0.05 if z > 0.0 else ground + 0.05, z), Vector3(1.2, aim, 0.0)), "(0, 2, 0, 0) ", "from %.1f m, looking at %.1f m" % [z, aim])


func test_a_third_storey_goes_on_from_outside() -> void:
	var house := await _row([0, 0])
	Huts.add(house, &"wall", 0, 0, 0, 0)
	Huts.add(house, &"wall", 0, 2, 0, 0)
	house.changed.emit()
	await seconds(0.1)
	for aim: float in [2.9, 3.6, 4.4, 5.2]:
		equal(await _planned(house, Vector3(1.2, -0.05, -3.6), Vector3(1.2, aim, 0.0)), "(0, 4, 0, 0) ", "looking at %.1f m" % aim)


func test_another_kind_of_wall_still_takes_the_place() -> void:
	var house := await _row([0])
	Huts.add(house, &"wall", 0, 0, 0, 0)
	house.changed.emit()
	player.builder.choose(game.buildings.find_part(&"window_wall"))
	equal(await _planned(house, Vector3(1.2, 0.05, 1.8), Vector3(1.2, 1.2, 0.0)), "(0, 0, 0, 0) ", "in its middle it is exchanged")
	equal(await _planned(house, Vector3(1.2, 0.05, 1.8), Vector3(1.2, 2.1, 0.0)), "(0, 2, 0, 0) ", "along its top one goes on")


func test_no_wall_is_offered_behind_a_ceiling_or_a_roof() -> void:
	var house := await _row([0])
	for edge: Vector4i in [Vector4i(0, 0, 0, 0), Vector4i(0, 0, 0, 1), Vector4i(1, 0, 0, 1)]:
		Huts.add(house, &"wall", edge.x, edge.y, edge.z, edge.w)
	Huts.add(house, &"floor", 0, 2, 0)
	house.changed.emit()
	await seconds(0.1)
	check(not (await _planned(house, Vector3(1.2, 0.05, 1.8), Vector3(1.2, 1.2, 0.0))).begins_with("(0, 2, 0, 0)"), "not above the ceiling")
	equal(await _planned(house, Vector3(1.2, -0.05, -3.0), Vector3(1.2, 1.2, 0.0)), "(0, 2, 0, 0) ", "but from outside, where one sees it")


func test_walls_stand_on_the_floor_and_do_not_sink_into_it() -> void:
	var house := await _row([0, 1])
	# On the higher foundation, looking at its edge towards the lower one: at its foot, and above.
	for aim: float in [0.7, 1.2, 2.0, 2.6, 3.2]:
		equal(await _planned(house, Vector3(4.0, 1.25, 1.2), Vector3(2.4, aim, 1.2)), "(1, 1, 0, 1) ", "looking at %.1f m" % aim)
	equal(await _planned(house, Vector3(4.0, 1.25, 1.2), Vector3(0.3, 0.0, 1.2)), "(0, 0, 0, 1) ", "a look past it, at the far edge of the lower floor, means that one")


func test_a_look_at_the_floor_means_the_edge_beside_it() -> void:
	var house := await _row([0])
	for x in range(-2, 3):
		for z in range(-2, 3):
			Huts.add(house, &"foundation", x, 0, z)
	house.changed.emit()
	await seconds(0.2)
	var feet := Vector2(0.3, 2.0)
	for x in range(-2, 4):
		for z in range(-2, 4):
			for side in 2:
				var edge := Vector4i(x, 0, z, side)
				var centre := BuildingGrid.edge_centre(edge)
				var flat := Vector2(centre.x, centre.z)
				var gap := flat.distance_to(feet)
				if gap < 1.0 or gap > 4.5 or BuildingGrid.cells_beside(edge).all(func(cell: Vector3i) -> bool: return house.floor_at(cell) == null):
					continue
				var spot := flat.move_toward(feet, 0.35)
				equal(await _planned(house, Vector3(feet.x, 0.05, feet.y), Vector3(spot.x, 0.0, spot.y)), "%s " % edge, "looking at the floor before it")


func test_a_sunken_wall_makes_way_for_one_on_the_floor() -> void:
	var house := await _row([0, 1])
	equal(Huts.add(house, &"wall", 1, 0, 0, 1), "", "a wall whose lower half is hidden")
	house.changed.emit()
	await seconds(0.1)
	for aim: float in [1.4, 1.9, 2.4, 3.0]:
		equal(await _planned(house, Vector3(4.0, 1.25, 1.2), Vector3(2.4, aim, 1.2)), "(1, 1, 0, 1) ", "looking at %.1f m" % aim)
	_have(&"boards", 4)
	_have(&"stick", 10)
	_have(&"cord", 4)
	var before := house.size()
	var boards := player.inventory.count_of(&"boards")
	check(player.builder.build(), "it begins")
	await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
	equal(house.size(), before, "one wall for the other")
	check(house.find(BuildingPart.Layer.EDGE, Vector4i(1, 0, 0, 1)) == null, "the sunken one is gone")
	check(house.find(BuildingPart.Layer.EDGE, Vector4i(1, 1, 0, 1)) != null, "the new one stands on the floor")
	equal(player.inventory.count_of(&"boards"), boards, "and its boards came back")


func test_what_rests_on_a_sunken_wall_is_not_torn_down() -> void:
	var house := await _row([0, 1])
	equal(Huts.add(house, &"wall", 1, 0, 0, 1), "", "a wall whose lower half is hidden")
	equal(Huts.add(house, &"wall", 1, 2, 0, 1), "", "and one on top")
	house.changed.emit()
	var wanted := PlacedPart.new(Huts.part(&"wall"), Vector4i(1, 1, 0, 1))
	check(house.problem_with(wanted) != "", "refused: %s" % house.problem_with(wanted))
