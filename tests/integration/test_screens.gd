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
