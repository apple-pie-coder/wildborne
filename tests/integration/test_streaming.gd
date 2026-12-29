extends GameTest
## The world comes and goes around the player and remembers what was changed.


func test_the_world_follows_the_player() -> void:
	var start := game.world.loaded_chunks().size()
	check(start > 20, "%d chunks at the start" % start)
	var at := player.global_position
	var most := 0
	for step in 120:
		at.x += 6.0
		game.world.focus_on(at, true)
		await tree.process_frame
		OS.delay_msec(4)
		most = maxi(most, game.world.loaded_chunks().size())
	game.world.focus_on(at)
	check(game.world.is_solid_at(at.x, at.z), "solid ground 700 m away")
	check(not game.world.is_solid_at(at.x - 720.0, at.z), "the start is no longer solid")
	check(game.world.terrain_chunk_at(at.x - 720.0, at.z) == null, "and no longer loaded")
	var room := int(PI * pow(game.world.view_distance * TileStreamer.LINGER + 80.0, 2.0) / 4096.0)
	check(most < room, "chunks do not pile up (%d, room for %d)" % [most, room])
	equal(game.world.all_resources().size() > 0, true, "life around the new place")


func test_changes_survive_unloading_and_grow_back_unseen() -> void:
	var fir := nearest(&"fir")
	var bush := nearest(&"berry_bush")
	game.world.mark_harvested(fir)
	game.world.mark_harvested(bush)
	var home := player.global_position
	await _travel(home + Vector3(1500, 0, 0))
	check(_loaded(fir.id) == null, "unloaded")
	await _travel(home)
	check(_loaded(fir.id) != null, "loaded again")
	check(game.world.is_harvested(_loaded(fir.id)), "the fir is still felled")
	await _travel(home + Vector3(1500, 0, 0))
	game.world.clock.advance_minutes(bush.definition.regrow_days * 1.1 * WorldClock.MINUTES_PER_DAY)
	await _travel(home)
	check(not game.world.is_harvested(_loaded(bush.id)), "the bush grew back while nobody looked")


func test_every_biome_can_be_visited() -> void:
	var commands := CheatCommands.new(game)
	for biome in (game.world.sampler as IslandSampler).biomes:
		check(commands.run("find %s" % biome.id).begins_with("You are at"), "found %s" % biome.id)
		check(await wait_until(func() -> bool: return player.is_on_floor(), 4.0), "%s has ground to stand on" % biome.id)
		check(biome.display_name in commands.run("info"), "it is %s" % biome.display_name)


func test_entering_a_region_is_announced_once() -> void:
	var titles: Array[String] = []
	game.region_entered.connect(func(title: String) -> void: titles.append(title))
	CheatCommands.new(game).run("find snow")
	await wait_until(func() -> bool: return not titles.is_empty(), 5.0)
	await seconds(3.0)
	equal(titles.size(), 1, "one message")


func test_a_save_from_version_1_still_opens() -> void:
	await end_game()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.copy_absolute("res://tests/fixtures/version_1.save", Session.store.slot_path(1))
	var found := Session.store.read(1)
	check(found.has("payload"), "readable: %s" % found.get("error", ""))
	equal(Session.adopt(1, found["payload"]), "", "accepted")
	equal(Session.generator, ValleySampler.VERSION, "the old generator")
	await start_game()
	equal(Session.world_name, "Old Valley", "its name")
	check(game.world.sampler is ValleySampler, "the old valley")
	near(Vector2(player.global_position.x, player.global_position.z).distance_to(Vector2(24.45, -21.19)), 0.0, "where the player stood", 0.5)
	for id: StringName in [&"fir:-38:-40", &"berry_bush:-4:-16"]:
		await wait_until(func() -> bool: return _loaded(id) != null, 12.0)
		check(_loaded(id) != null and game.world.is_harvested(_loaded(id)), "%s is still gone" % id)
	near(game.world.changes.progress.get(&"alder:1:1", 0.0), 2.0, "work already done on a tree")
	equal(game.save_game(), "", "it can be saved")
	equal(int(Session.store.read(1)["payload"]["world"]["generator"]), ValleySampler.VERSION, "and stays an old valley")


func _travel(to: Vector3) -> void:
	player.place_at(Vector3(to.x, game.world.sampler.height(to.x, to.z) + 0.1, to.z), 0.0)
	game.world.focus_on(player.global_position)
	await wait_until(func() -> bool: return game.world.terrain_chunk_at(to.x, to.z) != null, 2.0)


func _loaded(id: StringName) -> PlacedResource:
	for resource in game.world.all_resources():
		if resource.id == id:
			return resource
	return null
