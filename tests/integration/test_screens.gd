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
		var back := station.state.definition.salvage
		check(back.keys().all(func(id: StringName) -> bool: return player.inventory.count_of(id) >= back[id]), "what %s was made of is in the pack" % pair[0])
		for slot in player.inventory.size():
			player.inventory.take(slot)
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


func test_help_opens_from_play_and_from_the_pause_menu() -> void:
	var ui := game.get_node("GameUI") as GameUI
	await _press(&"controls")
	equal(ui.screen, GameUI.Screen.CONTROLS, "H opens the controls")
	check(tree.paused, "nothing happens meanwhile")
	await _press(&"controls")
	equal(ui.screen, GameUI.Screen.NONE, "H closes them, back in the game")
	ui.open(GameUI.Screen.PAUSE)
	ui.open_controls()
	ui._controls.closed.emit()
	equal(ui.screen, GameUI.Screen.PAUSE, "from the pause menu one returns there")
	ui.open_controls()
	await _press(&"pause")
	equal(ui.screen, GameUI.Screen.PAUSE, "with Esc as well")
	ui.open(GameUI.Screen.NONE)


func test_the_help_names_every_control() -> void:
	var told: PackedStringArray = []
	for group in ControlsPanel.GROUPS:
		for row: Array in group["rows"]:
			for page in 2:
				for cap in ControlsPanel.caps(row[page + 1], page == 1):
					check(not cap.is_empty() and cap != "?" and cap != "Pad", "%s has a name on page %d: %s" % [row[0], page, cap])
			told.append_array(PackedStringArray(row[1]))
	for action: StringName in InputActions.LABELS:
		if action not in [&"use_item", &"quick_next", &"quick_previous"]:
			check("@" + action in told, "%s is explained" % action)


func test_what_lies_in_the_hand_says_how_it_is_used() -> void:
	for item: Array in [[&"campfire_kit", "set it up"], [&"bow", "aim"], [&"spear", "thrust"], [&"fishing_rod", "cast"], [&"mallet", "build"], [&"dried_meat", "eat"], [&"bowl_of_water", "drink"], [&"bandage", "use"], [&"reed_hat", "put it on"], [&"wooden_bowl", "fill"]]:
		for gamepad: bool in [false, true]:
			check(item[1] in ItemFacts.how_to_use(Session.catalogue.find(item[0]), gamepad), "%s: %s" % [item[0], ItemFacts.how_to_use(Session.catalogue.find(item[0]), gamepad)])
	equal(ItemFacts.how_to_use(Session.catalogue.find(&"stick"), false), "", "a stick needs no words")


func _own(id: StringName) -> KeptAnimal:
	var habitat := game.wildlife.habitat
	return game.livestock.add(habitat.species[habitat.index_of(id)], 0, player.global_position + Vector3(2.0, 0.0, 2.0))


func test_every_screen_opens_alone() -> void:
	var ui := game.get_node("GameUI") as GameUI
	var chest := _set_up("chest")
	ui._tended = _own(&"goat")
	for wanted: GameUI.Screen in [GameUI.Screen.SETTINGS, GameUI.Screen.DIFFICULTY, GameUI.Screen.SLOTS, GameUI.Screen.INVENTORY, GameUI.Screen.CONSOLE, GameUI.Screen.BUILDING, GameUI.Screen.STORAGE, GameUI.Screen.RESTING, GameUI.Screen.CRAFTING, GameUI.Screen.MAP, GameUI.Screen.CONTROLS, GameUI.Screen.GUIDE, GameUI.Screen.JOURNAL, GameUI.Screen.ANIMAL, GameUI.Screen.PAUSE, GameUI.Screen.NONE]:
		ui._station = null if wanted == GameUI.Screen.CRAFTING else chest
		ui.open(wanted)
		await tree.process_frame
		var shown := 0
		for panel: Control in [ui._settings, ui._difficulty, ui._slots, ui._inventory, ui._console, ui._pause, ui._building, ui._storage, ui._rest, ui._crafting, ui._map, ui._controls, ui._guide, ui._journal, ui._animal]:
			shown += int(panel.is_visible_in_tree())
		equal(shown, 0 if wanted == GameUI.Screen.NONE else 1, "panels shown for screen %d" % wanted)


func test_typed_commands_change_the_game() -> void:
	var commands := CheatCommands.new(game)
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


func test_typed_commands_refuse_nonsense() -> void:
	var commands := CheatCommands.new(game)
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
	var trough := _set_up("trough")
	var owned: Array[KeptAnimal] = [_own(&"goat"), _own(&"horse"), _own(&"fowl")]
	for knows in owned:
		knows.food = 0.0
		knows.given_name = "Wwwwwwwwwwwwwwww".left(KeptAnimal.LONGEST_NAME)
	owned[1].has_halter = true
	owned[1].bags = Inventory.new(owned[1].kind.bag_slots)
	# A journal with something in every tab.
	for place: Place in game.world.places.places.slice(0, 50):
		game.places.discoveries.find_place(place)
	for page: JournalPage in game.places.discoveries.pages.slice(0, 15):
		game.places.discoveries.read.append(page.id)
	for size: Vector2i in [Vector2i(1600, 900), Vector2i(1280, 800), Vector2i(2400, 1080), Vector2i(1024, 768)]:
		for factor: float in [0.8, 1.0, 1.4]:
			# The largest interface with the biggest text is the tightest.
			Settings.write(&"text_size", 2 if factor > 1.0 else 0)
			window.size = size
			window.content_scale_factor = factor
			for wanted: GameUI.Screen in [GameUI.Screen.INVENTORY, GameUI.Screen.CRAFTING, GameUI.Screen.PAUSE, GameUI.Screen.SETTINGS, GameUI.Screen.DIFFICULTY, GameUI.Screen.SLOTS, GameUI.Screen.BUILDING, GameUI.Screen.STORAGE, GameUI.Screen.RESTING, GameUI.Screen.TRAP, GameUI.Screen.CONTROLS, GameUI.Screen.MAP]:
				ui._station = null if wanted == GameUI.Screen.CRAFTING else (snare if wanted == GameUI.Screen.TRAP else chest)
				ui.open(wanted)
				for i in 2:
					await tree.process_frame
				var panel: Control = {GameUI.Screen.INVENTORY: ui._inventory, GameUI.Screen.CRAFTING: ui._crafting, GameUI.Screen.BUILDING: ui._building, GameUI.Screen.STORAGE: ui._storage}.get(wanted, null)
				panel = panel.get_child(0) as Control if panel != null else {GameUI.Screen.PAUSE: ui._pause, GameUI.Screen.SETTINGS: ui._settings, GameUI.Screen.DIFFICULTY: ui._difficulty, GameUI.Screen.SLOTS: ui._slots, GameUI.Screen.CONTROLS: ui._controls, GameUI.Screen.RESTING: ui._rest, GameUI.Screen.TRAP: ui._trap, GameUI.Screen.MAP: ui._map}[wanted] as Control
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
			for knows in owned:
				ui._tended = knows
				ui.open(GameUI.Screen.ANIMAL)
				for i in 2:
					await tree.process_frame
				check(ui._root.get_global_rect().encloses(ui._animal.get_global_rect()), "%s at %s, size %.1f: %s inside %s" % [knows.kind.id, size, factor, ui._animal.get_global_rect(), ui._root.get_global_rect()])
			ui._station = trough
			ui.open(GameUI.Screen.STORAGE)
			for i in 2:
				await tree.process_frame
			check(ui._root.get_global_rect().encloses((ui._storage.get_child(0) as Control).get_global_rect()), "a trough at %s, size %.1f" % [size, factor])
			ui.open(GameUI.Screen.JOURNAL)
			for tab: JournalPanel.Tab in JournalPanel.TITLES:
				ui._journal.show_tab(tab)
				for i in 2:
					await tree.process_frame
				check(ui._root.get_global_rect().encloses(ui._journal.get_global_rect()), "journal, tab %d at %s, size %.1f: %s" % [tab, size, factor, ui._journal.get_global_rect()])
	Settings.write(&"text_size", 0)
	ui.open(GameUI.Screen.NONE)
	window.content_scale_factor = 1.0
	window.size = usual


func test_the_mini_map_shows_what_is_near() -> void:
	Settings.write(&"show_minimap", true)
	Settings.write(&"minimap_range", 1)
	var ui := game.get_node("GameUI") as GameUI
	var map: MiniMap = ui._hud.mini_map
	map.look_around()
	check(map.visible, "it is there")
	var shown := map.shown_resources()
	check(shown.size() > 5, "with %d things to gather" % shown.size())
	for one in shown:
		check(one.transform.origin.distance_to(player.global_position) < map.reach() + 4.0, "all of them near")
	var plant := nearest(&"nettles")
	check(shown.has(plant), "the nearest nettles are on it")
	# Straight ahead is up, whichever way the player looks.
	for yaw: float in [0.0, 1.3, -2.6]:
		player.camera_rig.yaw = yaw
		var ahead := Vector2(player.global_position.x, player.global_position.z) + Vector2(-sin(yaw), -cos(yaw)) * 30.0
		var spot := map._pixel_of(ahead)
		check(absf(spot.x - map.size.x * 0.5) < 0.5 and spot.y < map.size.y * 0.5 - 20.0, "ahead is up at %.1f: %s" % [yaw, spot])
	await stand_by(plant.focus_point(), 1.0)
	check(await interact_until(func() -> bool: return game.world.is_harvested(plant), 10.0), "gathered")
	map.look_around()
	check(not map.shown_resources().has(plant), "and gone from the map")
	map.explain()
	check(map._legend.visible and map._legend_rows.get_child_count() > 2, "the colours are explained")
	for wanted: Array in [[true, 2], [false, 2], [true, 0], [true, 1]]:
		MiniMap.step_range()
		equal([Settings.read(&"show_minimap"), int(Settings.read(&"minimap_range"))], wanted, "one key steps through all")
		equal(map.visible, wanted[0], "and shows it")


func test_one_can_lie_down_anywhere() -> void:
	var ui := game.get_node("GameUI") as GameUI
	player.survival.rest = 20.0
	ui.lie_down()
	equal(ui.screen, GameUI.Screen.RESTING, "the bare ground offers sleep")
	check(not ui._rest._pack.visible and not ui._rest._sleep.disabled, "and cannot be packed up")
	ui._rest._sleep.pressed.emit()
	check(await wait_until(func() -> bool: return game.sleeper.is_asleep, 2.0), "asleep")
	check(await wait_until(func() -> bool: return player.survival.rest > 26.0 or not game.sleeper.is_asleep, 20.0) and player.survival.rest > 26.0, "it helps: %.0f" % player.survival.rest)
	game.sleeper.end("")
	ui.open(GameUI.Screen.NONE)
	player.reads_devices = false
	player.survival.rest = 100.0
	game.world.clock.advance_minutes(fposmod(12.0 - game.world.clock.hour(), 24.0) * 60.0)
	ui.lie_down()
	check(not ui._rest._sleep.disabled and "two hours" in ui._rest._sleep.text, "wide awake at noon it is only a short rest")
	ui._rest._sleep.pressed.emit()
	check(await wait_until(func() -> bool: return not game.sleeper.is_asleep and game.world.clock.hour() > 13.9, 20.0), "two hours go by")
	check(game.world.clock.hour() < 14.6, "and no more: %.1f" % game.world.clock.hour())
	ui.open(GameUI.Screen.NONE)
