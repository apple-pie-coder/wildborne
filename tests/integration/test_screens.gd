extends GameTest
## The screens and the debug console, used the way a player would.


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	var release := InputEventAction.new()
	release.action = action
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	await tree.process_frame


func test_backpack_opens_and_closes_without_stopping_the_world() -> void:
	var ui := game.get_node("GameUI") as GameUI
	await _press(&"inventory")
	equal(ui.screen, GameUI.Screen.INVENTORY, "the backpack is open")
	check(not tree.paused, "the world keeps going")
	check(not player.reads_devices, "keys no longer move the player")
	await _press(&"inventory")
	equal(ui.screen, GameUI.Screen.NONE, "the backpack is closed again")
	check(player.reads_devices, "keys move the player again")


func test_pause_stops_time_and_resumes() -> void:
	var ui := game.get_node("GameUI") as GameUI
	await _press(&"pause")
	equal(ui.screen, GameUI.Screen.PAUSE, "the pause menu is open")
	check(tree.paused, "the game is paused")
	var before := game.world.clock.total_minutes
	for i in 20:
		await tree.process_frame
	equal(game.world.clock.total_minutes, before, "no time went by")
	await _press(&"pause")
	check(not tree.paused, "the game runs again")
	for i in 5:
		await tree.process_frame
	check(game.world.clock.total_minutes > before, "time goes by again")


func _set_up(id: String) -> Station:
	return game.stations.place(load("res://data/stations/%s.tres" % id) as StationDefinition, player.actions.placement_spot(), 0.0)


func test_a_station_opens_what_it_is_for() -> void:
	var ui := game.get_node("GameUI") as GameUI
	for pair: Array in [["workbench", GameUI.Screen.CRAFTING], ["drying_rack", GameUI.Screen.CRAFTING], ["chest", GameUI.Screen.STORAGE], ["storage_basket", GameUI.Screen.STORAGE], ["bed", GameUI.Screen.RESTING], ["reed_mat", GameUI.Screen.RESTING]]:
		var station := _set_up(pair[0])
		player.actions.station_opened.emit(station)
		equal(ui.screen, pair[1], pair[0])
		ui.open(GameUI.Screen.NONE)
		check(game.stations.pack_up(station, player), "%s is packed up" % pair[0])
		equal(player.inventory.count_of(StringName(pair[0])), 1, "%s is back in the pack" % pair[0])
		await tree.process_frame


func test_things_move_between_pack_and_chest_without_loss() -> void:
	var ui := game.get_node("GameUI") as GameUI
	var chest := _set_up("storage_basket")
	player.inventory.add(Session.catalogue.find(&"stick"), 40)
	player.inventory.add(Session.catalogue.find(&"stone"), 30)
	ui.use_station(chest)
	var panel := ui._storage
	var sum := func(id: StringName) -> int: return player.inventory.count_of(id) + chest.state.storage.count_of(id)
	panel._send(3)
	equal(chest.state.storage.count_of(&"stick"), 30, "a double click sends a stack")
	panel._send(StoragePanel.CHEST, true)
	equal(chest.state.storage.count_of(&"stick"), 15, "a right click brings half back")
	panel._move(0, StoragePanel.CHEST)
	equal(chest.state.storage.stack_at(0).item.id, &"worn_hatchet", "things change places")
	equal(player.inventory.stack_at(0).item.id, &"stick", "in both directions")
	player.inventory.sort_from(0)
	panel._add_matching()
	panel._take_everything()
	check(chest.state.storage.is_empty(), "take all")
	equal([sum.call(&"stick"), sum.call(&"stone"), sum.call(&"worn_hatchet")], [40, 30, 1], "nothing lost, nothing doubled")
	ui.open(GameUI.Screen.NONE)


func test_the_build_menu_brings_out_the_mallet() -> void:
	var ui := game.get_node("GameUI") as GameUI
	await _press(&"build_menu")
	equal(ui.screen, GameUI.Screen.NONE, "nothing without a mallet")
	for i in 8:
		player.inventory.add(Session.catalogue.find(&"bandage"), Session.catalogue.find(&"bandage").max_stack)
	player.inventory.add(Session.catalogue.find(&"mallet"), 1)
	await _press(&"build_menu")
	equal(ui.screen, GameUI.Screen.BUILDING, "open")
	equal(player.held_stack().item.id, &"mallet", "in the hand")
	var door := game.buildings.find_part(&"door")
	ui._building._choose(door)
	equal(ui.screen, GameUI.Screen.NONE, "choosing closes it")
	equal(player.builder.chosen, door, "chosen")


func test_every_screen_opens_alone() -> void:
	var ui := game.get_node("GameUI") as GameUI
	var chest := _set_up("chest")
	for wanted: GameUI.Screen in [GameUI.Screen.SETTINGS, GameUI.Screen.SLOTS, GameUI.Screen.INVENTORY, GameUI.Screen.CONSOLE, GameUI.Screen.BUILDING, GameUI.Screen.STORAGE, GameUI.Screen.RESTING, GameUI.Screen.CRAFTING, GameUI.Screen.MAP, GameUI.Screen.PAUSE, GameUI.Screen.NONE]:
		ui._station = null if wanted == GameUI.Screen.CRAFTING else chest
		ui.open(wanted)
		await tree.process_frame
		var shown := 0
		for panel: Control in [ui._settings, ui._slots, ui._inventory, ui._console, ui._pause, ui._building, ui._storage, ui._rest, ui._crafting, ui._map]:
			shown += int(panel.is_visible_in_tree())
		equal(shown, 0 if wanted == GameUI.Screen.NONE else 1, "panels shown for screen %d" % wanted)


func test_debug_commands_change_the_game() -> void:
	var commands := DebugCommands.new(game)
	commands.run("time 18:30")
	equal(game.world.clock.clock_text(), "18:30", "the clock moved")
	commands.run("time 06:00")
	equal(game.world.clock.day(), 2, "an earlier hour means tomorrow")
	commands.run("empty")
	check(player.inventory.is_empty(), "the backpack was emptied")
	commands.run("give log 7")
	equal(player.inventory.count_of(&"log"), 7, "logs were given")
	var lying := game.pickups.near(player.global_position, 4.0).size()
	commands.run("spawn stone 3")
	equal(game.pickups.near(player.global_position, 4.0).size(), lying + 1, "stones lie in front of the player")
	commands.run("set hunger 40")
	check(absf(player.survival.hunger - 40.0) < 0.5, "hunger was set")
	commands.run("heal")
	equal(player.survival.hunger, 100.0, "the needs were filled")
	commands.run("go 60 -40")
	check(Vector2(player.global_position.x - 60.0, player.global_position.z + 40.0).length() < 1.0, "the player was moved")


func test_debug_commands_refuse_nonsense() -> void:
	var commands := DebugCommands.new(game)
	var minutes := game.world.clock.total_minutes
	for line: String in ["", "dance", "time", "time soon", "time 25:00", "give", "give moon 3", "set hunger", "set luck 5", "go", "go north", "hurt", "hurt -5", "find", "find dragon", "day_length 0", "spawn"]:
		check(not commands.run(line).is_empty(), "'%s' is answered" % line)
	check(game.world.clock.total_minutes - minutes < 1.0, "the clock was left alone")
	equal(player.survival.health, 100.0, "nobody was hurt")


func test_every_screen_fits_the_window_at_every_interface_size() -> void:
	var ui := game.get_node("GameUI") as GameUI
	var window := tree.root
	var usual := window.size
	for id: StringName in [&"firewood", &"cord", &"stone_flake", &"stick", &"log", &"stone", &"plant_fibre"]:
		player.inventory.add(Session.catalogue.find(id), 20)
	for i in CraftingQueue.JOB_LIMIT:
		player.crafting.add(Session.recipes.find(&"cord"), 1, player.inventory)
	var chest := _set_up("chest")
	var snare := _set_up("snare")
	for i in 20:
		game.atlas.markers.add(Vector2(i * 30.0, 0.0), "A place with a rather long name")
	for size: Vector2i in [Vector2i(1600, 900), Vector2i(1280, 800), Vector2i(2400, 1080), Vector2i(1024, 768)]:
		for factor: float in [0.8, 1.0, 1.4]:
			window.size = size
			window.content_scale_factor = factor
			for wanted: GameUI.Screen in [GameUI.Screen.INVENTORY, GameUI.Screen.CRAFTING, GameUI.Screen.PAUSE, GameUI.Screen.SETTINGS, GameUI.Screen.SLOTS, GameUI.Screen.BUILDING, GameUI.Screen.STORAGE, GameUI.Screen.RESTING, GameUI.Screen.TRAP, GameUI.Screen.MAP]:
				ui._station = null if wanted == GameUI.Screen.CRAFTING else (snare if wanted == GameUI.Screen.TRAP else chest)
				ui.open(wanted)
				for i in 2:
					await tree.process_frame
				var panel: Control = {GameUI.Screen.INVENTORY: ui._inventory, GameUI.Screen.CRAFTING: ui._crafting, GameUI.Screen.BUILDING: ui._building, GameUI.Screen.STORAGE: ui._storage}.get(wanted, null)
				panel = panel.get_child(0) as Control if panel != null else {GameUI.Screen.PAUSE: ui._pause, GameUI.Screen.SETTINGS: ui._settings, GameUI.Screen.SLOTS: ui._slots, GameUI.Screen.RESTING: ui._rest, GameUI.Screen.TRAP: ui._trap, GameUI.Screen.MAP: ui._map}[wanted] as Control
				var whole := ui._root.get_global_rect()
				if wanted == GameUI.Screen.MAP:
					for state in 2:
						ui._map.choose(game.atlas.markers.all[0] if state == 1 else null)
						for i in 3:
							await tree.process_frame
						var sheet := ui._map._frame.get_global_rect()
						var side := ui._map._side.get_global_rect()
						check(whole.encloses(sheet) and whole.encloses(side) and not sheet.intersects(side), "map at %s, size %.1f: %s and %s inside %s" % [size, factor, sheet, side, whole])
						check(sheet.size.x > 300.0 and sheet.size.y > 160.0, "there is room for the map: %s" % sheet)
					continue
				var taken := panel.get_global_rect()
				check(whole.encloses(taken), "screen %d at %s, size %.1f: %s inside %s" % [wanted, size, factor, taken, whole])
	ui.open(GameUI.Screen.NONE)
	window.content_scale_factor = 1.0
	window.size = usual
