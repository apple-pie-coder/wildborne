extends BuildTest
## Building, doors, chests and sleep in the running game.


func test_a_hut_is_built_by_hand_from_gathered_material() -> void:
	var at := await _go_to_open_ground()
	game.world.clock.day_length_minutes = 1.0
	# Boards come from logs, all in one go.
	for round_ in 2:
		_have(&"log", 8)
		equal(player.crafting.add(Session.recipes.find(&"boards"), 8, player.inventory), "", "boards from logs")
		check(await wait_until(func() -> bool: return player.crafting.jobs.is_empty(), 8.0), "done")
	equal(player.inventory.count_of(&"boards"), 48, "three from each log")
	game.world.clock.day_length_minutes = WorldClock.DAY_LENGTH_MINUTES
	await _hold_mallet()
	_have(&"log", 8)
	_have(&"stone", 16)
	_have(&"stick", 40)
	_have(&"reed", 24)
	_have(&"cord", 6)
	player.builder.choose(game.buildings.find_part(&"foundation"))
	await _look_from(at, at + Vector3(0.0, 0.0, -2.6))
	equal(player.builder.plan.problem, "", "a foundation fits here")
	check(player.builder.build(), "it begins")
	await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
	if game.buildings.buildings.is_empty():
		check(false, "the foundation stands")
		return
	var hut := game.buildings.buildings[0]
	var grid := func(x: float, y: float, z: float) -> Vector3: return hut.frame * Vector3(x, y, z)
	var inside: Vector3 = grid.call(1.2, 0.03, 1.2)
	for cell: Array in [[1, 0], [0, 1], [1, 1]]:
		await _build_at(&"foundation", inside, grid.call(cell[0] * 2.4 + 1.2, 0.0, cell[1] * 2.4 + 1.2), Vector4i(cell[0], 0, cell[1], 0))
	equal(hut.size(), 4, "four foundations")
	var middle: Vector3 = grid.call(2.4, 0.03, 2.4)
	for wall: Array in [[&"wall", 0, 0, 0], [&"wall", 1, 0, 0], [&"window_wall", 0, 0, 1], [&"wall", 0, 1, 1], [&"wall", 2, 0, 1], [&"wall", 2, 1, 1], [&"doorway", 0, 2, 0], [&"wall", 1, 2, 0], [&"door", 0, 2, 0]]:
		var edge := Vector4i(wall[1], 0, wall[2], wall[3])
		await _build_at(wall[0], middle, hut.frame * (BuildingGrid.edge_centre(edge) + Vector3.UP * 1.2), edge)
	equal(hut.size(), 13, "nine walls and a door")
	for roof: Array in [[0, 0], [1, 0], [0, 1], [1, 1]]:
		await _build_at(&"roof", middle, grid.call(roof[0] * 2.4 + 1.2, 3.0, roof[1] * 2.4 + 1.2), Vector4i(roof[0], 2, roof[1], 0))
	for gable: Array in [[0, 0], [0, 1], [2, 0], [2, 1]]:
		await _build_at(&"gable", middle, grid.call(gable[0] * 2.4, 2.9, gable[1] * 2.4 + 1.2), Vector4i(gable[0], 2, gable[1], 1))
	equal(hut.size(), 21, "a whole hut")
	for id: StringName in [&"log", &"stone", &"reed"]:
		equal(player.inventory.count_of(id), 0, "%s is used up exactly" % id)
	# 8 walls and doorways, a door, four gables.
	equal(player.inventory.count_of(&"boards"), 48 - 7 * 4 - 3 - 3 - 4 * 2, "boards add up")
	var room := game.buildings.room_at(middle)
	equal(room.cells.size(), 4, "one room")
	check(room.value() > 0.75, "a sound one: %.2f" % room.value())
	for roof in hut.parts().filter(func(one: PlacedPart) -> bool: return one.part.layer == BuildingPart.Layer.ROOF):
		equal(roof.turn, 2 if roof.at.z == 0 else 0, "every roof slopes outwards by itself")


func test_a_hut_with_a_fire_keeps_warm_through_a_cold_night() -> void:
	await _raise_hut()
	var middle := player.global_position
	game.world.clock.advance_minutes((21.0 - game.world.clock.hour()) * 60.0)
	game.stations.advance()
	game._feel_climate()
	var indoors := game.felt_c
	check(indoors > game.air_c + 4.0, "warmer inside: %.1f against %.1f" % [indoors, game.air_c])
	var fire := _station("campfire", middle + Vector3(2.6, 0, 2.6))
	fire.state.fuel_minutes = 700.0
	fire.state.light()
	game._feel_climate()
	check(game.felt_c > indoors + 7.0, "the fire warms the whole room: %.1f" % game.felt_c)
	player.survival.warmth = 60.0
	player.survival.rest = 20.0
	check(game.sleeper.begin(1.0), "asleep")
	check(await wait_until(func() -> bool: return not game.sleeper.is_asleep, 25.0), "awake again")
	check(game.world.clock.hour() > 6.0 and game.world.clock.hour() < 8.0, "in the morning at %.1f" % game.world.clock.hour())
	check(player.survival.warmth > 60.0, "warm: %.0f" % player.survival.warmth)
	check(player.survival.rest > 95.0, "rested: %.0f" % player.survival.rest)
	check(player.survival.hunger < 95.0 and player.survival.thirst < 90.0, "but hungry and thirsty")
	check(not player.is_asleep and Session.store.exists(1), "up again, and the night is saved")


func test_sleep_ends_when_something_is_wrong() -> void:
	player.survival.rest = 10.0
	player.survival.thirst = 14.0
	check(not game.sleeper.begin(1.0), "too thirsty")
	player.survival.thirst = 24.0
	check(game.sleeper.begin(1.0), "asleep")
	check(not game.is_safe_to_save(), "no saving in between")
	check(await wait_until(func() -> bool: return not game.sleeper.is_asleep, 20.0), "thirst wakes")
	check(player.survival.thirst > 5.0 and player.survival.health > 95.0, "in time")
	check(player.survival.rest < 95.0, "still tired")


func test_doors_open_close_and_block() -> void:
	var hut := await _raise_hut()
	player.camera_rig.yaw = PI
	player.input.move = Vector2(0, -1)
	await seconds(1.6)
	check((hut.frame.affine_inverse() * player.global_position).z < 4.7, "a closed door stops you")
	player.input.clear()
	check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.kind == ActionTarget.Kind.DOOR, 1.0), "the door is in reach")
	player.input.interact_held = true
	await seconds(0.3)
	player.input.interact_held = false
	var door := hut.find(BuildingPart.Layer.DOOR, Vector4i(0, 0, 2, 0))
	check(door.is_open, "open, and only once")
	player.input.move = Vector2(0, -1)
	await seconds(1.6)
	player.input.clear()
	var outside := hut.frame.affine_inverse() * player.global_position
	check(outside.z > 5.2, "out through the open door: %s" % outside)
	# And back in over the foundation, without a jump.
	player.camera_rig.yaw = 0.0
	player.input.move = Vector2(0, -1)
	await seconds(1.8)
	player.input.clear()
	check((hut.frame.affine_inverse() * player.global_position).z < 4.6 and player.global_position.y > hut.frame.origin.y - 0.1, "and up the step again: %s" % (hut.frame.affine_inverse() * player.global_position))


func test_stairs_are_walked_up_to_the_next_floor() -> void:
	var at := await _go_to_open_ground()
	var house := Building.new(at + Vector3(-3.6, 0.5, -1.2), 0.0)
	for x in 3:
		equal(Huts.add(house, &"foundation", x, 0, 0), "", "ground floor")
		equal(Huts.add(house, &"wall", x, 0, 0), "", "back wall")
	equal(Huts.add(house, &"wall", 3, 0, 0, 1), "", "side wall")
	equal(Huts.add(house, &"stairs", 0, 0, 0, 0, 3), "", "first flight")
	equal(Huts.add(house, &"stairs", 1, 1, 0, 0, 3), "", "second flight")
	equal(Huts.add(house, &"floor", 2, 2, 0), "", "upper floor")
	game.buildings.add(house)
	game.buildings.focus_on(at)
	player.place_at(house.frame * Vector3(0.3, 0.05, 1.2), 0.0)
	player.camera_rig.yaw = -PI * 0.5
	await seconds(0.3)
	player.input.move = Vector2(0, -1)
	await wait_until(func() -> bool: return (house.frame.affine_inverse() * player.global_position).x > 5.6, 6.0)
	player.input.clear()
	await seconds(0.3)
	var top := house.frame.affine_inverse() * player.global_position
	check(top.x > 5.2 and absf(top.y - 2.4) < 0.1, "up on the next floor: %s" % top)
	# What is gone already gives nothing back.
	var foundation := house.parts()[0]
	for part in house.parts():
		game.buildings.take_down(house, part)
	equal(game.buildings.buildings.size(), 0, "everything is down")
	equal(game.buildings.take_down(house, foundation).size(), 0, "and comes down only once")


func test_cancelling_costs_nothing_and_taking_down_pays_back() -> void:
	var at := await _go_to_open_ground()
	await _hold_mallet()
	_have(&"log", 2)
	_have(&"stone", 4)
	await _look_from(at, at + Vector3(0.0, 0.0, -2.6))
	check(player.builder.build(), "it begins")
	await seconds(0.1)
	player.actions.cancel()
	await seconds(1.0)
	equal(game.buildings.buildings.size(), 0, "nothing was built")
	equal(player.inventory.count_of(&"log"), 2, "nothing was paid")
	check(player.builder.build(), "again")
	await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
	equal(game.buildings.buildings.size(), 1, "it stands")
	equal(player.inventory.count_of(&"log"), 0, "paid")
	var building := game.buildings.buildings[0]
	# Something lies on it, and a chest stands on it.
	var top := building.frame * Vector3(1.2, 0.1, 1.2)
	var pickup := game.pickups.drop(ItemStack.new(Session.catalogue.find(&"stick"), 3), top)
	near(pickup.global_position.y, building.frame.origin.y, "things lie on the floor", 0.01)
	var chest := _station("chest", building.frame * Vector3(1.2, 0.0, 0.6))
	await _look_from(at, top)
	check(not player.builder.take_down(), "not with a chest on it")
	game.stations.remove(chest)
	await seconds(0.1)
	check(player.builder.take_down(), "now it comes down")
	await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
	equal(game.buildings.buildings.size(), 0, "gone")
	equal([player.inventory.count_of(&"log"), player.inventory.count_of(&"stone")], [2, 4], "everything comes back")
	near(pickup.global_position.y, game.world.height_at(pickup.global_position.x, pickup.global_position.z), "the sticks fell to the ground", 0.02)


func test_taking_down_asks_before_others_fall() -> void:
	var at := await _go_to_open_ground()
	await _hold_mallet()
	var building := Building.new(at + Vector3(-1.2, 0.4, -4.4), 0.0)
	for part: Array in [[&"foundation", 0, 0, 0, 0], [&"wall", 0, 0, 1, 0], [&"floor", 0, 2, 0, 0], [&"half_wall", 0, 2, 0, 1]]:
		equal(Huts.add(building, part[0], part[1], part[2], part[3], part[4]), "", "%s stands" % part[0])
	game.buildings.add(building)
	game.buildings.focus_on(at)
	await seconds(0.1)
	await _look_from(at, building.frame * Vector3(1.2, 1.0, 2.4))
	var wall := building.find(BuildingPart.Layer.EDGE, Vector4i(0, 0, 1, 0))
	equal(player.builder.aimed.get("placed"), wall, "looking at the wall")
	check(not player.builder.take_down(), "asks first")
	equal(player.builder.doomed.size(), 3, "and shows the wall, the floor and the railing")
	await seconds(PlayerBuilder.CONFIRM_SECONDS + 0.3)
	equal(player.builder.doomed.size(), 0, "forgotten after a while")
	check(not player.builder.take_down(), "asks again")
	equal(building.size(), 4, "nothing has happened yet")
	check(player.builder.take_down(), "the second time it does")
	await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
	equal(building.size(), 1, "exactly what was shown")
	equal(player.inventory.count_of(&"boards"), 4 + 3 + 2, "and every board is back")


func test_a_save_from_version_3_still_opens() -> void:
	await end_game()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.copy_absolute("res://tests/fixtures/version_3.save", Session.store.slot_path(1))
	equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "accepted")
	await start_game()
	check(player.global_position.distance_to(Vector3(-46.0, 9.694, -79.674)) < 0.4, "in the same place")
	for id: StringName in [&"worn_hatchet", &"stone_axe", &"bowl_of_water"]:
		equal(player.inventory.count_of(id), 1, "%s" % id)
	equal([player.inventory.count_of(&"stick"), player.inventory.count_of(&"stone")], [9, 7], "with the same things")
	equal(game.stations.all().size(), 1, "the fire")
	check(game.stations.all()[0].state.is_lit, "still burns")
	equal(game.buildings.buildings.size(), 0, "nothing was built yet")
	check(player.survival.rest > 99.0, "rested")
	equal(game.save_game(), "", "and it can be saved again")
	equal(Session.store.read(1).get("source"), "save", "as a good save")


func test_buildings_and_chests_survive_distance_and_saving() -> void:
	var hut := await _raise_hut()
	var chest := _station("chest", hut.frame * Vector3(3.6, 0.0, 0.6))
	chest.state.storage.add(Session.catalogue.find(&"reed"), 45)
	chest.state.storage.put(20, ItemStack.new(Session.catalogue.find(&"stone_axe"), 1, 33))
	check(not game.stations.pack_up(chest, player), "a full chest cannot be packed up")
	hut.toggle_door(hut.find(BuildingPart.Layer.DOOR, Vector4i(0, 0, 2, 0)), -1)
	var before := JSON.stringify(game.buildings.to_data())
	var kept := JSON.stringify(chest.state.to_data())
	var home := player.global_position
	player.place_at(home + Vector3(700, 60, 0), 0.0)
	game.buildings.focus_on(player.global_position)
	equal(game.buildings.view_of(hut), null, "not drawn from far away")
	player.place_at(home, 0.0)
	game.world.focus_on(home)
	game.buildings.focus_on(home)
	await wait_until(func() -> bool: return game.world.is_solid_at(home.x, home.z), 8.0)
	check(game.buildings.view_of(hut).is_solid(), "solid again")
	await seconds(0.3)
	near(player.global_position.y, hut.frame.origin.y, "and carries the player", 0.06)
	equal(JSON.stringify(game.buildings.to_data()), before, "nothing has changed")
	equal(game.save_game(), "", "saved")
	await end_game()
	equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "read")
	await start_game()
	equal(JSON.stringify(game.buildings.to_data()), before, "the same hut")
	equal(game.stations.all().size(), 1, "one chest")
	equal(JSON.stringify(game.stations.all()[0].state.to_data()), kept, "with the same things in it")
	near(player.global_position.y, game.buildings.buildings[0].frame.origin.y, "standing on the floor", 0.06)


func test_grass_and_plants_give_way_to_buildings() -> void:
	var fern := nearest(&"nettles")
	var at := fern.transform.origin
	check(game.world.harvestable_near(at, 1.0).has(fern), "nettles grow here")
	var building := Building.new(at + Vector3(-1.2, 0.3, -1.2))
	Huts.add(building, &"foundation", 0, 0, 0)
	game.buildings.add(building)
	check(not game.world.harvestable_near(at, 1.0).has(fern), "not under a floor")
	game.buildings.take_down(building, building.parts()[0])
	check(game.world.harvestable_near(at, 1.0).has(fern), "and there again afterwards")


func test_fires_and_furniture_find_their_place_in_a_room() -> void:
	var hut := await _raise_hut()
	var campfire := load("res://data/stations/campfire.tres") as StationDefinition
	var bed := load("res://data/stations/bed.tres") as StationDefinition
	equal(game.stations.problem_at(campfire, hut.frame * Vector3(2.4, 0.0, 2.4)), "", "a fire on the foundation")
	check(not game.stations.problem_at(bed, hut.frame * Vector3(0.2, 0.0, 1.2)).is_empty(), "no bed inside a wall")
	equal(game.stations.problem_at(bed, hut.frame * Vector3(0.85, 0.0, 1.4)), "", "but one beside it")
	Huts.add(hut, &"stairs", 1, 0, 1, 0, 0)
	hut.take(hut.roof_at(Vector3i(1, 2, 0)))
	Huts.add(hut, &"floor", 1, 2, 0)
	check(not game.stations.problem_at(campfire, hut.frame * Vector3(3.6, 2.4, 1.2)).is_empty(), "no fire on boards upstairs")
	equal(game.stations.problem_at(bed, hut.frame * Vector3(3.6, 2.4, 1.2)), "", "but a bed")
