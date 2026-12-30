extends BuildTest
## The islands off the coast, the ships at the bottom of the sea, and what older games find there.


func _place(kind: StringName) -> Place:
	for place in game.world.places.places:
		if place.definition.id == kind:
			return place
	check(false, "there is a %s" % kind)
	return null


## Under water beside a spot at the bottom of the sea.
func _dive_to(at: Vector3) -> void:
	player.diver.stop()
	var beside := at + Vector3(0.0, 0.0, 1.1)
	player.place_at(Vector3(beside.x, game.world.water_level_at(beside.x, beside.z) - 1.2, beside.z), 0.0)
	game.world.focus_on(player.global_position)
	game.places.focus_on(player.global_position)
	check(await wait_until(func() -> bool: return player.mode == PlayerMovement.Mode.SWIMMING, 3.0), "swims")
	await seconds(0.4)
	player.diver.dive()
	player.input.sinks = true
	await wait_until(func() -> bool: return player.global_position.y < at.y + 1.1, 14.0)
	check(player.global_position.y < at.y + 1.6, "down there after some seconds, %.1f m above it" % (player.global_position.y - at.y))
	player.input.sinks = false


func test_a_ship_at_the_bottom_of_the_sea() -> void:
	var ship := _place(&"sunken_ship")
	var finds := game.places.finds_at(ship)
	equal(finds.size(), 3, "two chests and a bottle")
	for placed in finds:
		await _dive_to(placed.transform.origin)
		check(game.places.discoveries.has_found(ship) or await wait_until(func() -> bool: return game.places.discoveries.has_found(ship), 3.0), "found")
		look_at_point(placed.transform.origin)
		player.camera_rig.pitch = -0.6
		check(await wait_until(func() -> bool: return player.actions.target != null and player.actions.target.find == placed, 3.0), "%s in reach, not %s" % [placed.find.title, player.actions.target.title if player.actions.target != null else "nothing"])
		var before := game.places.discoveries.read.size()
		check(await interact_until(func() -> bool: return not game.places.is_there(placed), 8.0), "%s taken" % placed.find.title)
		check(player.diver.breath > 0.3, "with breath to spare: %.2f" % player.diver.breath)
		if placed.find.kind == PlaceFind.Kind.PAGE:
			equal(game.places.discoveries.read.size(), before + 1, "a letter")
			player.reads_devices = false
			await seconds(0.3)
	check(player.inventory.count_of(&"copper") >= 8 or not game.pickups.all().is_empty(), "copper: %d" % player.inventory.count_of(&"copper"))
	check(game.places.discoveries.rumours.has(_place(&"castaway").id), "and it tells of the camp on the outer island")


func test_the_camp_on_the_outer_island() -> void:
	var camp := _place(&"castaway")
	player.place_at(camp.frame * Vector3(0.0, 0.3, 4.0), 0.0)
	game.world.focus_on(player.global_position)
	game.places.focus_on(player.global_position)
	await seconds(1.0)
	equal(player.mode, PlayerMovement.Mode.GROUND, "on dry land")
	check(await wait_until(func() -> bool: return game.places.discoveries.has_found(camp), 4.0), "found")
	var pages := game.places.finds_at(camp).filter(func(placed: PlacedFind) -> bool: return placed.find.kind == PlaceFind.Kind.PAGE)
	equal(pages.size(), 2, "two pages")
	for placed: PlacedFind in pages:
		check(game.places.read_page(placed) != null, "that can be read")
	equal(game.places.discoveries.read.filter(func(id: StringName) -> bool: return id.begins_with("castaway")).size(), 2, "both of his")
	var land := game.world.sampler
	var fresh := 0
	for i in 400:
		var at := camp.at() + Vector2.from_angle(i * 2.4) * sqrt(i) * 25.0
		if land.is_inside(at.x, at.y) and land.islet_at(at.x, at.y) == 0 and not land.is_salt_water(at.x, at.y) and land.sample(at.x, at.y).y > land.height(at.x, at.y):
			fresh += 1
	equal(fresh, 0, "and no fresh water anywhere")


func test_a_save_from_version_14_still_opens() -> void:
	await end_game()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.copy_absolute("res://tests/fixtures/version_14.save", Session.store.slot_path(1))
	var read := Session.store.read(1)
	equal(Session.adopt(1, read["payload"]), "", "accepted")
	await start_game()
	equal(game.livestock.own().size(), 1, "the goat")
	equal(player.inventory.count_of(&"bucket"), 1, "the bucket")
	equal(game.stations.all().size(), 2, "the fire and the raft")
	var raft := game.stations.rafts()[0]
	check(Raft._has_water(game.world, raft.global_transform), "the raft lay where an island is now, and floats beside it")
	check(raft.global_position.distance_to(Vector3(3200.0, 0.0, 3008.0)) < 900.0, "%.0f m away" % raft.global_position.distance_to(Vector3(3200.0, 0.0, 3008.0)))
	await seconds(0.6)
	check(raft.carries(player.global_position), "with the player on it: %s, raft %s" % [player.global_position, raft.global_position])
	check(game.world.ice.holes.is_empty(), "nobody had cut ice")
	for id: StringName in [&"cod", &"mackerel", &"flounder"]:
		check(game.wildlife.population.total(game.wildlife.habitat.index_of(id)) > 5.0, "%s swim there now" % id)
	equal(game.save_game(), "", "and saved again")


func test_a_ship_makes_room_for_what_was_there() -> void:
	var ship := _place(&"sunken_ship")
	var id := String(ship.id)
	var at := ship.at()
	equal(game.save_game(1), "", "saved")
	var payload: Dictionary = Session.store.read(1)["payload"]
	(payload["world"]["stations"] as Array).append({"kind": "raft", "at": [at.x, 0.0, at.y + 3.0], "turn": 0.0})
	payload["world"].erase("ice")
	await end_game()
	var older := SaveMigrator.new().migrate(payload, 14)
	Session.pending = older["payload"]
	await start_game()
	check(game.world.places.find(id) == null, "no ship under a raft that was there before")
	check((game.places.discoveries.to_data()["closed"] as Array).has(id), "and it stays away")
