extends GameTest


func test_a_saved_game_comes_back_exactly() -> void:
	var fir := nearest(&"fir")
	var other := nearest(&"alder")
	game.world.mark_harvested(fir)
	game.world.changes.progress[other.id] = 2.0
	player.inventory.add(Session.catalogue.find(&"stone"), 13)
	player.inventory.wear(0, 7)
	player.actions.drop_slot(1, 2)
	player.survival.hunger = 61.5
	player.select_slot(3)
	player.camera_rig.yaw = 1.25
	game.world.clock.advance_minutes(777.0)
	var before := _state()
	equal(game.save_game(), "", "saved")
	await end_game()

	var found := Session.store.read(1)
	equal(found["source"], "save", "main file used")
	equal(Session.adopt(1, found["payload"]), "", "accepted")
	await start_game()
	var after := _state()
	for key: String in before:
		if before[key] is float:
			near(after[key], before[key], key, 1.0)
		elif before[key] is Vector3:
			check((before[key] as Vector3).distance_to(after[key]) < 0.3, "%s: %s became %s" % [key, before[key], after[key]])
		else:
			equal(after[key], before[key], key)
	check(game.world.is_harvested(nearest_by_id(fir.id)), "the tree is still gone")
	equal(game.world.changes.progress.get(other.id), 2.0, "the notch is still there")
	equal(game.pickups.to_data().size(), 1, "the dropped item still lies there")


func test_the_length_of_the_seasons_is_kept() -> void:
	await end_game()
	Session.season_days = 5
	await start_game()
	equal(game.world.clock.season_days, 5, "short seasons were chosen")
	game.world.clock.advance_minutes(5.0 * WorldClock.MINUTES_PER_DAY)
	var season := game.world.clock.season()
	equal(game.save_game(), "", "saved")
	await end_game()
	Session.season_days = Calendar.USUAL_SEASON_DAYS
	equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "accepted")
	await start_game()
	equal([game.world.clock.season_days, game.world.clock.season()], [5, season], "and they are short after loading")


func test_a_damaged_save_uses_the_backup() -> void:
	player.inventory.add(Session.catalogue.find(&"stone"), 1)
	game.save_game()
	player.inventory.add(Session.catalogue.find(&"stone"), 1)
	game.save_game()
	await end_game()
	var file := FileAccess.open(Session.store.slot_path(1), FileAccess.WRITE)
	file.store_string("cut off in the midd")
	file.close()
	var found := Session.store.read(1)
	equal(found["source"], "backup 1", "source")
	Session.adopt(1, found["payload"])
	await start_game()
	equal(player.inventory.count_of(&"stone"), 1, "one save earlier")


func test_saves_with_missing_parts_still_open() -> void:
	equal(Session.adopt(1, {"world": {"seed": "55", "generator": 2}}), "", "a seed is enough")
	await end_game()
	await start_game()
	check(not player.survival.is_dead and game.world.sampler.world_seed == 55, "playable")
	check(not Session.adopt(1, {"player": {}}).is_empty(), "without a world it is refused")


func test_autosave_waits_for_a_safe_moment() -> void:
	game._autosave_wait = 0.1
	var lake := game.world.sampler.lake_centre
	player.place_at(Vector3(lake.x, game.world.water_level_at(lake.x, lake.y) - 1.0, lake.y), 0.0)
	await seconds(1.0)
	check(not Session.store.exists(1), "not while swimming")
	player.place_at(game.world.sampler.spawn_point + Vector3.UP * 0.1, 0.0)
	await seconds(1.0)
	check(Session.store.exists(1), "saved once ashore")


func test_menus_pause_and_continue() -> void:
	var ui := game.get_node("GameUI") as GameUI
	ui.open(GameUI.Screen.PAUSE)
	var minutes := game.world.clock.total_minutes
	for i in 30:
		await tree.process_frame
	equal(game.world.clock.total_minutes, minutes, "time stands still")
	ui.open(GameUI.Screen.INVENTORY)
	check(not tree.paused, "the world goes on while looking in the pack")
	ui.open(GameUI.Screen.NONE)
	for i in 5:
		await tree.process_frame
	check(game.world.clock.total_minutes > minutes, "time runs again")
	player.reads_devices = false


func nearest_by_id(id: StringName) -> PlacedResource:
	for resource in game.world.all_resources():
		if resource.id == id:
			return resource
	return null


func _state() -> Dictionary:
	return {
		"position": player.global_position, "day": game.world.clock.day(), "minutes": game.world.clock.total_minutes,
		"items": JSON.stringify(player.inventory.to_data()), "slot": player.held_slot,
		"hunger": player.survival.hunger, "yaw": player.camera_rig.yaw, "name": Session.world_name,
	}


func test_closing_the_window_saves() -> void:
	await start_game()
	await seconds(0.3)
	player.survival.hunger = 41.0
	check(not Session.store.exists(1), "nothing is saved yet")
	game.get_node("GameUI").notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(Session.store.exists(1), "closing the window saves")
	near(Session.store.read(1)["payload"]["player"]["needs"]["hunger"], 41.0, "as things were", 0.5)
	# The rest of the way out, without really going.
	var farewell := Farewell.new()
	tree.root.add_child(farewell)
	var took := await farewell.finish_work()
	check(took >= Farewell.LAST_ONES and took < Farewell.LONGEST_WAIT, "what waits is finished, in %d ms" % took)
	farewell.queue_free()
	tree.paused = false
	tree.root.disable_3d = false
	AudioServer.set_bus_mute(0, false)
