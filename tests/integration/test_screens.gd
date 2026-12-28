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


func test_every_screen_opens_alone() -> void:
	var ui := game.get_node("GameUI") as GameUI
	for wanted: GameUI.Screen in [GameUI.Screen.SETTINGS, GameUI.Screen.SLOTS, GameUI.Screen.INVENTORY, GameUI.Screen.CONSOLE, GameUI.Screen.PAUSE, GameUI.Screen.NONE]:
		ui.open(wanted)
		await tree.process_frame
		var shown := 0
		for panel: Control in [ui._settings, ui._slots, ui._inventory, ui._console, ui._pause]:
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
	for size: Vector2i in [Vector2i(1600, 900), Vector2i(1280, 800), Vector2i(2400, 1080), Vector2i(1024, 768)]:
		for factor: float in [0.8, 1.0, 1.4]:
			window.size = size
			window.content_scale_factor = factor
			for wanted: GameUI.Screen in [GameUI.Screen.INVENTORY, GameUI.Screen.CRAFTING, GameUI.Screen.PAUSE, GameUI.Screen.SETTINGS, GameUI.Screen.SLOTS]:
				ui.open(wanted)
				for i in 3:
					await tree.process_frame
				var panel: Control = {GameUI.Screen.INVENTORY: ui._inventory, GameUI.Screen.CRAFTING: ui._crafting}.get(wanted, null)
				panel = panel.get_child(0) as Control if panel != null else {GameUI.Screen.PAUSE: ui._pause, GameUI.Screen.SETTINGS: ui._settings, GameUI.Screen.SLOTS: ui._slots}[wanted] as Control
				var whole := ui._root.get_global_rect()
				var taken := panel.get_global_rect()
				check(whole.encloses(taken), "screen %d at %s, size %.1f: %s inside %s" % [wanted, size, factor, taken, whole])
	ui.open(GameUI.Screen.NONE)
	window.content_scale_factor = 1.0
	window.size = usual
