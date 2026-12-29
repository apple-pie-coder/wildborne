extends BuildTest
## Thatching a house the way a beginner does: stand somewhere inside, look up, click.


func test_a_small_house_is_thatched_from_where_one_stands() -> void:
	await _thatch(["#", "#"], Vector2(1.2, 2.4))
	await _thatch(["##", "##"], Vector2(2.4, 2.4))


func test_a_wide_house_is_thatched_from_the_middle() -> void:
	await _thatch(["###", "###", "###"], Vector2(3.6, 3.6))


func test_a_long_hall_is_thatched_walking_along() -> void:
	await _thatch(["####", "####", "####", "####", "####"], Vector2.INF)


func test_a_house_around_a_corner_is_thatched() -> void:
	await _thatch(["##..", "##..", "####", "####"], Vector2.INF)


func test_another_kind_of_roof_with_the_turn_button() -> void:
	await _thatch(["###", "###", "###"], Vector2(3.6, 3.6), 1)
	check(game.buildings.buildings[0].parts().any(func(one: PlacedPart) -> bool: return one.shape == 15), "with its top in the middle")


## Looks around from below and clicks whenever the plan fits, with keys and mouse as input.
func _thatch(rows: Array, stand: Vector2, turns: int = 0) -> void:
	for old: Building in game.buildings.buildings.duplicate():
		game.buildings._forget(old)
	var at := await _go_to_open_ground()
	var top := -INF
	for i in 81:
		top = maxf(top, game.world.height_at(at.x + (i % 9 - 4) * 1.2, at.z + (floorf(i / 9.0) - 4.0) * 1.2))
	var house := Building.new(Vector3(at.x - (rows[0] as String).length() * 1.2, top + 0.1, at.z - rows.size() * 1.2))
	var cells: Array[Vector2i] = []
	for z in rows.size():
		for x in (rows[z] as String).length():
			if rows[z][x] == "#":
				cells.append(Vector2i(x, z))
				Huts.add(house, &"foundation", x, 0, z)
	for cell in cells:
		for way in 4:
			if (cell + BuildingGrid.DIRECTIONS[way]) not in cells:
				var edge := BuildingGrid.edge(Vector3i(cell.x, 0, cell.y), way)
				Huts.add(house, &"wall", edge.x, edge.y, edge.z, edge.w)
	game.buildings.add(house)
	game.buildings.focus_on(at)
	if player.inventory.count_of(&"mallet") == 0:
		_have(&"mallet")
	check(player.builder.take_mallet(), "a mallet in the hand")
	player.builder.choose(game.buildings.find_part(&"roof"))
	var clicks := 0
	for round_ in 3:
		for cell in cells:
			var spot := Vector3((cell.x + 0.5) * BuildingGrid.CELL, 2.9, (cell.y + 0.5) * BuildingGrid.CELL)
			var feet := Vector3(stand.x, 0.05, stand.y) if stand.is_finite() else Vector3(spot.x, 0.05, spot.z + (0.8 if round_ % 2 == 0 else -0.8))
			player.survival.stamina = 100.0
			for id: StringName in [&"reed", &"stick", &"cord"]:
				if player.inventory.count_of(id) < 8:
					player.inventory.add(Session.catalogue.find(id), 12)
			await _look_from(house.frame * feet, house.frame * spot)
			if clicks == 0:
				for i in turns:
					player.input.turn_pressed = true
					await seconds(0.05)
			var plan := player.builder.plan
			if plan == null or not plan.problem.is_empty():
				continue
			player.input.use_held = true
			await seconds(0.05)
			player.input.use_held = false
			await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
			clicks += 1
		if RoofPlan.over(house, player.builder.chosen, Vector3i(cells[0].x, 2, cells[0].y), 0).open_pieces(house).is_empty():
			break
	var roof := RoofPlan.over(house, player.builder.chosen, Vector3i(cells[0].x, 2, cells[0].y), 0)
	equal(roof.cells.size(), cells.size(), "one roof for the whole house")
	equal(roof.open_pieces(house).size(), 0, "%s is whole after %d clicks" % [rows, clicks])
	equal(clicks, cells.size(), "and no click was wasted")
