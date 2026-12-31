extends "res://tests/support/look_shot.gd"
## Development aid: photographs what the version about the survivor brings: the choice of looks,
## eating with a spoon, worn clothes, hands at handles.
## SHOT=survivor_shot tools/photos.sh SCENE


func _scene_looks() -> void:
	var menu := (load(Session.MENU_SCENE) as PackedScene).instantiate() as MainMenu
	add_child(menu)
	menu._open_slots(SlotsPanel.Purpose.NEW_GAME)
	menu._on_slot_picked(1)
	await _wait(3)
	await _snap_flat("looks_form")
	menu._survivor.pressed.emit()
	await _wait(4)
	await _snap_flat("looks_first")
	menu._looks.choose(&"body", &"woman")
	menu._looks.choose(&"skin", &"brown")
	menu._looks.choose(&"hair_colour", &"black")
	(menu._looks._choices[&"eyes"].get_child(2) as Control).grab_focus()
	await _wait(4)
	await _snap_flat("looks_woman")
	menu._looks.choose(&"body", &"woman")
	await _wait(12)
	await _snap_flat("looks_whole")
	var dice := RandomNumberGenerator.new()
	for i in 3:
		dice.seed = 40 + i
		menu._looks._become(Looks.anybody(dice), &"face")
		await _wait(8)
		await _snap_flat("looks_any_%d" % i)
	menu.queue_free()


func _wait(frames: int) -> void:
	for i in frames:
		await RenderingServer.frame_post_draw


## On level ground with nothing around, facing north.
func _in_the_open() -> Vector3:
	await _start()
	_calm()
	_hours(10.5)
	var start := _game.world.sampler.spawn_point
	for i in 400:
		var at := Vector2(start.x, start.z) + Vector2.from_angle(i * 2.4) * sqrt(i) * 3.0
		var level := _game.world.height_at(at.x, at.y)
		var fits := _game.world.solid_resources_near(Vector3(at.x, level, at.y), 9.0).is_empty()
		for k in 8:
			var side := at + Vector2.from_angle(k * TAU / 8.0) * 5.0
			fits = fits and absf(_game.world.height_at(side.x, side.y) - level) < 0.5 and _game.world.water_depth(side.x, side.y) < 0.01
		if fits:
			_player.place_at(Vector3(at.x, level + 0.05, at.y), 0.0)
			break
	_player.camera_rig.yaw = 0.0
	_player.camera_rig.pitch = -0.5
	_game.world.focus_on(_player.global_position)
	await _frames(10)
	return _player.global_position


## Photographs the blows of some work from the side, when the hands are where they should be.
func _blows(title: String, count: int, side: float = 1.0, wide: float = 38.0) -> void:
	var taken := 0
	for i in 400:
		await get_tree().physics_frame
		if _player.animator.touch.share > 0.97:
			var at := _player.global_position + Vector3.UP * 0.75
			var ahead := -_player.animator.global_basis.z
			var right := ahead.cross(Vector3.UP)
			_from(at + (right * 2.3 * side + ahead * 1.1 + Vector3.UP * 0.5), at + ahead * 0.45, wide)
			get_tree().paused = true
			await _wait(2)
			await _snap("%s_%d" % [title, taken])
			get_tree().paused = false
			taken += 1
			if taken >= count:
				return
			for k in 200:
				await get_tree().physics_frame
				if _player.animator.touch.share < 0.5:
					break


func _scene_pieces() -> void:
	var at := await _in_the_open()
	for id: StringName in [&"campfire_kit", &"workbench"]:
		var recipe := Session.recipes.find(id)
		_player.knowledge.learn([id] as Array[StringName])
		var things := recipe.ingredients.duplicate()
		things[&"mallet"] = 1
		_have(things)
		_player.place_at(at, 0.0)
		await _frames(4)
		_player.sites.choose(recipe)
		_player.sites.begin()
		await _blows("hand_%s" % id, 4, 1.0)
		_player.sites.leave()
		at += Vector3(5.0, 0.0, 0.0)
		at.y = _game.world.height_at(at.x, at.z) + 0.05


func _scene_picking() -> void:
	await _start()
	_calm()
	_hours(10.5)
	for id: StringName in [&"loose_stone", &"berry_bush", &"reeds"]:
		_stand_by(_nearest(id), 1.6)
		await _frames(10)
		_player.input.interact_held = true
		await _blows("hand_%s" % id, 1)
		_player.input.interact_held = false
		await _frames(12)


func _scene_handle() -> void:
	await _start()
	_calm()
	_hours(10.5)
	var hut := await _live_in_hut()
	var door := hut.find(BuildingPart.Layer.DOOR, Vector4i(0, 0, 2, 0))
	var leaf := _game.buildings.view_of(hut).leaf_of(door)
	for inside: bool in [false, true]:
		var side := -1.0 if inside else 1.0
		_player.place_at(hut.frame * Vector3(1.2, 0.05, 4.8 + side * 1.2), 0.0)
		_player.camera_rig.yaw = hut.frame.basis.get_euler().y + (PI if inside else 0.0)
		await _frames(6)
		for what: String in ["open", "shut"]:
			_player.input.interact_held = true
			for i in 60:
				await get_tree().physics_frame
				_player.input.interact_held = i < 4
				if i in [16, 24, 32, 44]:
					var eye := hut.frame * Vector3(-0.1 if not inside else 0.4, 1.7, 4.8 + side * 2.1)
					_from(eye, hut.frame * Vector3(1.4, 1.0, 4.8 + side * 0.2), 50.0)
					get_tree().paused = true
					await _wait(2)
					await _snap("handle_%s_%s_%d" % ["in" if inside else "out", what, i])
					get_tree().paused = false
			await _frames(8)
	print("NOTE door ", leaf != null)


## The choice of looks on a small telephone, and with large text and strong contrast.
func _scene_small() -> void:
	var menu := (load(Session.MENU_SCENE) as PackedScene).instantiate() as MainMenu
	add_child(menu)
	Settings.write(&"hud_scale", 1.45)
	menu._open_slots(SlotsPanel.Purpose.NEW_GAME)
	menu._on_slot_picked(1)
	await _wait(3)
	await _snap_flat("small_form")
	menu._survivor.pressed.emit()
	await _wait(6)
	await _snap_flat("small_looks")
	Settings.write(&"hud_scale", 1.0)
	Settings.write(&"text_size", 2)
	Settings.write(&"strong_contrast", true)
	await _wait(6)
	await _snap_flat("small_large")
	Settings.write(&"text_size", 0)
	Settings.write(&"strong_contrast", false)
	menu.queue_free()


## The pack with clothes that are worn out, somebody in them, and a meal through their own eyes.
func _scene_wardrobe() -> void:
	var at := await _in_the_open()
	_have({&"leather_jacket": 1, &"leather_boots": 1, &"reed_hat": 1, &"pack_basket": 1, &"leather": 2, &"cord": 3, &"bean_stew": 2, &"wild_berries": 6})
	for slot in _player.inventory.size():
		if _player.inventory.stack_at(slot) != null and _player.inventory.stack_at(slot).item.is_clothing():
			_player.actions.use_slot(slot)
	for place in Equipment.SLOTS:
		var stack := _player.equipment.worn_at(place)
		if stack != null:
			stack.durability = roundi(stack.item.max_durability * {0: 0.6, 1: 0.12, 2: 0.4, 3: 0.0}.get(place, 0.3))
	_player.equipment.condition_changed.emit()
	_ui._hud.visible = true
	_ui.open(GameUI.Screen.INVENTORY)
	var pack := _ui.get(&"_inventory") as InventoryPanel
	pack._picked = PlayerActions.WORN + ItemDefinition.WearSlot.BODY
	pack._refresh()
	await _frames(4)
	await _snap_flat("ward_pack")
	_ui.open(GameUI.Screen.NONE)
	_player.reads_devices = false
	_ui._hud.visible = false
	_player.survival.hunger = 30.0
	await _frames(4)
	for side: float in [1.0, -1.0]:
		_from(at + Vector3(1.1, 1.5, -2.2 * side), at + Vector3.UP * 1.0, 45.0)
		await _frames(3)
		await _snap("ward_%s" % ["front" if side > 0.0 else "back"])
	await _meal_at_home()


## Eating, drinking and bandaging through their own eyes.
func _scene_meals() -> void:
	await _in_the_open()
	_have({&"bean_stew": 1, &"wild_berries": 2, &"waterskin_clean": 1, &"bandage": 1})
	await _meal_at_home()


func _meal_at_home() -> void:
	if _eye != null:
		_eye.current = false
	_player.camera_rig.camera.current = true
	_player.reads_devices = false
	CheatCommands.new(_game).run("build hut")
	var hut := _game.buildings.buildings[_game.buildings.buildings.size() - 1]
	_player.place_at(hut.frame * Vector3(1.2, 0.05, 1.4), 0.0)
	_look_along(hut, 0.0, 1.0, -0.25)
	await _frames(12)
	for id: StringName in [&"bean_stew", &"wild_berries", &"waterskin_clean", &"bandage"]:
		_player.survival.hunger = 30.0
		_player.survival.thirst = 30.0
		if id == &"bandage":
			_player.survival.hurt(Injury.Kind.WOUND)
		for slot in _player.inventory.size():
			var stack := _player.inventory.stack_at(slot)
			if stack != null and stack.item.id == id:
				print("NOTE ", id, " ", _player.actions.use_slot(slot))
				break
		for i in 90:
			await get_tree().physics_frame
			if i in [48, 80]:
				get_tree().paused = true
				await _wait(2)
				await _snap("meal_%s_%d" % [id, i])
				get_tree().paused = false
		while _player.actions.is_busy():
			await get_tree().physics_frame


## Six people on the shore of the lake.
func _scene_promo() -> void:
	await _start()
	_calm(0.3)
	_hours(17.0)
	_ui.visible = false
	var start := _game.world.sampler.spawn_point
	var best := Vector2.ZERO
	var towards := Vector2.ZERO
	for i in 600:
		var at := Vector2(start.x, start.z) + Vector2.from_angle(i * 2.4) * sqrt(i) * 4.0
		for k in 16:
			var way := Vector2.from_angle(k * TAU / 16.0)
			var fits := _game.world.water_depth(at.x + way.x * 7.0, at.y + way.y * 7.0) > 0.05
			for far: float in [20.0, 40.0, 80.0]:
				fits = fits and _game.world.water_depth(at.x + way.x * far, at.y + way.y * far) > 0.5
			for back: float in [0.0, 2.0, 4.0, 6.0]:
				var spot := at - way * back
				fits = fits and _game.world.water_depth(spot.x, spot.y) < 0.01
			var middle := Vector3(at.x, _game.world.height_at(at.x, at.y), at.y)
			if fits and _game.world.solid_resources_near(middle, 7.0).is_empty():
				best = at
				towards = way
				break
		if towards != Vector2.ZERO:
			break
	print("shore ", best, towards)
	var along := Vector2(-towards.y, towards.x)
	_player.place_at(Vector3(best.x, _game.world.height_at(best.x, best.y), best.y) - Vector3(towards.x, 0.0, towards.y) * 9.0, 0.0)
	_player.visible = false
	_game.world.focus_on(_player.global_position)
	await _frames(10)
	var cast: Array[Array] = [
		[{body = "man", face = "face_2", age = "old", skin = "light", hair = "short04", hair_colour = "white", beard = "full", eyes = "blue"}, ["LeatherJacket", "LeatherBoots"], 0.5, 0.1, -1.55, 0.1, 24.0],
		[{body = "woman", face = "face_1", age = "young", skin = "dark", hair = "curls", hair_colour = "black", eyes = "brown"}, ["LeatherJacket", "LeatherGloves"], 0.0, 0.5, -0.98, 0.4, 14.0],
		[{body = "man", face = "face_4", age = "young", skin = "golden", hair = "short03", hair_colour = "black", beard = "stubble", eyes = "brown"}, ["LeatherBoots"], 0.0, 0.8, -0.34, 0.0, -14.0],
		[{body = "woman", face = "face_3", age = "middle", skin = "fair", hair = "braid01", hair_colour = "red", eyes = "green"}, ["ReedCape", "LeatherBoots"], 0.2, 0.3, 0.33, -0.15, 14.0],
		[{body = "man", face = "face_5", age = "middle", skin = "brown", hair = "", beard = "short", hair_colour = "dark_brown", eyes = "amber"}, ["LeatherJacket"], 0.75, 0.6, 0.98, 0.45, -10.0],
		[{body = "woman", face = "face_5", age = "old", skin = "olive", hair = "bob01", hair_colour = "grey", eyes = "grey"}, ["LeatherGloves", "LeatherBoots"], 0.0, 0.0, 1.58, 0.05, -26.0],
	]
	var middle := Vector3.ZERO
	for i in cast.size():
		var at := best + along * float(cast[i][4]) + towards * float(cast[i][5])
		var figure := Figure.of(Looks.from_data(cast[i][0]))
		_game.add_child(figure)
		var parts: Array[StringName] = []
		for part: String in cast[i][1]:
			parts.append(StringName(part))
		figure.wear(parts)
		for part in parts:
			figure.show_wear(part, cast[i][2])
		figure.global_position = Vector3(at.x, _game.world.height_at(at.x, at.y), at.y)
		figure.rotation.y = atan2(-towards.x, -towards.y) + deg_to_rad(float(cast[i][6]))
		figure.player.play(&"idle")
		figure.player.seek(float(cast[i][3]) * figure.player.current_animation_length, true)
		middle += figure.global_position / cast.size()
	var back := Vector3(-towards.x, 0.0, -towards.y)
	for view: Array in [[4.4, 1.5, 0.0, 30.0], [4.3, 1.45, 1.0, 31.0]]:
		_from(middle + back * float(view[0]) + Vector3(along.x, 0.0, along.y) * float(view[2]) + Vector3.UP * float(view[1]), middle + Vector3.UP * 1.38, view[3])
		await _frames(6)
		await _snap("people_%d" % roundi(float(view[2]) * 10.0))
	_player.visible = true


## Eating and dying as others would see it, and the page about sounds.
func _scene_outside() -> void:
	var at := await _in_the_open()
	_player.reads_devices = false
	_have({&"bean_stew": 1})
	_player.survival.hunger = 30.0
	_from(at + Vector3(0.9, 1.5, -2.0), at + Vector3.UP * 1.15, 42.0)
	for slot in _player.inventory.size():
		var stack := _player.inventory.stack_at(slot)
		if stack != null and stack.item.id == &"bean_stew":
			_player.actions.use_slot(slot)
			break
	await _snaps("out_meal", [24, 48])
	while _player.actions.is_busy():
		await get_tree().physics_frame
	_from(at + Vector3(3.2, 1.4, -1.6), at + Vector3.UP * 0.6, 50.0)
	_player.survival.damage(500.0, "the cold")
	await _snaps("out_death", [20, 50, 110])


func _scene_sound() -> void:
	var menu := (load(Session.MENU_SCENE) as PackedScene).instantiate() as MainMenu
	add_child(menu)
	menu._open_settings()
	menu._settings.show_page(SettingsPanel.Page.SOUND)
	await _wait(6)
	await _snap_flat("sound_page")
	menu.queue_free()


## Photographs what goes on after so many steps of the game.
func _snaps(title: String, moments: Array[int]) -> void:
	for i in moments[-1] + 1:
		await get_tree().physics_frame
		if i in moments:
			get_tree().paused = true
			await _wait(2)
			await _snap("%s_%d" % [title, i])
			get_tree().paused = false
