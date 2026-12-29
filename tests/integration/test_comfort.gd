extends GameTest
## Settings that make the game easier to see, to hear, to handle and to survive, used in the real game.

const SWITCHES: Array[StringName] = [&"switch_sprint", &"switch_walk", &"switch_work", &"text_size", &"strong_contrast", &"colour_help", &"captions", &"centre_dot", &"calm_camera", &"calm_light"]


func after_each() -> void:
	for key in SWITCHES:
		Settings.write(key, Settings.DEFAULTS[key])
	Settings.reset_keys()
	await super()


## A short press on a real key, never longer than two steps of the game.
func _tap(code: Key) -> void:
	_send(code, true)
	await tree.physics_frame
	await tree.physics_frame
	_send(code, false)
	await tree.physics_frame


func _send(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## Goes there by itself, steered only by looking.
func _walk_to(target: Vector3, gap: float, limit: float = 40.0) -> bool:
	look_at_point(target)
	await _tap(KEY_T)
	check(player.input.walks_on, "goes on without a key")
	var near_it := await wait_until(func() -> bool:
		look_at_point(target)
		return Vector2(target.x - player.global_position.x, target.z - player.global_position.z).length() < gap, limit)
	await _tap(KEY_T)
	await seconds(0.3)
	return near_it


func test_walking_on_ends_by_hand_and_by_opening_a_screen() -> void:
	player.reads_devices = true
	var start := player.global_position
	await _tap(KEY_T)
	await seconds(1.0)
	check(player.global_position.distance_to(start) > 1.5, "walks without a key")
	_send(KEY_S, true)
	await seconds(0.1)
	check(not player.input.walks_on, "going back ends it")
	_send(KEY_S, false)
	await _tap(KEY_T)
	check(player.input.walks_on, "on again")
	await _tap(KEY_TAB)
	check(not player.input.walks_on, "a screen ends it")
	await _tap(KEY_TAB)


func test_sprinting_and_working_go_on_after_one_press() -> void:
	Settings.write(&"switch_sprint", true)
	Settings.write(&"switch_work", true)
	player.reads_devices = true
	await _tap(KEY_T)
	await _tap(KEY_SHIFT)
	await seconds(0.8)
	equal(player.exertion, SurvivalState.Exertion.SPRINTING, "runs without holding anything")
	await _tap(KEY_SHIFT)
	await seconds(0.4)
	check(player.exertion != SurvivalState.Exertion.SPRINTING, "a second press ends it")
	await _tap(KEY_T)
	var fir := nearest(&"fir")
	await stand_by(fir.transform.origin, 1.1)
	await _tap(KEY_E)
	check(await wait_until(func() -> bool: return game.world.is_harvested(fir), 30.0), "one press fells the tree")
	await seconds(3.0)
	check(not player.actions.is_busy(), "and then the arms rest")


func test_a_bow_is_drawn_and_shot_with_two_presses() -> void:
	Settings.write(&"switch_work", true)
	player.reads_devices = true
	player.inventory.add(Session.catalogue.find(&"bow"), 1)
	player.inventory.add(Session.catalogue.find(&"arrow"), 5)
	Settings.change_key(&"use_item", InputActions.from_text("key:%d" % KEY_F))
	for i in Player.QUICK_SLOTS:
		if player.inventory.stack_at(i) != null and player.inventory.stack_at(i).item.id == &"bow":
			player.select_slot(i)
	await _tap(KEY_F)
	await seconds(2.0)
	check(player.weapons.is_aiming(), "still drawn after two seconds")
	equal(player.inventory.count_of(&"arrow"), 5, "nothing flew yet")
	await _tap(KEY_F)
	await seconds(0.3)
	equal(player.inventory.count_of(&"arrow"), 4, "the second press shoots")


func test_a_new_key_is_taken_from_the_list() -> void:
	var ui := game.get_node("GameUI") as GameUI
	ui.open(GameUI.Screen.CONTROLS)
	ui._controls.change_wanted.emit()
	equal([ui.screen, ui._settings._page], [GameUI.Screen.SETTINGS, SettingsPanel.Page.KEYS], "the controls lead to the list")
	var page := ui._settings.keys
	(page._caps[&"jump"][0] as Button).pressed.emit()
	check(page.is_waiting(), "waits for a key")
	await _tap(KEY_M)
	check(not page.is_waiting(), "has one")
	equal([InputActions.prompt(&"jump", false), InputActions.prompt(&"map", false)], ["M", "Space"], "swapped with the map")
	check("Map" in page.note().text, "and says so: %s" % page.note().text)
	(page._caps[&"jump"][0] as Button).pressed.emit()
	await _tap(KEY_ESCAPE)
	equal([page.is_waiting(), InputActions.prompt(&"jump", false), ui.screen], [false, "M", GameUI.Screen.SETTINGS], "Esc keeps the key and the screen")
	(page._caps[&"interact"][0] as Button).pressed.emit()
	await _tap(KEY_G)
	ui.open(GameUI.Screen.NONE)
	player.reads_devices = false
	var stone := nearest(&"loose_stone")
	await stand_by(stone.transform.origin, 0.9)
	equal(ui._hud._prompt_key.text, "G", "the hint shows the new key")
	player.reads_devices = true
	_send(KEY_G, true)
	check(await wait_until(func() -> bool: return player.inventory.count_of(&"stone") > 0, 6.0), "and the new key works")
	_send(KEY_G, false)


func test_text_and_contrast_change_at_once_and_back() -> void:
	var ui := game.get_node("GameUI") as GameUI
	var word := ui._hud._prompt_title
	var size := word.get_theme_font_size("font_size")
	Settings.write(&"text_size", 2)
	equal(word.get_theme_font_size("font_size"), roundi(18 * 1.3), "bigger")
	equal(WildTheme.label("x", 20).get_theme_font_size("font_size"), 26, "new texts too")
	Settings.write(&"strong_contrast", true)
	equal(word.get_theme_color("font_color"), WildTheme.BRIGHTER[WildTheme.MUTED], "brighter")
	Settings.write(&"strong_contrast", false)
	Settings.write(&"text_size", 0)
	equal([word.get_theme_font_size("font_size"), word.get_theme_color("font_color")], [size, WildTheme.MUTED], "as before")


func test_sounds_are_told_with_their_direction() -> void:
	var ui := game.get_node("GameUI") as GameUI
	var captions := ui._hud.captions
	Sounds.play_flat(&"thunder_near")
	equal(captions.texts().size(), 0, "nothing unless wished for")
	Settings.write(&"captions", true)
	var eye := player.camera_rig.camera.global_transform
	for side: Array in [[-eye.basis.z, "ahead"], [eye.basis.z, "behind you"], [eye.basis.x, "to your right"], [-eye.basis.x, "to your left"]]:
		Sounds.play_at(&"wolf_howl", eye.origin + (side[0] as Vector3) * 20.0)
		check("A wolf howls, " + String(side[1]) in captions.texts(), "%s in %s" % [side[1], captions.texts()])
	Sounds.play_at(&"chop", eye.origin)
	check(not Array(captions.texts()).any(func(text: String) -> bool: return "howls" not in text), "the own work is not told")
	game.music.alarmed.emit()
	game.ambience.birds_fell_silent.emit(true)
	check("Low drums: a hunter is close" in captions.texts() and "The birds fall silent" in captions.texts(), "what is not one sound is told as well: %s" % captions.texts())
	for word in CaptionList.WORDS:
		check(Sounds.has_sound(word), "there is a sound called %s" % word)
	await seconds(6.0)
	check(not Array(captions.texts()).any(func(text: String) -> bool: return "howls" in text), "gone again")


func test_a_first_night_with_one_hand_and_no_key_held() -> void:
	Settings.write(&"switch_work", true)
	var ui := game.get_node("GameUI") as GameUI
	player.reads_devices = true
	# Everything for a fire and for the night is picked up from the ground.
	for wanted: Array in [[&"loose_stone", &"stone", 6], [&"fallen_branch", &"stick", 9], [&"nettles", &"plant_fibre", 5]]:
		for tries in 14:
			if player.inventory.count_of(wanted[1]) >= wanted[2]:
				break
			var thing := nearest(wanted[0])
			if Vector2(thing.transform.origin.x - player.global_position.x, thing.transform.origin.z - player.global_position.z).length() > 25.0:
				player.place_at(thing.transform.origin + Vector3(6.0, 2.0, 0.0), 0.0)
				await seconds(0.6)
			check(await _walk_to(thing.focus_point(), 1.1), "reached a %s" % wanted[0])
			await _tap(KEY_E)
			await wait_until(func() -> bool: return game.world.is_harvested(thing), 8.0)
		check(player.inventory.count_of(wanted[1]) >= wanted[2], "enough %s: %d" % [wanted[1], player.inventory.count_of(wanted[1])])
	await _tap(KEY_Q)
	equal(ui.screen, GameUI.Screen.CRAFTING, "one key opens crafting")
	ui._crafting._go_to(Session.recipes.find(&"campfire_kit"))
	ui._crafting._focus_something()
	await _tap(KEY_ENTER)
	check(await wait_until(func() -> bool: return player.inventory.count_of(&"campfire_kit") > 0, 60.0), "the campfire is made")
	await _tap(KEY_Q)
	game.world.clock.total_minutes += 60.0 * 12.0
	for i in Player.QUICK_SLOTS:
		if player.inventory.stack_at(i) != null and player.inventory.stack_at(i).item.id == &"campfire_kit":
			await _tap((KEY_1 + i) as Key)
	if player.held_stack() == null or player.held_stack().item.id != &"campfire_kit":
		for i in player.inventory.size():
			if player.inventory.stack_at(i) != null and player.inventory.stack_at(i).item.id == &"campfire_kit":
				player.actions.take_in_hand(i)
				break
	player.camera_rig.pitch = -0.3
	Settings.change_key(&"use_item", InputActions.from_text("key:%d" % KEY_F))
	await _tap(KEY_F)
	check(await wait_until(func() -> bool: return game.stations.all().size() > 0, 6.0), "the campfire stands")
	var fire: Station = game.stations.all()[0]
	look_at_point(fire.global_position)
	await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
	await _tap(KEY_E)
	equal(ui.screen, GameUI.Screen.CRAFTING, "one press opens the fire")
	var box := ui._crafting._box
	box._add_fuel(&"stick")
	box._add_fuel(&"stick")
	box._toggle_flame()
	check(fire.state.is_lit, "it burns")
	await _tap(KEY_ESCAPE)
	await _tap(KEY_Z)
	equal(ui.screen, GameUI.Screen.RESTING, "one key to lie down")
	await _tap(KEY_ENTER)
	await seconds(0.5)
	equal(ui.screen, GameUI.Screen.ASLEEP, "asleep beside the fire")


func test_a_save_from_version_8_opens_and_can_be_adjusted() -> void:
	await end_game()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.copy_absolute("res://tests/fixtures/version_8.save", Session.store.slot_path(1))
	equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "accepted")
	await start_game()
	equal([Session.rules_id, game.stations.all().size(), player.inventory.count_of(&"stone_axe")], ["hardened", 3, 2], "the same world")
	near(player.survival.hunger, 58.0, "as hungry", 0.6)
	equal([player.skills.level(&"gathering"), player.knowledge.knows(Session.recipes.find(&"kiln"))], [3, true], "with the same skills")
	var ui := game.get_node("GameUI") as GameUI
	ui.open(GameUI.Screen.PAUSE)
	ui.open(GameUI.Screen.DIFFICULTY)
	check(ui._difficulty.is_visible_in_tree() and tree.paused, "the screen is open and the world waits")
	var dial := Difficulty.find(&"needs")
	ui._difficulty._choices[&"needs"].item_selected.emit(0)
	ui._difficulty._choices[&"hunters"].item_selected.emit(0)
	ui._difficulty._choices[&"wear"].item_selected.emit(0)
	equal(dial.choices[0][1], 0.0, "the first choice is off")
	equal([player.survival.rules.hunger_loss_per_hour, player.inventory.wear_factor], [0.0, 0.0], "it counts at once")
	await _tap(KEY_ESCAPE)
	equal(ui.screen, GameUI.Screen.PAUSE, "Esc leads back")
	ui.open(GameUI.Screen.NONE)
	await seconds(0.5)
	check(game.wildlife.presence.is_spared, "wolves leave the player alone")
	equal(game.save_game(), "", "saved")
	await end_game()
	Session.tuning = {}
	equal(Session.adopt(1, Session.store.read(1)["payload"]), "", "opened again")
	equal(Session.tuning, {&"needs": 0.0, &"hunters": 0.0, &"wear": 0.0} as Dictionary[StringName, float], "remembered")
	await start_game()
	equal(player.survival.rules.hunger_loss_per_hour, 0.0, "and still at work")
	Session.tuning = {}


func test_what_cannot_be_heard_is_not_mixed() -> void:
	await start_game()
	var ambience := game.ambience
	var rain := ambience._rain
	ambience.set_process(false)
	for i in 400:
		ambience._fade(rain, 0.0, 0.05)
	await tree.process_frame
	check(rain.stream_paused, "silent rain rests")
	ambience._fade(rain, 0.5, 0.05)
	check(not rain.stream_paused, "and begins with the first drops")
	for i in 400:
		ambience._fade(rain, 0.5, 0.016)
	near(db_to_linear(rain.volume_db), 0.5, "as loud as it should be", 0.01)
	# Pausing the game wakes everything up in the engine, the silent ones go back to rest.
	for i in 400:
		ambience._fade(rain, 0.0, 0.05)
	tree.paused = true
	await tree.process_frame
	tree.paused = false
	ambience.set_process(true)
	await seconds(0.2)
	var crickets := ambience._crickets
	check(crickets.stream_paused == (db_to_linear(crickets.volume_db) < Ambience.UNHEARD), "after a pause as before")
