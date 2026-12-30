extends GameTest
## Playing with fingers alone, and changing between fingers, keys and a controller.

const FILE := "user://test_touch.cfg"

var ui: GameUI
var pad: TouchControls


func before_each() -> void:
	Settings.load_from(FILE)
	_usual()
	await super.before_each()
	ui = game.get_node("GameUI") as GameUI
	pad = ui._touch
	player.reads_devices = true
	# The first touch only shows that there are fingers.
	await _tap(Vector2(800, 300))


func after_each() -> void:
	await super.after_each()
	_usual()
	tree.root.content_scale_factor = 1.0
	DirAccess.remove_absolute(FILE)


func _usual() -> void:
	InputActions.by_touch = false
	InputActions.free_mouse(false)
	Input.emulate_mouse_from_touch = true
	for key: StringName in Settings.DEFAULTS:
		if String(key).begins_with("touch") or key in [&"switch_work", &"hud_scale", &"show_guide", &"show_minimap"]:
			Settings.put(key, Settings.DEFAULTS[key])


func _touch(finger: int, at: Vector2, is_down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = tree.root.get_final_transform() * at
	event.pressed = is_down
	_send(event)


func _slide(finger: int, from: Vector2, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = tree.root.get_final_transform() * to
	event.relative = (tree.root.get_final_transform() * to) - (tree.root.get_final_transform() * from)
	_send(event)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(at: Vector2) -> void:
	_touch(0, at, true)
	await tree.process_frame
	await tree.physics_frame
	_touch(0, at, false)
	await tree.process_frame


func _where(button: StringName) -> Vector2:
	var place := pad.place_of(button)
	return Vector2(place.x, place.y)


func _hold(button: StringName, finger: int = 0) -> void:
	_touch(finger, _where(button), true)


func test_the_stick_walks_runs_and_goes_on_by_itself() -> void:
	check(pad.visible, "a touch brings the buttons")
	var from := Vector2(220, 620)
	var start := player.global_position
	_touch(1, from, true)
	_slide(1, from, from - Vector2(0, TouchControls.STICK_RADIUS * 0.4))
	await seconds(0.3)
	near(player.input.move.length(), 0.4, "a little way out one walks slowly", 0.02)
	_slide(1, from, from - Vector2(0, TouchControls.STICK_RADIUS))
	await seconds(0.8)
	check(player.global_position.distance_to(start) > 1.0, "the player walked")
	check(not player.input.sprint, "without running")
	_slide(1, from, from - Vector2(0, TouchControls.STICK_RADIUS * 1.5))
	await seconds(0.2)
	check(player.input.sprint, "all the way out one runs")
	_touch(1, from - Vector2(0, TouchControls.STICK_RADIUS * 1.5), false)
	await seconds(0.2)
	equal([player.input.move, player.input.sprint], [Vector2.ZERO, false], "letting go stops")
	_touch(1, from, true)
	_slide(1, from, from + TouchControls.WALK_ON * TouchControls.STICK_RADIUS)
	_touch(1, from + TouchControls.WALK_ON * TouchControls.STICK_RADIUS, false)
	await seconds(0.3)
	check(player.input.walks_on and player.input.move.y < -0.9, "from the arrows on it goes ahead by itself")
	_touch(1, from, true)
	_slide(1, from, from + Vector2(0, TouchControls.STICK_RADIUS))
	await seconds(0.2)
	check(not player.input.walks_on, "until the stick is used again")
	_touch(1, from, false)


func test_two_thumbs_walk_and_look_at_the_same_time() -> void:
	var from := Vector2(220, 620)
	var yaw := player.camera_rig.yaw
	_touch(1, from, true)
	_slide(1, from, from - Vector2(0, 80))
	_touch(2, Vector2(900, 400), true)
	_slide(2, Vector2(900, 400), Vector2(1000, 400))
	await seconds(0.2)
	check(player.input.move.y < -0.8, "still walking")
	near(wrapf(player.camera_rig.yaw - yaw, -PI, PI), -100.0 * TouchControls.LOOK_SPEED * player.camera_rig.sensitivity, "and the view turned", 0.05)
	yaw = player.camera_rig.yaw
	_hold(&"interact", 3)
	_slide(3, _where(&"interact"), _where(&"interact") - Vector2(60, 0))
	check(player.camera_rig.yaw > yaw, "a thumb on a button turns the view as well")
	for finger: int in [1, 2, 3]:
		_touch(finger, from, false)
	await seconds(0.1)
	equal([player.input.move, player.input.interact_held], [Vector2.ZERO, false], "nothing stays pressed")


func test_buttons_appear_when_they_are_of_use() -> void:
	player.inventory.add(Session.catalogue.find(&"mallet"), 1)
	player.select_slot(_slot_of(&"mallet"))
	await seconds(0.3)
	check(&"turn_part" in pad._shown and &"build_menu" in pad._shown, "a mallet brings the buttons for building")
	var empty := -1
	for i in Player.QUICK_SLOTS:
		if player.inventory.stack_at(i) == null:
			empty = i
	player.select_slot(empty)
	await seconds(0.3)
	check(&"use_item" not in pad._shown, "nothing to use with empty hands")
	check(&"turn_part" not in pad._shown, "nothing to turn either")
	check(&"take_down" not in pad._shown, "nor to take away")
	game.stations.place(load("res://data/stations/chest.tres") as StationDefinition, player.actions.placement_spot(), 0.0)
	await seconds(0.6)
	check(&"take_down" in pad._shown, "a chest can be packed up")
	await _tap(_where(&"take_down"))
	check(await wait_until(func() -> bool: return game.stations.all().is_empty(), 3.0), "and one tap does it")


func _slot_of(id: StringName) -> int:
	for i in Player.QUICK_SLOTS:
		if player.inventory.stack_at(i) != null and player.inventory.stack_at(i).item.id == id:
			return i
	return -1


func test_hands_jump_and_crouch() -> void:
	_hold(&"interact")
	await seconds(0.1)
	check(player.input.interact_held, "the hand works as long as it is held")
	_touch(0, _where(&"interact"), false)
	await seconds(0.1)
	check(not player.input.interact_held, "and stops")
	_hold(&"jump")
	await seconds(0.15)
	check(not player.is_on_floor(), "in the air")
	_touch(0, _where(&"jump"), false)
	await seconds(1.0)
	await _tap(_where(&"crouch"))
	await seconds(0.2)
	check(player.is_crouching, "crouched")
	await _tap(_where(&"crouch"))
	await seconds(0.2)
	check(not player.is_crouching, "and up again")


## One thumb steers, so the other has to block, step aside and strike by itself.
func test_one_thumb_blocks_steps_aside_and_strikes() -> void:
	var pack := Inventory.new(1)
	pack.add(Session.catalogue.find(&"hide_shield"), 1)
	player.equipment.put_on(pack, 0)
	player.inventory.add(Session.catalogue.find(&"spear"), 1)
	player.select_slot(_slot_of(&"spear"))
	await seconds(0.3)
	check(&"guard" in pad._shown, "a shield brings its button")
	_hold(&"guard")
	await seconds(0.4)
	check(player.guard.is_up, "the guard is up")
	_touch(0, _where(&"guard"), false)
	await seconds(0.3)
	check(player.guard.is_up, "and stays up while the thumb goes to another button")
	var steps := [0]
	player.guard.dodged.connect(func(_way: Vector3) -> void: steps[0] += 1)
	await _tap(_where(&"jump"))
	await seconds(0.5)
	equal(steps[0], 1, "a tap on jump steps aside")
	check(player.is_on_floor(), "and does not jump")
	check(not player.guard.is_up and not Input.is_action_pressed(&"guard"), "then it comes down by itself")
	_hold(&"guard")
	await seconds(0.4)
	_touch(0, _where(&"guard"), false)
	await seconds(0.2)
	await _tap(_where(&"use_item"))
	check(await wait_until(func() -> bool: return player.weapons.is_busy(), 0.5), "a tap on use strikes at once")
	await seconds(1.0)
	_hold(&"guard")
	await seconds(0.2)
	_touch(0, _where(&"guard"), false)
	ui.open(GameUI.Screen.INVENTORY)
	await tree.process_frame
	check(not Input.is_action_pressed(&"guard"), "a screen lets go of it at once")
	ui.open(GameUI.Screen.NONE)


func test_the_picture_itself_can_be_tapped() -> void:
	player.inventory.add(Session.catalogue.find(&"wild_berries"), 5)
	var slot := _slot_of(&"wild_berries")
	var held := player.held_slot
	check(slot != held, "something else is in the hand")
	await _tap(ui._hud._quick[slot].get_global_rect().get_center())
	equal(player.held_slot, slot, "the quick bar can be tapped")
	var food := player.survival.hunger
	player.survival.hunger = 50.0
	food = 50.0
	_hold(&"use_item")
	await seconds(1.6)
	_touch(0, _where(&"use_item"), false)
	check(player.survival.hunger > food, "and the button eats what is held")
	await _tap(ui._hud.mini_map.get_global_rect().get_center())
	equal(ui.screen, GameUI.Screen.MAP, "the small map opens the large one")
	ui._map.closed.emit()
	await tree.process_frame
	equal(ui.screen, GameUI.Screen.NONE, "Close closes it")


func test_screens_open_when_the_finger_leaves_and_let_go_of_the_rest() -> void:
	for pair: Array in [[&"inventory", GameUI.Screen.INVENTORY], [&"crafting", GameUI.Screen.CRAFTING], [&"map", GameUI.Screen.MAP], [&"pause", GameUI.Screen.PAUSE]]:
		_touch(1, Vector2(220, 620), true)
		_slide(1, Vector2(220, 620), Vector2(220, 500))
		_hold(pair[0])
		await tree.process_frame
		equal(ui.screen, GameUI.Screen.NONE, "%s waits for the finger to leave" % pair[0])
		_touch(0, _where(pair[0]), false)
		await tree.process_frame
		await tree.process_frame
		equal(ui.screen, pair[1], "%s opens" % pair[0])
		check(not pad.visible, "the buttons are gone")
		check(Input.emulate_mouse_from_touch, "fingers press what is on the screen")
		equal(Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back"), Vector2.ZERO, "nobody walks on behind it")
		_touch(1, Vector2(220, 500), false)
		ui.open(GameUI.Screen.NONE)
		await tree.process_frame
		check(pad.visible and not Input.emulate_mouse_from_touch, "back in the game")
		check(not Input.is_action_pressed(&"use_item"), "nothing strikes")


func test_whatever_was_used_last_decides() -> void:
	equal(InputActions.prompt(&"interact", false), "Hand", "prompts name the button")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	_send(key)
	await tree.process_frame
	check(not pad.visible, "a key puts the buttons away")
	equal(InputActions.prompt(&"interact", false), "E", "and prompts name keys")
	key = key.duplicate()
	key.pressed = false
	_send(key)
	await _tap(Vector2(800, 300))
	check(pad.visible, "a finger brings them back")
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_LEFT_SHOULDER
	button.pressed = true
	_send(button)
	await tree.process_frame
	check(not pad.visible and ui._hud.uses_gamepad(), "a controller too")
	button = button.duplicate()
	button.pressed = false
	_send(button)
	await _tap(Vector2(800, 300))
	check(pad.visible and not ui._hud.uses_gamepad(), "and a finger once more")
	Settings.put(&"touch", InputActions.Touch.OFF)
	Settings.changed.emit()
	await _tap(Vector2(800, 300))
	check(not pad.visible, "never means never")


func test_the_mouse_can_play_the_finger() -> void:
	Settings.put(&"touch", InputActions.Touch.ON)
	Settings.changed.emit()
	await tree.process_frame
	check(pad.visible, "always there")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = tree.root.get_final_transform() * _where(&"interact")
	click.pressed = true
	_send(click)
	await seconds(0.1)
	check(player.input.interact_held, "a click on a button presses it")
	check(not player.input.use_held, "and does not strike as well")
	click = click.duplicate()
	click.pressed = false
	_send(click)
	await seconds(0.1)
	check(not player.input.interact_held, "let go")
	Settings.put(&"touch", InputActions.Touch.AUTOMATIC)
	Settings.changed.emit()
	check(InputMap.action_get_events(&"use_item").any(func(event: InputEvent) -> bool: return event is InputEventMouseButton), "later the mouse strikes again")


func test_buttons_have_room_on_every_screen() -> void:
	player.inventory.add(Session.catalogue.find(&"mallet"), 1)
	var window := tree.root.size
	for shape: Array in [[Vector2i(1600, 900), 1.0], [Vector2i(1600, 900), 1.3], [Vector2i(2000, 900), 1.3], [Vector2i(2000, 900), 1.6], [Vector2i(1600, 1200), 1.2]]:
		tree.root.size = shape[0]
		Settings.put(&"hud_scale", shape[1])
		for mirrored: bool in [false, true]:
			Settings.put(&"touch_mirrored", mirrored)
			Settings.changed.emit()
			await tree.process_frame
			await tree.process_frame
			var title := "%s at %s%s" % [shape[0], shape[1], " mirrored" if mirrored else ""]
			var room := Rect2(Vector2.ZERO, pad.size)
			for one: StringName in TouchControls.PLACES:
				var a := pad.place_of(one)
				check(room.encloses(Rect2(a.x - a.z, a.y - a.z, a.z * 2.0, a.z * 2.0)), "%s: %s is in the picture" % [title, one])
				for other: StringName in TouchControls.PLACES:
					var b := pad.place_of(other)
					check(one == other or Vector2(a.x, a.y).distance_to(Vector2(b.x, b.y)) >= a.z + b.z, "%s: %s and %s do not touch" % [title, one, other])
				for slot in ui._hud._quick:
					var area := slot.get_global_rect()
					var near_by := Vector2(a.x, a.y).clamp(area.position, area.end)
					check(near_by.distance_to(Vector2(a.x, a.y)) >= a.z, "%s: %s leaves the quick bar alone (it is at %s, the slot is %s, the screen %s)" % [title, one, a, area, pad.size])
	tree.root.size = window


func test_buttons_can_be_moved_and_put_back() -> void:
	ui.open(GameUI.Screen.SETTINGS)
	ui._settings.arrange_buttons()
	await tree.process_frame
	var arranger := ui._settings._arranger
	var before := pad.place_of(&"jump")
	arranger.push(&"jump", Vector2(-200, -50))
	near(pad.place_of(&"jump").x, before.x - 200.0, "further left", 0.5)
	near(pad.place_of(&"jump").y, before.y - 50.0, "and higher", 0.5)
	arranger.push(&"jump", Vector2(5000, 0))
	near(pad.place_of(&"jump").x, pad.size.x - before.z, "it stays in the picture", 0.5)
	arranger.push(&"jump", Vector2(-10, 0))
	near(pad.place_of(&"jump").x, pad.size.x - before.z - 10.0, "and comes back at once", 0.5)
	Settings.save()
	Settings.put(&"touch_places", {})
	Settings.load_from(FILE)
	near(pad.place_of(&"jump").x, pad.size.x - before.z - 10.0, "it is remembered", 0.5)
	ui._go_back()
	equal(ui.screen, GameUI.Screen.SETTINGS, "back leads to the settings first")
	check(ui._settings._arranger == null, "the buttons are settled")
	ui._go_back()
	equal(ui.screen, GameUI.Screen.PAUSE, "and then to the menu")
	ui.open(GameUI.Screen.NONE)


func test_two_fingers_bring_the_map_nearer() -> void:
	ui.open(GameUI.Screen.MAP)
	await tree.process_frame
	await tree.process_frame
	var view := ui._map.view
	var middle := view.get_global_rect().get_center()
	var scale := view.metres_per_pixel
	_touch(0, middle - Vector2(60, 0), true)
	_touch(1, middle + Vector2(60, 0), true)
	_slide(0, middle - Vector2(60, 0), middle - Vector2(120, 0))
	_slide(1, middle + Vector2(60, 0), middle + Vector2(120, 0))
	near(view.metres_per_pixel, scale * 0.5, "twice as near", scale * 0.03)
	var marks := game.atlas.markers.all.size()
	_touch(0, middle - Vector2(120, 0), false)
	_touch(1, middle + Vector2(120, 0), false)
	await tree.process_frame
	equal(game.atlas.markers.all.size(), marks, "no marker was set by mistake")
	ui.open(GameUI.Screen.NONE)


func test_going_away_saves_the_game() -> void:
	Session.store.delete(Session.slot)
	ui.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	equal(ui.screen, GameUI.Screen.PAUSE, "a call pauses the game")
	check(Session.store.exists(Session.slot), "and it is saved, because a phone may end it")
	ui.open(GameUI.Screen.NONE)
