extends Node
## Development aid: plays the real game and photographs it.
## tools/wb shot --fixed-fps 12 res://tests/support/play_shot.tscn -- FOLDER scene scene ...

var _folder: String
var _game: Game
var _player: Player
var _ui: GameUI


func _ready() -> void:
	# Software drawing is slow, so frames are only drawn right before a picture.
	get_viewport().disable_3d = true
	await get_tree().process_frame
	var arguments := OS.get_cmdline_user_args()
	_folder = arguments[0]
	Session.store = SaveStore.new("user://shots_%d" % OS.get_process_id())
	for scene in arguments.slice(1):
		if scene.begins_with("quality_"):
			# The words after it are photographed at that level, 0 is the lowest.
			Settings.write(&"quality", int(scene.trim_prefix("quality_")))
		elif scene.begins_with("place_"):
			await _place(scene.trim_prefix("place_"))
		else:
			await call("_scene_" + scene)
	# Everything is on disk. A tidy end can take the software renderer a minute.
	OS.kill(OS.get_process_id())


func _start() -> void:
	if _game != null:
		return
	Session.world_seed = 1234
	Session.world_name = "Alder Valley"
	# Earlier runs may have changed them.
	for key: StringName in [&"show_minimap", &"minimap_range", &"show_guide", &"knows_controls"]:
		Settings.write(key, Settings.DEFAULTS[key])
	_game = (load(Session.GAME_SCENE) as PackedScene).instantiate() as Game
	get_tree().root.add_child(_game)
	while not _game.is_running:
		await get_tree().process_frame
	_player = _game.player
	_player.reads_devices = false
	_ui = _game.get_node("GameUI") as GameUI
	await _frames(6)


## place_wetland, place_river, place_coast, place_height and so on.
func _place(title: String) -> void:
	await _start()
	var island := _game.world.sampler as IslandSampler
	var spot := Vector2(island.spawn_point.x, island.spawn_point.z)
	var look := Vector2(0, -1)
	var pitch := -0.1
	match title:
		"river":
			# A wide piece, seen from the bank and looking along it.
			var data := island.plan.segments
			var best := 0
			for i in range(0, data.size(), IslandPlan.SEGMENT_SIZE):
				var middle := Vector2(data[i], data[i + 1])
				if data[i + 7] > 3.5 and data[i + 4] > 3.0 and island.lake_level(middle.x, middle.y) < 0.1 \
						and middle.distance_to(spot) < Vector2(data[best], data[best + 1]).distance_to(spot) + (INF if best == 0 else 0.0):
					best = i
			var way := (Vector2(data[best + 2], data[best + 3]) - Vector2(data[best], data[best + 1])).normalized()
			spot = Vector2(data[best], data[best + 1]) + way.orthogonal() * (data[best + 6] + 4.0)
			look = (way - way.orthogonal() * 0.45).normalized()
			pitch = -0.22
		"coast":
			while island.height(spot.x, spot.y) > -0.4 or not island.is_salt_water(spot.x, spot.y):
				spot.y += 4.0
			spot.y -= 14.0
			look = Vector2(0.75, 0.65)
		"height":
			var highest := -INF
			for i in 4000:
				var at := Vector2(fposmod(i * 131.7, 4000.0) - 2000.0, fposmod(i * 977.3, 4000.0) - 2000.0)
				var ground := island.height(at.x, at.y)
				if ground > highest and island.normal(at.x, at.y).y > 0.75:
					highest = ground
					spot = at
			look = spot.direction_to(Vector2(island.spawn_point.x, island.spawn_point.z))
			pitch = -0.2
		_:
			for biome in island.biomes:
				if biome.id == StringName(title):
					spot = island.nearest_place(biome, spot)
			if title == "wetland":
				var home := spot
				for i in range(1, 20000):
					var at := home + Vector2.from_angle(i * 2.4) * sqrt(i) * 3.0
					var here := island.sample(at.x, at.y)
					if here.y - here.x > 0.25 and island.biome_at(at.x, at.y).id == &"wetland" and island.height(at.x - home.direction_to(at).x * 7.0, at.y - home.direction_to(at).y * 7.0) > here.y:
						look = home.direction_to(at)
						spot = at - look * 7.0
						break
	_player.place_at(Vector3(spot.x, island.height(spot.x, spot.y) + 0.1, spot.y), atan2(-look.x, -look.y))
	_player.camera_rig.yaw = atan2(-look.x, -look.y)
	_player.camera_rig.pitch = pitch
	_game.world.focus_on(_player.global_position)
	var give_up := Time.get_ticks_msec() + 25000
	while not _game.world.is_settled() and Time.get_ticks_msec() < give_up:
		await get_tree().process_frame
	await _frames(10)
	_player.input.move = Vector2(0, -1)
	_player.input.walk = true
	await _frames(8)
	await _snap(title)
	_player.input.clear()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


## After the clock jumped: the light the sky throws back is renewed over several drawn frames.
func _renew_sky() -> void:
	# The sky alone is enough for that, and drawn in a moment.
	_game.world.visible = false
	for near: Node3D in [_player, _game.wildlife, _game.buildings, _game.stations]:
		near.visible = false
	get_viewport().disable_3d = false
	for i in 14:
		await RenderingServer.frame_post_draw
	get_viewport().disable_3d = true
	_game.world.visible = true
	for near: Node3D in [_player, _game.wildlife, _game.buildings, _game.stations]:
		near.visible = true


func _snap(title: String) -> void:
	print("%d ms: %s" % [Time.get_ticks_msec(), title])
	get_viewport().disable_3d = false
	for i in 2:
		await RenderingServer.frame_post_draw
	get_viewport().disable_3d = true
	get_viewport().get_texture().get_image().save_jpg(_folder.path_join(title + ".jpg"), 0.9)


## Only the interface, for screens that cover the world. Much faster.
func _snap_flat(title: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [_folder, title], 0.92)
	print("%d ms: %s" % [Time.get_ticks_msec(), title])


func _nearest(kind: StringName) -> PlacedResource:
	var best: PlacedResource
	for resource in _game.world.all_resources():
		if resource.definition.id == kind and (best == null or resource.transform.origin.distance_to(_player.global_position) < best.transform.origin.distance_to(_player.global_position)):
			best = resource
	return best


func _stand_by(resource: PlacedResource, gap: float, turn: float = 0.0) -> void:
	var at := resource.transform.origin
	var side := (_player.global_position - at) * Vector3(1, 0, 1)
	var spot := at + side.normalized().rotated(Vector3.UP, turn) * gap
	_player.place_at(Vector3(spot.x, _game.world.height_at(spot.x, spot.z) + 0.05, spot.z), 0.0)
	var away := at - _player.global_position
	_player.camera_rig.yaw = atan2(-away.x, -away.z)
	_player.camera_rig.pitch = -0.12
	_player.face_towards(at)
	_game.world.focus_on(_player.global_position)


func _scene_start() -> void:
	await _start()
	_player.reads_devices = false
	await _frames(20)
	await _snap("start")


func _scene_run() -> void:
	await _start()
	_player.reads_devices = false
	_player.input.move = Vector2(0.3, -1)
	await _frames(14)
	await _snap("run")
	_player.input.clear()


func _scene_chop() -> void:
	await _start()
	_stand_by(_nearest(&"fir"), 1.15, 0.4)
	await _frames(8)
	_player.camera_rig.yaw += 0.35
	_player.input.interact_held = true
	await _frames(17)
	await _snap("chop")
	_player.input.clear()


func _scene_felled() -> void:
	await _start()
	_stand_by(_nearest(&"fir"), 1.15, 0.4)
	await _frames(8)
	_player.input.interact_held = true
	await _frames(117)
	_player.input.clear()
	await _snap("felled")


func _scene_backdrop() -> void:
	await _start()
	_ui.visible = false
	_player.visible = false
	_game.world.clock.total_minutes = 8.6 * 60.0
	await _frames(12)
	await _snap("backdrop")


func _scene_pack() -> void:
	await _start()
	for pair: Array in [["log", 7], ["stick", 24], ["stone", 12], ["plant_fibre", 31], ["wild_berries", 17]]:
		_player.inventory.add(Session.catalogue.find(StringName(pair[0])), pair[1])
	_player.inventory.wear(0, 34)
	_ui.open(GameUI.Screen.INVENTORY)
	await _frames(5)
	(_ui._inventory._slots[1] as ItemSlot).chosen.emit(1)
	await _frames(3)
	await _snap("pack")
	_ui.open(GameUI.Screen.NONE)


func _have(things: Dictionary) -> void:
	for id: StringName in things:
		_player.inventory.add(Session.catalogue.find(id), things[id])


## A fire in front of the player, in open ground.
func _light_fire(hour: float) -> Station:
	await _start()
	_game.world.clock.total_minutes = hour * 60.0
	for old in _game.stations.all():
		_game.stations.remove(old)
	_game.stations.advance()
	var fire := _game.stations.place(load("res://data/stations/campfire.tres") as StationDefinition, _player.actions.placement_spot() + Vector3(0.3, 0, 0.3), 0.4)
	for i in 5:
		fire.state.pile.append(&"firewood")
	fire.state.fuel_minutes = 225.0
	fire.state.light()
	await _frames(10)
	fire.settle()
	await _frames(3)
	return fire


func _scene_craft() -> void:
	await _start()
	_have({&"stick": 9, &"stone": 8, &"plant_fibre": 14, &"cord": 2, &"stone_flake": 2, &"log": 2, &"reed": 5})
	_ui.open_crafting(null)
	await _frames(3)
	_player.crafting.add(Session.recipes.find(&"cord"), 2, _player.inventory)
	_player.crafting.add(Session.recipes.find(&"stone_knife"), 1, _player.inventory)
	await _frames(14)
	await _snap("craft")
	var panel := _ui._crafting
	# An axe from nothing but raw things, then one of its parts.
	panel._go_to(Session.recipes.find(&"stone_axe"))
	await _frames(6)
	await _snap("craft_axe")
	panel._follow(Session.recipes.find(&"cord"))
	await _frames(6)
	await _snap("craft_part")
	panel._start()
	panel._open_tab(RecipeDefinition.Group.FOOD)
	panel._go_to(Session.recipes.find(&"hearty_stew"))
	await _frames(6)
	await _snap("craft_food")
	panel._open_tab(RecipeDefinition.Group.FURNITURE)
	await _frames(6)
	await _snap("craft_furniture")
	for wanted: Array in [["well", &"well"], ["skin", &"waterskin_clean"], ["poultice", &"nettle_poultice"]]:
		panel._go_to(Session.recipes.find(wanted[1]))
		await _frames(6)
		await _snap("craft_%s" % wanted[0])
	for slot in _player.inventory.size():
		_player.inventory.take(slot)
	for job in _player.crafting.jobs.duplicate():
		_player.crafting.cancel(_player.crafting.jobs.find(job))
	_ui.open_crafting(null)
	await _frames(4)
	await _snap("craft_empty")
	panel._open_tab(CraftingPanel.READY)
	await _frames(4)
	await _snap("craft_nothing")
	_have({&"stick": 9, &"stone": 8, &"plant_fibre": 14})
	panel._go_to(Session.recipes.find(&"stone_knife"))
	panel._start()
	_ui.open(GameUI.Screen.NONE)
	_player.reads_devices = false
	await _frames(6)
	await _snap("craft_hud")


## Parts of a house and a fire while they fly together, and hands at work.
func _scene_assemble() -> void:
	await _start()
	_have({&"stick": 30, &"stone": 12, &"plant_fibre": 30, &"cord": 8, &"boards": 60, &"log": 20, &"reed": 60})
	_player.camera_rig.yaw = 0.0
	var at := _player.global_position + Vector3(0.0, 0.0, -4.2)
	at.y = _game.world.height_at(at.x, at.z)
	var building := Building.new(at + Vector3.UP * 0.5, 0.0)
	_game.buildings._adopt(building)
	var made: Array[PlacedPart] = []
	for wanted: Array in [[&"foundation", Vector4i(0, 0, 0, 0)], [&"wall", Vector4i(0, 0, 0, 0)]]:
		var placed := PlacedPart.new(_game.buildings.find_part(wanted[0]), wanted[1])
		building.put(placed)
		made.append(placed)
	_game.buildings._show(building)
	var view: BuildingView = _game.buildings._views[building]
	for moment: float in [0.25, 0.5, 0.75, 1.0]:
		for placed in made:
			view.assemble(placed)
			(view._rising[placed][0] as Assembling).set_process(false)
			(view._rising[placed][0] as Assembling).set_instance_shader_parameter(&"share", moment)
		await _frames(2)
		await _snap("assemble_%d" % roundi(moment * 100.0))
		for placed in made:
			(view._rising[placed][0] as Assembling).queue_free()
			view._rising.erase(placed)
	# The hands, from the front.
	_player.crafting.add_plan(CraftingPlan.of(Session.recipes.find(&"stone_axe"), 1, _player.inventory, Session.recipes), _player.inventory)
	_player.camera_rig.yaw = _player.animator.rotation.y + PI * 0.92
	_player.camera_rig.pitch = -0.12
	for i in 3:
		await _frames(7)
		await _snap("assemble_hands_%d" % i)


func _scene_cook() -> void:
	var fire := await _light_fire(10.0)
	_have({&"stick": 9, &"firewood": 6, &"bowl_of_water": 2, &"nettle_leaves": 9, &"reed_root": 6, &"wild_berries": 5})
	fire.state.output.add(Session.catalogue.find(&"roasted_root"), 3)
	fire.state.queue.add(Session.recipes.find(&"nettle_soup"), 1, _player.inventory)
	_ui.open_crafting(fire)
	await _frames(20)
	await _snap("cook")
	# Hands and fire at work together, at a workbench without parts, and on a small window.
	_have({&"plant_fibre": 12, &"boards": 9, &"log": 3})
	_player.crafting.add_plan(CraftingPlan.of(Session.recipes.find(&"cord"), 2, _player.inventory, Session.recipes), _player.inventory)
	_ui._crafting._go_to(Session.recipes.find(&"hearty_stew"))
	await _frames(8)
	await _snap("cook_both")
	var bench := _game.stations.place(load("res://data/stations/workbench.tres") as StationDefinition, fire.global_position + Vector3(3, 0, 0), 0.0)
	_ui.open(GameUI.Screen.NONE)
	_ui.open_crafting(bench)
	_ui._crafting._go_to(Session.recipes.find(&"chest"))
	await _frames(8)
	await _snap("cook_bench")
	_ui.open(GameUI.Screen.NONE)
	_player.reads_devices = false


func _scene_fire() -> void:
	await _light_fire(19.4)
	_player.camera_rig.yaw += 0.9
	await _frames(10)
	await _snap("fire")
	await _light_fire(23.0)
	await _renew_sky()
	await _snap("fire_night")
	_ui.visible = false
	_player.visible = false
	var fire := _game.stations.all()[0]
	var eye := Camera3D.new()
	add_child(eye)
	for view: Array in [["fire_close", 10.0], ["fire_close_night", 23.0]]:
		await _light_fire(view[1])
		fire = _game.stations.all()[0]
		eye.global_position = fire.global_position + Vector3(1.0, 0.9, 1.35)
		eye.look_at(fire.global_position + Vector3.UP * 0.3)
		eye.make_current()
		await _frames(6)
		await _snap(view[0])
	eye.queue_free()
	_player.camera_rig.camera.make_current()
	_player.visible = true
	_ui.visible = true


func _scene_torch() -> void:
	await _start()
	_game.world.clock.total_minutes = 23.0 * 60.0
	_have({&"torch": 1})
	for slot in Player.QUICK_SLOTS:
		if _player.inventory.stack_at(slot) != null and _player.inventory.stack_at(slot).item.id == &"torch":
			_player.select_slot(slot)
	_player.input.move = Vector2(0.4, -1)
	_player.input.walk = true
	await _frames(26)
	await _snap("torch")
	_player.input.clear()
	_player.camera_rig.yaw = _player.facing() + PI * 0.8
	await _frames(12)
	await _snap("torch_front")


func _scene_worn() -> void:
	await _start()
	_game.world.clock.total_minutes = 10.0 * 60.0
	_have({&"reed_hat": 1, &"reed_cape": 1, &"pack_basket": 1})
	for slot in _player.inventory.size():
		if _player.inventory.stack_at(slot) != null and _player.inventory.stack_at(slot).item.is_clothing():
			_player.actions.use_slot(slot)
	_ui.open(GameUI.Screen.INVENTORY)
	await _frames(4)
	await _snap("worn_pack")
	_ui.open(GameUI.Screen.NONE)
	_player.reads_devices = false
	_ui.visible = false
	await _frames(6)
	await _snap("worn_back")
	_player.camera_rig.yaw = _player.facing() + PI - 0.5
	await _frames(6)
	await _snap("worn_front")
	_player.camera_rig.yaw = _player.facing() + PI * 0.5
	_player.input.move = Vector2(1, 0)
	await _frames(12)
	await _snap("worn_run")
	_player.input.clear()
	_ui.visible = true


func _scene_boulder() -> void:
	await _start()
	_have({&"stone_pickaxe": 1, &"stone_axe": 1, &"stone_knife": 1})
	var boulder := _nearest(&"boulder")
	_stand_by(boulder, boulder.bulk() + 0.9)
	await _frames(8)
	_player.camera_rig.yaw += 0.5
	_player.input.interact_held = true
	await _frames(17)
	await _snap("boulder")
	_player.input.clear()
	_game.world.mark_harvested(boulder)
	await _frames(6)
	await _snap("rubble")
	_have({&"campfire_kit": 1})
	for slot in Player.QUICK_SLOTS:
		if _player.inventory.stack_at(slot) != null and _player.inventory.stack_at(slot).item.places != null:
			_player.select_slot(slot)
	_player.camera_rig.pitch = -0.4
	await _frames(6)
	await _snap("placing")


func _scene_dusk() -> void:
	await _start()
	_game.world.clock.total_minutes = 19.35 * 60.0
	_player.survival.hunger = 38.0
	_player.survival.thirst = 17.0
	await _frames(12)
	await _snap("dusk")


func _scene_night() -> void:
	await _start()
	_game.world.clock.total_minutes = 23.5 * 60.0
	await _frames(12)
	await _renew_sky()
	await _snap("night")


func _scene_forest() -> void:
	await _start()
	var deepest: PlacedResource
	for resource in _game.world.all_resources():
		var at := resource.transform.origin
		if resource.definition.id == &"fern" and _game.world.sampler.cover(at.x, at.z, at.y).r > 0.85:
			deepest = resource
			break
	_stand_by(deepest, 2.5)
	_game.world.clock.total_minutes = 10.0 * 60.0
	await _frames(14)
	await _snap("forest")


func _scene_swim() -> void:
	await _start()
	var lake := _game.world.sampler.lake_centre
	_player.place_at(Vector3(lake.x, _game.world.water_level_at(lake.x, lake.y) - 1.2, lake.y), 0.0)
	_player.input.move = Vector2(0, -1)
	await _frames(44)
	await _snap("swim")
	_player.input.clear()


func _scene_pause() -> void:
	await _start()
	_ui.open(GameUI.Screen.PAUSE)
	await _frames(4)
	await _snap("pause")
	_ui.open(GameUI.Screen.SETTINGS)
	await _frames(4)
	await _snap("settings")
	_game.save_game(1)
	_game.save_game(3)
	_ui.open(GameUI.Screen.SLOTS)
	await _frames(4)
	await _snap("slots")


func _scene_console() -> void:
	await _start()
	_ui.open(GameUI.Screen.CONSOLE)
	_ui._console._submit("info")
	_ui._console._submit("give log 3")
	await _frames(3)
	await _snap("console")
	_ui.open(GameUI.Screen.NONE)
	_player.reads_devices = false


func _scene_death() -> void:
	await _start()
	_player.survival.damage(500.0, "You starved")
	await _frames(56)
	await _snap("death")


func _scene_menu() -> void:
	var menu := (load(Session.MENU_SCENE) as PackedScene).instantiate() as MainMenu
	add_child(menu)
	await _frames(5)
	await _snap("menu")
	menu._open_slots(SlotsPanel.Purpose.NEW_GAME)
	menu._on_slot_picked(1)
	await _frames(4)
	await _snap("new_game")
	menu.queue_free()


## Every page of the settings over the main menu, then with the biggest text and strong
## contrast, and the controls with other keys.
func _scene_settings() -> void:
	var menu := (load(Session.MENU_SCENE) as PackedScene).instantiate() as MainMenu
	add_child(menu)
	menu._open_settings()
	for page: SettingsPanel.Page in SettingsPanel.TITLES:
		menu._settings.show_page(page)
		await _frames(4)
		await _snap_flat("settings_%d" % page)
	menu._settings.show_page(SettingsPanel.Page.KEYS)
	(menu._settings.keys._caps[&"jump"][0] as Button).pressed.emit()
	await _frames(3)
	await _snap_flat("settings_wait")
	menu._settings.keys.stop_waiting()
	Settings.change_key(&"jump", InputActions.from_text("key:%d" % KEY_E))
	Settings.write(&"text_size", 2)
	Settings.write(&"strong_contrast", true)
	for page: SettingsPanel.Page in [SettingsPanel.Page.KEYS, SettingsPanel.Page.HELP, SettingsPanel.Page.CONTROLS]:
		menu._settings.show_page(page)
		await _frames(4)
		await _snap_flat("settings_big_%d" % page)
	menu._settings.visible = false
	menu._controls.open()
	await _frames(4)
	await _snap_flat("settings_help_big")
	Settings.write(&"text_size", 0)
	Settings.write(&"strong_contrast", false)
	menu._controls.open()
	await _frames(4)
	await _snap_flat("settings_help")
	menu._controls.open(true)
	await _frames(4)
	await _snap_flat("settings_help_pad")
	Settings.reset_keys()
	menu.queue_free()


## The difficulty at the start of a world, and the new-game screen that knows about it.
func _scene_difficulty() -> void:
	var menu := (load(Session.MENU_SCENE) as PackedScene).instantiate() as MainMenu
	add_child(menu)
	menu._open_slots(SlotsPanel.Purpose.NEW_GAME)
	menu._on_slot_picked(1)
	menu._new_game.visible = false
	menu._difficulty.open("settler", {})
	await _frames(4)
	await _snap_flat("difficulty_usual")
	menu._difficulty.open("hardened", {&"needs": 0.5, &"hunters": 0.0, &"spoiling": 0.0, &"wear": 2.0})
	await _frames(4)
	await _snap_flat("difficulty_own")
	menu._difficulty.closed.emit()
	await _frames(4)
	await _snap_flat("difficulty_new_game")
	Settings.write(&"text_size", 2)
	menu._new_game.visible = false
	menu._difficulty.open("hardened", {&"needs": 0.5})
	await _frames(4)
	await _snap_flat("difficulty_big")
	Settings.write(&"text_size", 0)
	menu.queue_free()


## Playing with captions, the biggest text, strong contrast and a dot, then with help for
## colours that look alike.
func _scene_comfort() -> void:
	await _start()
	Settings.write(&"captions", true)
	Settings.write(&"centre_dot", true)
	_stand_by(_nearest(&"berry_bush"), 1.6)
	_player.camera_rig.pitch = -0.25
	await _frames(8)
	var eye := _player.camera_rig.camera.global_transform
	Sounds.play_at(&"wolf_howl", eye.origin + eye.basis.z * 30.0)
	Sounds.play_at(&"owl", eye.origin + eye.basis.x * 20.0)
	Sounds.play_flat(&"thunder_far")
	await _frames(2)
	await _snap("comfort_words")
	for kind in 4:
		Settings.write(&"colour_help", kind)
		await _frames(2)
		await _snap("comfort_colour_%d" % kind)
	Settings.write(&"colour_help", 0)
	Settings.write(&"text_size", 2)
	Settings.write(&"strong_contrast", true)
	await _frames(3)
	await _snap("comfort_big")
	_ui.open(GameUI.Screen.INVENTORY)
	await _frames(3)
	await _snap("comfort_pack")
	_ui.open_crafting(null)
	await _frames(3)
	await _snap("comfort_craft")
	for key: StringName in [&"captions", &"centre_dot", &"text_size", &"strong_contrast"]:
		Settings.write(key, Settings.DEFAULTS[key])


## The largest interface size with every place in the queue taken and a tool missing.
func _scene_credits() -> void:
	var menu := (load(Session.MENU_SCENE) as PackedScene).instantiate() as MainMenu
	get_tree().root.add_child(menu)
	await _frames(3)
	menu._open_credits()
	await _frames(4)
	await _snap_flat("credits_top")
	menu._credits._text.scroll_to_line(400)
	await _frames(3)
	await _snap_flat("credits_far")
	get_window().size = Vector2i(800, 600)
	await _frames(4)
	await _snap_flat("credits_small")
	menu.queue_free()


## The controls from the menu and in play, and the card for someone new.
func _scene_help() -> void:
	await _start()
	await _frames(4)
	_ui.open_controls()
	await _frames(3)
	await _snap_flat("help_keys")
	_ui._controls.show_page(ControlsPanel.Page.CONTROLLER)
	await _frames(3)
	await _snap_flat("help_pad")
	_ui._controls.show_page(ControlsPanel.Page.FIRST_DAY)
	await _frames(3)
	await _snap_flat("help_day")
	_ui.open(GameUI.Screen.PAUSE)
	await _frames(3)
	await _snap_flat("help_pause")
	_ui.open(GameUI.Screen.NONE)
	_player.inventory.take(1)
	_player.inventory.add(Session.catalogue.find(&"campfire_kit"), 1)
	_player.select_slot(1)
	await _frames(4)
	await _snap("help_hand")


func _scene_full() -> void:
	await _start()
	get_window().content_scale_factor = 1.4
	_have({&"stick": 30, &"stone": 16, &"plant_fibre": 30, &"cord": 9, &"stone_flake": 6, &"log": 4})
	for i in CraftingQueue.JOB_LIMIT:
		_player.crafting.add(Session.recipes.find([&"firewood", &"stone_knife", &"cord", &"torch", &"cord", &"stone_flake"][i]), 1, _player.inventory)
	for slot in _player.inventory.size():
		if _player.inventory.stack_at(slot) != null and _player.inventory.stack_at(slot).item.max_durability > 0:
			_player.inventory.take(slot)
	_ui.open_crafting(null)
	await _frames(14)
	await _snap("full")
	_ui.open(GameUI.Screen.INVENTORY)
	await _frames(5)
	await _snap("full_pack")
	_ui.open(GameUI.Screen.NONE)
	_player.reads_devices = false
	await _frames(5)
	await _snap("full_hud")
	get_window().content_scale_factor = 1.0


func _hold(id: StringName) -> void:
	_have({id: 1})
	for slot in Player.QUICK_SLOTS:
		if _player.inventory.stack_at(slot) != null and _player.inventory.stack_at(slot).item.id == id:
			_player.select_slot(slot)


## A free camera at a place in the first building's own grid.
func _film(eye: Camera3D, from: Vector3, to: Vector3) -> void:
	var frame := _game.buildings.buildings[0].frame
	eye.global_position = frame * from
	eye.look_at(frame * to)
	eye.make_current()


## In open ground, with a hut of the given kind.
func _raise(kind: String) -> void:
	await _start()
	_game.world.clock.total_minutes = 9.5 * 60.0
	CheatCommands.new(_game).run("build " + kind)
	await _frames(8)


func _scene_hut() -> void:
	await _hut_views("hut")


## Wall seams from close by.
func _scene_seam() -> void:
	await _raise("stone_hut")
	var eye := Camera3D.new()
	add_child(eye)
	_ui.visible = false
	_film(eye, Vector3(4.2, 2.0, -3.0), Vector3(2.4, 1.4, 0.0))
	await _frames(3)
	await _snap("seam")
	_film(eye, Vector3(7.2, 1.4, 6.2), Vector3(4.6, 1.0, 4.2))
	await _frames(3)
	await _snap("seam_corner")


## Holding the mallet: a plan that fits, one that does not, and what would fall.
func _scene_build() -> void:
	await _start()
	_game.world.clock.total_minutes = 9.5 * 60.0
	_hold(&"mallet")
	_have({&"log": 5, &"stone": 14, &"boards": 26, &"stick": 14, &"reed": 20, &"cord": 6})
	_player.camera_rig.pitch = -0.35
	_player.camera_rig.yaw += PI * 0.6
	await _frames(20)
	await _snap("build")
	_player.builder.build()
	await _frames(24)
	_player.builder.choose(_game.buildings.find_part(&"wall"))
	await _frames(10)
	await _snap("build_wall")
	_ui.open_building()
	await _frames(5)
	await _snap("build_menu")
	_ui.open(GameUI.Screen.NONE)
	_player.reads_devices = false


## What is offered to somebody who looks at a wall, at the floor, and at the edge of a higher floor.
func _scene_walls() -> void:
	await _start()
	_game.world.clock.total_minutes = 10.0 * 60.0
	_hold(&"mallet")
	_have({&"boards": 40, &"stick": 20, &"cord": 8})
	var at := _player.global_position
	var top := -INF
	for i in 81:
		top = maxf(top, _game.world.height_at(at.x + (i % 9 - 4) * 0.9, at.z + (floorf(i / 9.0) - 4.0) * 0.9))
	var house := Building.new(Vector3(at.x - 3.6, top + 0.1, at.z - 2.4), 0.0)
	for x in 3:
		for z in 2:
			Huts.add(house, &"foundation", x, int(x == 2), z)
	for edge: Vector4i in [Vector4i(0, 0, 0, 0), Vector4i(1, 0, 0, 0), Vector4i(0, 0, 0, 1)]:
		Huts.add(house, &"wall", edge.x, edge.y, edge.z, edge.w)
	_game.buildings.add(house)
	_game.buildings.focus_on(at)
	_player.builder.choose(_game.buildings.find_part(&"wall"))
	for view: Array in [["walls_top", Vector3(1.2, 0.05, 3.4), Vector3(1.2, 1.5, 0.0)], ["walls_floor", Vector3(1.2, 0.05, 1.2), Vector3(1.2, 0.0, 4.5)],
			["walls_step", Vector3(6.4, 1.25, 3.4), Vector3(4.8, 1.0, 3.6)]]:
		_player.place_at(house.frame * (view[1] as Vector3), 0.0)
		await _frames(6)
		for i in 3:
			var away: Vector3 = house.frame * (view[2] as Vector3) - _player.builder._eye()
			_player.camera_rig.yaw = atan2(-away.x, -away.z)
			_player.camera_rig.pitch = atan2(away.y, Vector2(away.x, away.z).length())
			await _frames(3)
		_player.face_towards(house.frame * (view[2] as Vector3))
		await _frames(8)
		await _snap(view[0])


func _scene_doomed() -> void:
	await _raise("hut")
	_have({&"cut_stone": 9})
	_hold(&"mallet")
	_player.builder.choose(_game.buildings.find_part(&"stone_wall"))
	_player.camera_rig.yaw = _player.facing() - 0.22
	_player.camera_rig.pitch = -0.05
	_player.place_at(_player.global_position + Basis(Vector3.UP, _player.facing()) * Vector3(0, 0.2, -1.6), _player.facing())
	await _frames(12)
	await _snap("doomed_before")
	var ahead := Basis(Vector3.UP, _player.facing())
	_game.buildings.load_data([])
	var spot := _player.global_position + ahead * Vector3(-1.2, 0.3, -4.6)
	var frame := Building.new(spot, _player.facing())
	for part: Array in [[&"foundation", 0, 0, 0, 0], [&"wall", 0, 0, 1, 0], [&"floor", 0, 2, 0, 0], [&"half_wall", 0, 2, 1, 0], [&"half_wall", 0, 2, 0, 1]]:
		Huts.add(frame, part[0], part[1], part[2], part[3], part[4])
	_game.buildings.add(frame)
	_game.buildings.focus_on(_player.global_position)
	_player.camera_rig.yaw = _player.facing()
	await _frames(8)
	_player.builder.take_down()
	await _frames(4)
	await _snap("doomed")


## Pressed against a wall, seen from its other side: nothing may stick through.
func _scene_press() -> void:
	await _start()
	_game.world.clock.total_minutes = 10.0 * 60.0
	var base := _player.global_position
	_ui.visible = false
	_game.grass.visible = false
	var house := Building.new(base + Vector3(-3.6, 0.4, -7.0), 0.0)
	for x in 3:
		for z in 2:
			Huts.add(house, &"foundation", x, 0, z)
	for x in 3:
		Huts.add(house, [&"wall", &"stone_wall", &"half_wall"][x], x, 0, 1, 0)
	_game.buildings.add(house)
	_game.buildings.focus_on(base)
	var eye := Camera3D.new()
	add_child(eye)
	var things: Array[StringName] = [&"", &"spear", &"stone_axe"]
	for i in 3:
		_hold(things[i]) if i > 0 else _player.select_slot(7)
		for x in 2:
			_player.place_at(house.frame * Vector3(x * 2.4 + 1.2, 0.05, 3.6), 0.0)
			_player.camera_rig.yaw = 0.0
			await _frames(2)
			_player.input.move = Vector2(0.0, -1.0)
			await _frames(14)
			_player.input.move = Vector2.ZERO
			await _frames(6)
			eye.current = true
			# From the far side and from above, so that both sides of the wall show.
			eye.look_at_from_position(house.frame * Vector3(x * 2.4 + 2.5, 2.9, 0.5), house.frame * Vector3(x * 2.4 + 1.2, 1.2, 2.5))
			await _snap("press_%d%d" % [i, x])


## Taking away again: the hint on furniture, on a fire that burns, on a wall with the mallet,
## the menu, and the mode where a click takes down.
func _scene_apart() -> void:
	await _raise("hut")
	var at := _player.global_position
	var ahead := Basis(Vector3.UP, _player.facing())
	_player.place_at(at + ahead * Vector3(4.5, 0.2, 1.0), _player.facing())
	await _frames(4)
	at = _player.global_position
	var definition := load("res://data/stations/chest.tres") as StationDefinition
	var spot := at + ahead * Vector3(0.0, 0.0, -1.7)
	var chest := _game.stations.place(definition, Vector3(spot.x, _game.world.height_at(spot.x, spot.z), spot.z), _player.facing())
	_player.camera_rig.yaw = _player.facing()
	_player.camera_rig.pitch = -0.35
	await _frames(10)
	await _snap("apart_chest")
	chest.state.storage.add(Session.catalogue.find(&"stick"), 3)
	await _frames(6)
	await _snap("apart_full")
	_have({&"boards": 6})
	_hold(&"mallet")
	_player.builder.start_removing()
	chest.state.storage.take(0, 3)
	await _frames(8)
	await _snap("apart_chest_red")


## The same for parts of a house.
func _scene_apart_house() -> void:
	await _raise("hut")
	_have({&"boards": 6})
	_hold(&"mallet")
	_player.builder.choose(_game.buildings.find_part(&"wall"))
	_player.camera_rig.yaw = _player.facing() - 0.22
	_player.camera_rig.pitch = -0.05
	_player.place_at(_player.global_position + Basis(Vector3.UP, _player.facing()) * Vector3(0, 0.2, -1.6), _player.facing())
	await _frames(12)
	await _snap("aparthouse_wall")
	_player.builder.start_removing()
	await _frames(8)
	await _snap("aparthouse_red")
	_player.builder.take_down()
	await _frames(4)
	await _snap("aparthouse_ask")


## Everything as somebody with a phone sees it: RES=1200x540 for the long ones, 960x540 for others.
func _start_touch(interface: float = 1.3) -> void:
	await _start()
	for key: StringName in [&"touch", &"touch_size", &"touch_strength", &"touch_mirrored", &"touch_places"]:
		Settings.put(key, Settings.DEFAULTS[key])
	Settings.write(&"hud_scale", interface)
	_finger(5, Vector2(700, 200), true)
	await _frames(2)
	_finger(5, Vector2(700, 200), false)
	await _frames(3)


func _finger(index: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = down
	Input.parse_input_event(event)


func _slide(index: int, from: Vector2, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = to
	event.relative = to - from
	Input.parse_input_event(event)


func _scene_touch() -> void:
	await _start_touch()
	_have({&"stone_hatchet": 1, &"wild_berries": 9, &"stick": 6, &"mallet": 1, &"boards": 12, &"plant_fibre": 5})
	_stand_by(_nearest(&"berry_bush"), 1.5)
	var window := Vector2(get_window().size)
	_finger(0, window * Vector2(0.14, 0.72), true)
	_slide(0, window * Vector2(0.14, 0.72), window * Vector2(0.17, 0.60))
	await _frames(20)
	await _snap("touch_gather")
	_finger(0, window * Vector2(0.17, 0.60), false)
	_player.builder.take_mallet()
	await _frames(12)
	await _snap("touch_mallet")
	Settings.write(&"touch_mirrored", true)
	await _frames(4)
	await _snap("touch_mirrored")
	Settings.write(&"touch_mirrored", false)
	Settings.write(&"hud_scale", 1.0)


## The screens at the size of a phone.
func _scene_touch_screens() -> void:
	await _start_touch(1.45 if get_window().size.x < 1000 else 1.3)
	_have({&"stone_hatchet": 1, &"wild_berries": 9, &"stick": 6, &"mallet": 1, &"boards": 12, &"plant_fibre": 5})
	for shown: Array in [[GameUI.Screen.INVENTORY, "pack"], [GameUI.Screen.MAP, "map"], [GameUI.Screen.PAUSE, "pause"], [GameUI.Screen.CONTROLS, "controls"], [GameUI.Screen.GUIDE, "guide"], [GameUI.Screen.SETTINGS, "settings"]]:
		_ui.open(shown[0])
		if shown[0] == GameUI.Screen.SETTINGS:
			(_ui.get(&"_settings") as SettingsPanel).show_page(SettingsPanel.Page.TOUCH)
		await _frames(5)
		await _snap_flat("touch_screen_" + str(shown[1]))
	(_ui.get(&"_settings") as SettingsPanel).arrange_buttons()
	await _frames(4)
	await _snap_flat("touch_screen_arrange")
	(_ui.get(&"_settings") as SettingsPanel).step_back()
	_ui.open(GameUI.Screen.NONE)
	_ui.open_crafting(null)
	await _frames(5)
	await _snap_flat("touch_screen_crafting")
	_ui.open_building()
	await _frames(5)
	await _snap_flat("touch_screen_building")
	Settings.write(&"hud_scale", 1.0)


## The build menu with taking down chosen.
func _scene_apart_menu() -> void:
	await _start()
	_have({&"mallet": 1, &"boards": 6, &"stick": 9})
	_ui.open_building()
	await _frames(4)
	await _snap_flat("apartmenu_wall")
	(_ui.get(&"_building").get(&"_remove") as Button).grab_focus()
	await _frames(4)
	await _snap_flat("apartmenu_remove")


## Roofs of all kinds from outside, and one half finished with the rest of the plan shown.
func _scene_roofs() -> void:
	await _roof_row(0, 2)


## Ridges between two cells and in the middle of one, from close by and against the light.
func _scene_ridges() -> void:
	await _start()
	_game.world.clock.total_minutes = 10.0 * 60.0
	var base := _player.global_position
	var ahead := Basis(Vector3.UP, _player.facing())
	var eye := Camera3D.new()
	add_child(eye)
	_ui.visible = false
	_game.grass.visible = false
	for i in 2:
		_game.buildings.load_data([])
		var rows: Array = [["##", "##"], ["###", "###", "###"]][i]
		var house := Building.new(base + ahead * Vector3(-3.0, 0.5, -10.0), _player.facing() + 0.6)
		_wall_in(house, rows)
		var roof := RoofPlan.over(house, Huts.part(&"roof"), Vector3i(0, 2, 0), 0)
		for round_ in 4:
			for piece in roof.open_pieces(house):
				if house.problem_with(piece).is_empty():
					house.put(piece)
		for gable in _player.builder._planner.open_gables(house):
			house.put(gable)
		_game.buildings.add(house)
		_game.buildings.focus_on(base)
		eye.current = true
		var wide := rows.size() * 2.4
		for side in 2:
			eye.look_at_from_position(house.frame * Vector3(-3.4 if side == 0 else wide + 3.4, 5.4, wide + 2.6), house.frame * Vector3(wide * 0.5, 3.1, wide * 0.5))
			await _frames(3)
			await _snap("ridges_%d%d" % [i, side])


## The other half. One run of all is too much for the memory of software drawing.
func _scene_roofs_more() -> void:
	await _roof_row(2, 5)


func _roof_row(first: int, end: int) -> void:
	await _start()
	_game.world.clock.total_minutes = 10.0 * 60.0
	var base := _player.global_position
	var ahead := Basis(Vector3.UP, _player.facing())
	var eye := Camera3D.new()
	add_child(eye)
	_ui.visible = false
	var houses: Array[Array] = [[["###", "###", "###", "###"], 0], [["###", "###", "###", "###"], 1], [["##..", "##..", "####", "####"], 0], [["..#..", "#####", "#####", "..#.."], 0], [["##", "##"], 3]]
	for i in range(first, end):
		_game.buildings.load_data([])
		var rows: Array = houses[i][0]
		var house := Building.new(base + ahead * Vector3((rows[0] as String).length() * -1.2, 0.5, -14.0), _player.facing())
		_wall_in(house, rows)
		var roof := RoofPlan.over(house, Huts.part(&"roof"), Vector3i((rows[0] as String).find("#"), 2, 0), houses[i][1])
		for round_ in 4:
			for piece in roof.open_pieces(house):
				if house.problem_with(piece).is_empty():
					house.put(piece)
		for gable in _player.builder._planner.open_gables(house):
			house.put(gable)
		_game.buildings.add(house)
		_game.buildings.focus_on(base)
		eye.current = true
		eye.look_at_from_position(house.frame * Vector3(-5.0, 6.5, rows.size() * 2.4 + 5.5), house.frame * Vector3((rows[0] as String).length() * 1.2, 2.4, rows.size() * 1.0))
		_game.grass.visible = false
		await _frames(4)
		await _snap("roofs_%d" % i)


## A roof planned from inside, and its first piece going up.
func _scene_thatch() -> void:
	await _start()
	_game.world.clock.total_minutes = 10.0 * 60.0
	var base := _player.global_position
	var ahead := Basis(Vector3.UP, _player.facing())
	var plan := Building.new(base + ahead * Vector3(-3.6, 0.5, -3.6), _player.facing())
	_wall_in(plan, ["###", "###", "###"])
	_game.buildings.add(plan)
	_game.buildings.focus_on(base)
	_hold(&"mallet")
	_have({&"stick": 30, &"reed": 40, &"cord": 9})
	_player.builder.choose(Huts.part(&"roof"))
	_player.place_at(plan.frame * Vector3(3.6, 0.05, 5.6), _player.facing())
	_player.camera_rig.yaw = _player.facing()
	_player.camera_rig.pitch = 0.42
	await _frames(12)
	await _snap("thatch_plan")
	_player.builder.build()
	await _frames(34)
	await _snap("thatch_first")


func _wall_in(house: Building, rows: Array) -> void:
	for z in rows.size():
		for x in (rows[z] as String).length():
			if rows[z][x] == "#":
				Huts.add(house, &"foundation", x, 0, z)
	for z in rows.size():
		for x in (rows[z] as String).length():
			for way in (4 if rows[z][x] == "#" else 0):
				if house.floor_at(BuildingGrid.ahead(Vector3i(x, 0, z), way)) == null:
					var at := BuildingGrid.edge(Vector3i(x, 0, z), way)
					Huts.add(house, &"window_wall" if (x + z) % 3 == 1 else &"wall", at.x, at.y, at.z, at.w, 1 if way in [0, 3] else 0)


## Stairs, an upper floor, fences and open doors, with the player walking through.
func _scene_tower() -> void:
	await _start()
	_game.world.clock.total_minutes = 10.0 * 60.0
	var tower := Building.new(_player.global_position + Basis(Vector3.UP, _player.facing()) * Vector3(-3.6, 0.35, -8.0), _player.facing())
	var parts: Array[Array] = []
	for x in 3:
		for z in 2:
			parts.append([&"stone_foundation", x, 0, z, 0])
	for x in 3:
		parts.append([&"stone_wall" if x != 1 else &"stone_doorway", x, 0, 2, 0])
		parts.append([&"stone_wall", x, 0, 0, 0])
	for z in 2:
		parts.append([&"stone_wall", 0, 0, z, 1])
		parts.append([&"stone_window_wall", 3, 0, z, 1])
	parts.append([&"door", 1, 0, 2, 0])
	parts.append([&"stairs", 0, 0, 0, 0, 3])
	parts.append([&"stairs", 1, 1, 0, 0, 3])
	for cell: Array in [[2, 0], [0, 1], [1, 1], [2, 1]]:
		parts.append([&"floor", cell[0], 2, cell[1], 0])
	for x in 3:
		parts.append([&"half_wall", x, 2, 0, 0])
	for z in 2:
		parts.append([&"half_wall", 3, 2, z, 1])
	for step in parts:
		var problem := Huts.add(tower, step[0], step[1], step[2], step[3], step[4], step[5] if step.size() > 5 else 0)
		if not problem.is_empty():
			print("%s ms: %s" % [step, problem])
	_game.buildings.add(tower)
	_game.buildings.focus_on(_player.global_position)
	for x in 3:
		var plan := _player.builder._planner.plan(_game.buildings.find_part(&"fence"), tower.frame * Vector3(1.2 + 2.4 * x, 1.6, 9.5), Vector3(0, -1, 0), _player.global_position, 0)
		if plan.problem.is_empty():
			_game.buildings.place(plan)
		else:
			print("fence ms: " + plan.problem)
	await _frames(4)
	var door := tower.parts().filter(func(placed: PlacedPart) -> bool: return placed.part.id == &"door")[0] as PlacedPart
	_game.buildings.toggle_door(tower, door, tower.frame * Vector3(3.6, 1.0, 8.0))
	await _frames(14)
	var eye := Camera3D.new()
	add_child(eye)
	_film(eye, Vector3(9.5, 3.4, 12.0), Vector3(3.4, 1.4, 3.0))
	var key := InputEventJoypadButton.new()
	key.button_index = JOY_BUTTON_LEFT_SHOULDER
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(3)
	_hold(&"mallet")
	await _frames(4)
	await _snap("tower")
	_film(eye, Vector3(4.6, 1.7, 7.4), Vector3(3.2, 1.1, 3.0))
	await _snap("tower_door")
	# From the foot of the stairs to the top.
	var across := _player.facing() - PI * 0.5
	_player.place_at(tower.frame * Vector3(0.35, 0.1, 1.2), across)
	_player.camera_rig.yaw = across
	_player.input.move = Vector2(0, -1)
	await _frames(24)
	_player.input.clear()
	await _frames(6)
	print("after the stairs, ms: %s" % (tower.frame.affine_inverse() * _player.global_position))
	_ui.visible = false
	_film(eye, Vector3(6.6, 4.6, 6.4), Vector3(1.6, 2.2, 1.0))
	await _snap("tower_top")
	_film(eye, Vector3(4.6, 1.7, 4.2), Vector3(0.6, 1.2, 1.0))
	await _snap("tower_stairs")
	_film(eye, Vector3(5.6, 4.2, 3.6), Vector3(4.4, 2.4, 1.6))
	await _snap("tower_hole")
	_film(eye, Vector3(8.0, 2.4, 13.0), Vector3(3.6, 0.6, 9.0))
	await _snap("tower_fence")


func _scene_stone_hut() -> void:
	await _hut_views("stone_hut")


func _hut_views(kind: String) -> void:
	await _raise(kind)
	await _snap(kind)
	var eye := Camera3D.new()
	add_child(eye)
	_ui.visible = false
	for view: Array in [["_front", Vector3(-2.6, 2.0, 9.5), Vector3(2.2, 1.6, 2.4)], ["_back", Vector3(8.5, 3.2, -4.5), Vector3(2.2, 1.6, 2.4)], ["_roof", Vector3(6.6, 5.6, 6.6), Vector3(2.4, 2.6, 2.4)], ["_inside", Vector3(4.4, 1.6, 4.4), Vector3(0.6, 1.3, 0.8)]]:
		_film(eye, view[1], view[2])
		await _frames(3)
		await _snap(kind + view[0])
	eye.queue_free()
	_player.camera_rig.camera.make_current()
	_ui.visible = true


## Everyday life in a hut: the furniture, its screens and the night.
func _scene_home() -> void:
	await _furnish()
	var eye := Camera3D.new()
	add_child(eye)
	_ui.visible = false
	_player.visible = false
	_player.place_at(_game.buildings.buildings[0].frame * Vector3(1.4, 0.1, 3.4), 0.0)
	await _frames(30)
	_film(eye, Vector3(4.45, 1.75, 4.4), Vector3(0.9, 0.5, 0.9))
	await _frames(3)
	await _snap("home_day")
	_film(eye, Vector3(0.4, 1.75, 0.4), Vector3(4.0, 0.6, 4.0))
	await _frames(3)
	await _snap("home_day_b")
	_game.world.clock.total_minutes = 23.0 * 60.0
	_game.stations.advance()
	for station in _game.stations.all():
		if station.state.definition.burns:
			station.state.fuel_minutes = 300.0
			station.state.light()
			station.settle()
	await _frames(8)
	await _renew_sky()
	_film(eye, Vector3(4.45, 1.75, 4.4), Vector3(0.9, 0.5, 0.9))
	await _frames(3)
	await _snap("home_night")
	_film(eye, Vector3(-3.0, 1.9, 9.0), Vector3(2.2, 1.4, 2.4))
	await _frames(3)
	await _snap("home_night_out")
	eye.queue_free()


func _furnish() -> void:
	await _raise("hut")
	var hut := _game.buildings.buildings[0]
	for thing: Array in [["bed", 0.75, 1.35, 0.0], ["chest", 2.2, 0.5, 0.0], ["workbench", 3.6, 0.55, 0.0], ["storage_basket", 4.3, 1.5, 0.3], ["drying_rack", 4.3, 3.3, PI * 0.5], ["campfire", 2.5, 2.5, 0.0]]:
		var station := _game.stations.place(load("res://data/stations/%s.tres" % thing[0]) as StationDefinition, hut.frame * Vector3(thing[1], 0.0, thing[2]), hut.frame.basis.get_euler().y + thing[3])
		if thing[0] == "drying_rack":
			_have({&"wild_berries": 10})
			station.state.queue.add(Session.recipes.find(&"dried_berries"), 1, _player.inventory)
	await _frames(4)


func _scene_home_screens() -> void:
	await _furnish()
	_have({&"stick": 9, &"stone": 8, &"boards": 14, &"cord": 6, &"log": 3, &"reed": 25, &"stone_axe": 1})
	for station in _game.stations.all():
		var id := station.state.definition.id
		if id not in [&"chest", &"workbench", &"bed", &"drying_rack"]:
			continue
		if id == &"chest":
			for pair: Array in [[&"stone", 33], [&"cut_stone", 12], [&"dried_berries", 9], [&"nettle_tea", 2], [&"boards", 41], [&"torch", 1]]:
				station.state.storage.add(Session.catalogue.find(pair[0]), pair[1])
		if id == &"bed":
			_player.survival.rest = 34.0
			_game.world.clock.total_minutes = 22.0 * 60.0
		_ui.use_station(station)
		await _frames(4)
		if id == &"chest":
			_ui._storage._on_chosen(StoragePanel.CHEST)
			await _frames(2)
		await _snap("screen_" + id)
	_ui.open(GameUI.Screen.NONE)
	_game.sleeper.begin(1.0)
	await _frames(16)
	await _snap("screen_asleep")


## The building card and the largest interface size.
func _scene_big() -> void:
	await _raise("hut")
	get_window().content_scale_factor = 1.4
	_hold(&"mallet")
	_player.builder.choose(_game.buildings.find_part(&"stone_window_wall"))
	await _frames(12)
	await _snap("big_card")
	_ui.open(GameUI.Screen.BUILDING)
	await _frames(4)
	await _snap("big_build")
	_ui._station = _game.stations.place(load("res://data/stations/chest.tres") as StationDefinition, _player.actions.placement_spot(), 0.0)
	_ui.open(GameUI.Screen.STORAGE)
	await _frames(4)
	await _snap("big_chest")
	get_window().content_scale_factor = 1.0


## Everything new lying on the ground, then a place where nothing can stand.
func _scene_ground() -> void:
	await _start()
	var things: Array[StringName] = [&"reed_cape", &"campfire_kit", &"pack_basket", &"reed_hat", &"stone_axe", &"torch",
		&"firewood", &"wooden_bowl", &"hearty_stew", &"reed_root", &"cord", &"stone_flake"]
	var spot := _player.actions.placement_spot()
	var side := Basis(Vector3.UP, _player.facing()).x
	var ahead := Vector3(side.z, 0, -side.x)
	for i in things.size():
		var at := spot + side * ((i % 4) * 0.7 + 0.7) + ahead * (floorf(i / 4.0) * 0.7 - 0.6)
		at.y = _game.world.height_at(at.x, at.z) + 0.05
		_game.pickups.drop(ItemStack.new(Session.catalogue.find(things[i]), 1), at, i * 0.7)
	_player.camera_rig.pitch = -0.55
	await _frames(24)
	await _snap("ground")
	var tree := _nearest(&"fir")
	_stand_by(tree, 1.6)
	_have({&"campfire_kit": 1})
	for slot in Player.QUICK_SLOTS:
		if _player.inventory.stack_at(slot) != null and _player.inventory.stack_at(slot).item.places != null:
			_player.select_slot(slot)
	_player.camera_rig.yaw += 0.8
	_player.camera_rig.pitch = -0.4
	await _frames(8)
	await _snap("blocked")


# ---- milestone 5


## In open country near the start, looking at flat ground with room for animals.
func _on_the_heath(hour: String = "9:30") -> void:
	await _start()
	_game.world.clock.advance_minutes(fposmod(hour.split(":")[0].to_int() * 60 + hour.split(":")[1].to_int() - _game.world.clock.hour() * 60.0, 1440.0))
	_game.sleeper.is_asleep = false
	# Flat and open, on the island of the seed that all pictures use.
	var spot := Vector2(194.0943, 34.2543)
	_player.place_at(Vector3(spot.x, _game.world.height_at(spot.x, spot.y) + 0.1, spot.y), 0.6)
	_player.camera_rig.yaw = 0.6
	_player.camera_rig.pitch = -0.1
	_game.world.focus_on(_player.global_position)
	_game.wildlife.start_afresh()
	await _frames(10)
	for herd in _game.wildlife.herds.duplicate():
		_game.wildlife._hide(herd)
	_game.wildlife._look_wait = 1e9
	await _renew_sky()


func _bring(id: StringName, ahead: float, side: float, size: int, turn: float = 1.2) -> Array[Animal]:
	var at := _player.global_position + Basis(Vector3.UP, _player.camera_rig.yaw) * Vector3(side, 0.0, -ahead)
	var herd := _game.wildlife.summon(id, at, size)
	var i := 0
	for animal in herd.members:
		animal._yaw = _player.camera_rig.yaw + turn + sin(i * 2.7) * 0.8
		i += 1
	return herd.members


func _take_only(id: StringName, more: Dictionary = {}) -> void:
	for slot in _player.inventory.size():
		_player.inventory.take(slot)
	_player.inventory.add(Session.catalogue.find(id), 1)
	for other: StringName in more:
		_player.inventory.add(Session.catalogue.find(other), more[other])
	_player.select_slot(0)
	await _frames(6)


func _scene_deer() -> void:
	await _on_the_heath("8:00")
	_game.wildlife.presence.is_dead = true
	_bring(&"deer", 13.0, 1.5, 4)
	await _frames(16)
	await _snap("deer")


func _scene_boars() -> void:
	await _on_the_heath("18:00")
	_bring(&"boar", 8.0, 0.8, 3, 0.6)
	await _frames(14)
	await _snap("boars")


func _scene_bow() -> void:
	await _on_the_heath("9:30")
	await _take_only(&"bow", {&"arrow": 12})
	var deer := _bring(&"deer", 17.0, 0.5, 2)
	_player.input.crouch_pressed = false
	_player.camera_rig.pitch = -0.04
	await _snap("bow_carry")
	_player.input.use_held = true
	await _frames(16)
	await _snap("bow_aim")
	# The same from the side.
	var camera := _side_camera(Vector3(2.0, 1.5, -0.9))
	await _snap("bow_side")
	camera.queue_free()
	_player.camera_rig.camera.current = true
	_player.input.use_held = false
	await _frames(3)
	await _snap("bow_shot")
	print("arrows left ", _player.inventory.count_of(&"arrow"), " deer ", deer.size())


func _side_camera(offset: Vector3) -> Camera3D:
	var camera := Camera3D.new()
	_game.add_child(camera)
	var turn := Basis(Vector3.UP, _player.camera_rig.yaw)
	camera.fov = 50.0
	camera.global_position = _player.global_position + turn * offset
	camera.look_at(_player.global_position + Vector3.UP * 1.15)
	camera.current = true
	return camera


## A look from close by, along the way the player faces.
func _look_at(at: Vector3, offset: Vector3) -> Camera3D:
	var camera := Camera3D.new()
	_game.add_child(camera)
	camera.fov = 45.0
	camera.global_position = at + Basis(Vector3.UP, _player.camera_rig.yaw) * offset
	camera.look_at(at)
	camera.current = true
	return camera


## Animals and traps from close by, with the player out of the picture.
func _scene_close() -> void:
	await _on_the_heath("9:30")
	await _take_only(&"stone_knife")
	_game.wildlife.presence.is_dead = true
	var turn := Basis(Vector3.UP, _player.camera_rig.yaw)
	var ground := func(side: float, ahead: float) -> Vector3:
		var at := _player.global_position + turn * Vector3(side, 0.0, -ahead)
		at.y = _game.world.height_at(at.x, at.z)
		return at
	var at: Vector3 = ground.call(9.0, 9.0)
	var snare := _game.stations.place(load("res://data/stations/snare.tres") as StationDefinition, at, 0.4)
	_game.traps._catch(snare, &"hare", RandomNumberGenerator.new())
	await _close("close_snare", at, Vector3(0.5, 1.0, 1.7))
	at = ground.call(6.2, 8.8)
	var trails := _game.wildlife.trails
	for kind in 3:
		for i in 7:
			trails.add(kind, ground.call(5.6 + kind * 0.55 + (0.09 if i % 2 == 0 else -0.09), 7.8 + i * 0.42), _player.camera_rig.yaw, [0.085, 0.115, 0.16][kind])
	for i in 5:
		trails.bleed(ground.call(7.4 + sin(i * 2.0) * 0.15, 7.9 + i * 0.5), 0.3 + 0.12 * i)
	await _close("close_tracks", at + turn * Vector3(0.2, 0, 0), Vector3(0.0, 2.6, 2.2))
	trails.set_attention(1.0)
	await _close("close_tracks_crouched", at + turn * Vector3(0.2, 0, 0), Vector3(0.0, 1.9, 4.4))
	trails.set_attention(0.0)
	var deer := _bring(&"deer", 14.0, 0.0, 1)[0]
	deer.arrows.append(&"arrow")
	deer.die(true)
	await _frames(26)
	await _close("close_carcass", deer.global_position + Vector3.UP * 0.2, Vector3(1.6, 1.3, 2.6))
	var boar := _bring(&"boar", 9.0, -5.0, 1, 1.9)[0]
	await _frames(4)
	await _close("close_boar", boar.global_position + Vector3.UP * 0.35, Vector3(0.6, 0.9, 3.0))


func _scene_wolf_close() -> void:
	await _on_the_heath("21:30")
	await _take_only(&"torch")
	_game.wildlife.presence.is_dead = true
	var wolf := _bring(&"wolf", 5.0, 0.8, 2, 2.4)[0]
	await _frames(4)
	await _close("close_wolf", wolf.global_position + Vector3.UP * 0.4, Vector3(1.0, 0.9, 3.0))


func _close(title: String, at: Vector3, offset: Vector3) -> void:
	var camera := _look_at(at, offset)
	await _snap(title)
	camera.queue_free()
	_player.camera_rig.camera.current = true


func _scene_spear() -> void:
	await _on_the_heath("9:30")
	await _take_only(&"spear")
	var camera := _side_camera(Vector3(2.4, 1.5, -1.2))
	await _snap("spear_carry")
	_player.input.use_held = true
	await _frames(12)
	await _snap("spear_aim")
	_player.input.use_held = false
	await _frames(2)
	await _snap("spear_throw")
	await _frames(12)
	await _take_only(&"spear")
	_player.input.use_held = true
	await _frames(1)
	_player.input.use_held = false
	await _frames(3)
	await _snap("spear_thrust")
	camera.queue_free()


func _scene_fishing() -> void:
	await _start()
	var sampler := _game.world.sampler
	var from := sampler.spawn_point
	var way := (sampler.lake_centre - Vector2(from.x, from.z)).normalized()
	var spot := Vector2(from.x, from.z)
	while _game.world.water_depth(spot.x + way.x * 1.2, spot.y + way.y * 1.2) < 0.05:
		spot += way * 0.5
	_player.place_at(Vector3(spot.x, _game.world.height_at(spot.x, spot.y) + 0.1, spot.y), atan2(-way.x, -way.y))
	_player.camera_rig.yaw = atan2(-way.x, -way.y) + 0.25
	_player.camera_rig.pitch = -0.2
	_game.world.focus_on(_player.global_position)
	await _take_only(&"fishing_rod")
	await _renew_sky()
	_player.input.use_held = true
	await _frames(5)
	_player.input.use_held = false
	var camera := _side_camera(Vector3(2.6, 1.7, -1.2))
	await _snap("fish_cast")
	camera.queue_free()
	_player.camera_rig.camera.current = true
	await _frames(30)
	var float_at := _player.angler.float_at
	print("float ", float_at - _player.global_position)
	camera = _look_at(float_at, Vector3(1.6, 1.1, 3.0))
	await _snap("fish_wait")
	camera.queue_free()
	_player.camera_rig.camera.current = true
	_player.angler._wait = 0.0
	await _frames(4)
	_player.input.use_held = true
	await _frames(6)
	_player.input.use_held = false
	await _snap("fish_catch")
	await _frames(20)
	print("fish ", _player.inventory.count_of(&"raw_fish"))


func _scene_wolves() -> void:
	await _on_the_heath("22:30")
	await _take_only(&"torch")
	_game.wildlife.presence.is_spared = false
	_bring(&"wolf", 9.0, 0.5, 3, PI * 0.9)
	await _frames(12)
	await _snap("wolves")


func _scene_carcass() -> void:
	await _on_the_heath("10:00")
	await _take_only(&"stone_knife")
	var deer := _bring(&"deer", 2.0, 0.3, 1)
	var animal := deer[0]
	animal.arrows.append(&"arrow")
	animal.die(true)
	await _frames(24)
	await _snap("carcass")
	_player.input.interact_held = true
	await _frames(6)
	await _snap("butcher")
	_player.input.interact_held = false


func _scene_tracks() -> void:
	await _on_the_heath("9:30")
	var trails := _game.wildlife.trails
	var turn := Basis(Vector3.UP, _player.camera_rig.yaw)
	for kind in 3:
		for i in 14:
			var at := _player.global_position + turn * Vector3(-1.2 + kind * 1.1 + (0.09 if i % 2 == 0 else -0.09), 0.0, -0.6 - i * 0.42)
			trails.add(kind, at, _player.camera_rig.yaw, [0.085, 0.115, 0.16][kind])
	for i in 9:
		trails.bleed(_player.global_position + turn * Vector3(2.0 + sin(i * 2.0) * 0.2, 0.0, -0.8 - i * 0.55), 0.3 + 0.07 * i)
	_player.camera_rig.pitch = -0.6
	await _frames(4)
	await _snap("tracks")


func _scene_traps() -> void:
	await _on_the_heath("9:30")
	var turn := Basis(Vector3.UP, _player.camera_rig.yaw)
	var at := _player.global_position + turn * Vector3(0.6, 0.0, -2.0)
	at.y = _game.world.height_at(at.x, at.z)
	var snare := _game.stations.place(load("res://data/stations/snare.tres") as StationDefinition, at, 0.4)
	at += turn * Vector3(-1.5, 0.0, 0.2)
	at.y = _game.world.height_at(at.x, at.z)
	_game.stations.place(load("res://data/stations/basket_trap.tres") as StationDefinition, at, 0.4).state.output.add(Session.catalogue.find(&"raw_fish"), 2)
	_player.camera_rig.pitch = -0.45
	_player.actions.station_opened.emit(snare)
	await _frames(4)
	await _snap("trap_screen")
	_ui.open(GameUI.Screen.NONE)
	_game.traps._catch(snare, &"hare", RandomNumberGenerator.new())
	await _frames(4)
	await _snap("traps")


func _mark_some() -> void:
	var here := Vector2(_player.global_position.x, _player.global_position.z)
	for entry: Array in [["Home by the lake", &"home", 0, Vector2(30, -60)], ["Good fishing", &"fish", 3, Vector2(-170, 90)], ["Deer on the heath", &"game", 2, Vector2(260, 190)],
			["Flint", &"stone", 5, Vector2(-90, -240)], ["Wolves!", &"danger", 1, Vector2(420, -150)]]:
		_game.atlas.markers.add(here + entry[3], entry[0], entry[1], entry[2])


func _map_ready() -> void:
	_game.atlas.survey.begin()
	while not _game.atlas.survey.is_done:
		await get_tree().process_frame


func _scene_map() -> void:
	await _start()
	await _map_ready()
	var began := Time.get_ticks_msec()
	_ui.open(GameUI.Screen.MAP)
	await _frames(3)
	print("map opened in %d ms" % (Time.get_ticks_msec() - began))
	await _snap_flat("map_new")
	var here := Vector2(_player.global_position.x, _player.global_position.z)
	for step in 40:
		_game.atlas.explored.reveal(here + Vector2(sin(step * 0.31) * 260.0 + step * 14.0, step * -26.0 + 300.0), 190.0)
	_mark_some()
	_ui._map._refresh()
	await _frames(3)
	await _snap_flat("map_list")
	_game.atlas.markers.followed = _game.atlas.markers.all[2]
	_ui._map.choose(_game.atlas.markers.all[2])
	await _frames(8)
	await _snap_flat("map_card")
	_ui._map.view.zoom(5.0)
	await _frames(3)
	await _snap_flat("map_far")
	_ui._map.view.zoom(0.08)
	await _frames(3)
	await _snap_flat("map_near")
	_game.atlas.explored.reveal(Vector2.ZERO, 9000.0)
	_ui._map.choose(null)
	_ui._map.view.zoom(100.0)
	await _frames(3)
	await _snap_flat("map_all")
	_ui.open(GameUI.Screen.NONE)


## The same with a journey going on, a name being typed, and in a narrow window.
func _scene_map_more() -> void:
	await _start()
	await _map_ready()
	_game.atlas.explored.reveal(Vector2.ZERO, 2600.0)
	_mark_some()
	_ui.open(GameUI.Screen.MAP)
	_ui._map._mark(Vector2(_player.global_position.x + 330.0, _player.global_position.z + 40.0))
	await _frames(4)
	await _snap_flat("map_more_typing")
	_player.survival.thirst = 22.0
	_ui._map.choose(_game.atlas.markers.all[4])
	await _frames(4)
	await _snap_flat("map_more_thirsty")
	_player.survival.thirst = 90.0
	var wide := get_window().size
	get_window().size = Vector2i(900, 900)
	await _frames(6)
	await _snap_flat("map_more_narrow")
	get_window().size = wide
	await _frames(4)
	_ui._map._set_out()
	await _frames(24)
	await _snap_flat("map_more_journey")


## The old small world of version 0.1.
func _scene_map_valley() -> void:
	Session.generator = 1
	await _start()
	await _map_ready()
	_game.atlas.explored.reveal(Vector2(20, 20), 150.0)
	_game.atlas.markers.add(Vector2(60, -40), "Old camp", &"fire", 1)
	_ui.open(GameUI.Screen.MAP)
	await _frames(4)
	await _snap_flat("map_valley_new")
	_ui._map.choose(_game.atlas.markers.all[0])
	_ui._map.view.zoom(10.0)
	await _frames(4)
	await _snap_flat("map_valley_all")
	_ui.open(GameUI.Screen.NONE)


## The map as the player sees it, with the world behind it.
func _scene_map_play() -> void:
	await _start()
	await _map_ready()
	var here := Vector2(_player.global_position.x, _player.global_position.z)
	for step in 60:
		_game.atlas.explored.reveal(here + Vector2(sin(step * 0.31) * 300.0 + step * 12.0, step * -26.0 + 500.0), 210.0)
	_mark_some()
	_game.atlas.markers.followed = _game.atlas.markers.all[2]
	_ui.open(GameUI.Screen.MAP)
	_ui._map.choose(_game.atlas.markers.all[2])
	_ui._map.view.zoom(1.3)
	await _frames(6)
	await _snap("map_play")


func _scene_compass() -> void:
	await _start()
	if _game.atlas.markers.all.is_empty():
		_mark_some()
	_game.atlas.markers.followed = _game.atlas.markers.all[0]
	var away := _game.atlas.markers.all[0].at - Vector2(_player.global_position.x, _player.global_position.z)
	_player.camera_rig.yaw = atan2(-away.x, -away.y) + 0.25
	_ui.open(GameUI.Screen.NONE)
	_player.reads_devices = false
	_ui._hud.show_message("Marker 6 is on your map", 30.0)
	await _frames(6)
	await _snap("compass")
	_player.camera_rig.yaw += 2.0
	await _frames(6)
	await _snap("compass_behind")


func _scene_bitten() -> void:
	await _on_the_heath("20:30")
	_game.wildlife.presence.is_spared = false
	await _take_only(&"spear")
	var wolves := _bring(&"wolf", 2.3, 0.3, 2, PI)
	for wolf in wolves:
		wolf.facts.hunger = 1.0
		wolf.facts.alarm = 1.0
		wolf.hunts_person = true
		wolf._enter(AnimalMind.State.ATTACK)
	var health := _player.survival.health
	for i in 60:
		await _frames(1)
		if _player.survival.health < health:
			break
	await _snap("bitten")



## Beds with crops of every age, and the screen of one of them.
func _scene_body() -> void:
	await _start()
	var commands := CheatCommands.new(_game)
	commands.run("season winter")
	commands.run("time 13:00")
	commands.run("weather snow")
	var ahead := -Vector3(sin(_player.camera_rig.yaw), 0.0, cos(_player.camera_rig.yaw))
	var side := ahead.cross(Vector3.UP)
	for thing: Array in [["rain_barrel", 2.0, -1.1], ["well", 4.6, 1.6], ["chest", 2.6, 1.5], ["workbench", 4.4, -2.0]]:
		var at := _player.global_position + ahead * (thing[1] as float) + side * (thing[2] as float)
		at.y = _game.world.height_at(at.x, at.z)
		_game.stations.place(load("res://data/stations/%s.tres" % thing[0]) as StationDefinition, at, 0.3).state.water = 9.0
	_game.larder.remember_time()
	_have({&"raw_meat": 4, &"wild_berries": 12, &"roasted_meat": 2, &"splint": 1, &"nettle_poultice": 1, &"spoiled_food": 3, &"dried_berries": 5, &"clean_water": 2})
	for slot in _player.inventory.size():
		var stack := _player.inventory.stack_at(slot)
		if stack != null and stack.item.can_spoil():
			stack.staleness = {&"raw_meat": 0.9, &"wild_berries": 0.6}.get(stack.item.id, 0.1)
	_player.inventory.changed.emit()
	_player.survival.hurt(Injury.Kind.WOUND)
	_player.survival.hurt(Injury.Kind.SPRAIN)
	_player.survival.taint = 40.0
	_player.crafting.add(Session.recipes.find(&"splint"), 1, _player.inventory)
	await _renew_sky()
	await _frames(14)
	await _snap("body")
	var usual := get_window().size
	get_window().size = Vector2i(800, 600)
	await _frames(6)
	await _snap("body_narrow")
	get_window().size = usual
	await _frames(4)
	_player.survival.injuries[0].treat()
	_player.survival.injuries[1].treat()
	_player.survival.taint = 0.0
	_player.survival.eaten = PackedFloat32Array([1, 1, 1, 0])
	_game.guide._finish_chapter(0)
	_game.guide.follow(5)
	await _frames(10)
	await _snap("body_better")
	_ui.open(GameUI.Screen.INVENTORY)
	await _frames(4)
	_ui._inventory._on_chosen(3)
	await _frames(2)
	await _snap("body_pack")
	_ui.open(GameUI.Screen.GUIDE)
	await _frames(4)
	await _snap("body_guide")
	_ui.open(GameUI.Screen.NONE)
	_player.reads_devices = false


func _scene_water() -> void:
	await _start()
	_game.world.clock.total_minutes = 10.5 * 60.0
	var ahead := -Vector3(sin(_player.camera_rig.yaw), 0.0, cos(_player.camera_rig.yaw))
	var side := ahead.cross(Vector3.UP)
	var put := func(id: String, at: Vector3, turn: float) -> Station:
		at.y = _game.world.height_at(at.x, at.z)
		return _game.stations.place(load("res://data/stations/%s.tres" % id) as StationDefinition, at, turn)
	var barrel: Station = put.call("rain_barrel", _player.global_position + ahead * 1.7 - side * 0.5, 0.4)
	var well: Station = put.call("well", _player.global_position + ahead * 4.2 + side * 1.4, _player.camera_rig.yaw + 0.3)
	barrel.state.water = 14.0
	well.state.water = 10.0
	barrel.state.changed.emit()
	well.state.changed.emit()
	_have({&"waterskin": 1, &"wooden_bowl": 2, &"waterskin_raw": 1, &"cord": 2, &"stone": 3, &"stick": 4, &"plant_fibre": 9})
	_player.survival.thirst = 60.0
	_player.survival.taint = 40.0
	await _frames(20)
	await _snap("water")
	_player.survival.upset(90.0)
	_player.crafting.add(Session.recipes.find(&"cord"), 2, _player.inventory)
	await _frames(8)
	await _snap("water_ill")
	_ui.use_station(barrel)
	await _frames(6)
	await _snap("water_panel")
	_ui.open(GameUI.Screen.NONE)
	_player.reads_devices = false
	_ui.visible = false
	_player.visible = false
	var eye := Camera3D.new()
	add_child(eye)
	for view: Array in [["water_barrel", barrel, Vector3(0.9, 1.75, 1.0), 0.6], ["water_well", well, Vector3(1.7, 1.8, 2.0), 0.75]]:
		eye.global_position = (view[1] as Station).global_position + (view[2] as Vector3)
		eye.look_at((view[1] as Station).global_position + Vector3.UP * (view[3] as float))
		eye.make_current()
		await _frames(6)
		await _snap(view[0])
	eye.queue_free()
	_player.camera_rig.camera.make_current()
	_player.visible = true
	_ui.visible = true


func _scene_garden() -> void:
	await _start()
	_game.world.clock.total_minutes = 10.5 * 60.0
	var ahead := -Vector3(sin(_player.camera_rig.yaw), 0.0, cos(_player.camera_rig.yaw))
	var side := ahead.cross(Vector3.UP)
	var bed := load("res://data/stations/garden_bed.tres") as StationDefinition
	var crops := [&"turnip", &"beans", &"barley", &"berry_bush"]
	var at := _player.global_position
	var last: Station
	for column in 4:
		for row in 4:
			var spot := at + ahead * (3.0 + row * 1.5) + side * ((column - 1.5) * 2.3)
			var station := _game.stations.place(bed, _game.world.ground_point(spot) if _game.world.has_method("ground_point") else Vector3(spot.x, _game.world.height_at(spot.x, spot.z), spot.z), _player.camera_rig.yaw)
			var garden := station.state.garden
			if row < 3:
				garden.crop = CropDefinition.find(crops[column])
				garden.growth = [1.0, 0.62, 0.16][row]
			garden.moisture = [0.2, 0.5, 0.8, 0.05][row]
			garden.changed.emit()
			last = station
	var heap := at + ahead * 2.6 + side * 5.2
	_game.stations.place(load("res://data/stations/compost_heap.tres") as StationDefinition, Vector3(heap.x, _game.world.height_at(heap.x, heap.z), heap.z), _player.camera_rig.yaw + 0.3)
	_have({&"barley_grain": 9, &"turnip_seeds": 2, &"beans": 2, &"bowl_of_water": 3, &"compost": 2})
	await _renew_sky()
	await _frames(4)
	var camera := _look_at(at + ahead * 5.0 + Vector3.UP * 0.4, Vector3(0.6, 3.0, 6.4))
	await _snap("garden_beds")
	camera.global_position = at + ahead * 1.6 + Vector3.UP * 1.2 - side * 0.6
	camera.look_at(at + ahead * 3.6 + Vector3.UP * 0.35)
	await _snap("garden_near")
	camera.queue_free()
	_player.camera_rig.camera.current = true
	_ui.use_station(last)
	await _frames(4)
	await _snap("garden_empty")
	var grown := _game.stations.all().filter(func(station: Station) -> bool: return station.state.garden != null and not station.state.garden.is_empty() and station.state.garden.growth < 0.3)[0] as Station
	_ui.use_station(grown)
	await _frames(4)
	await _snap("garden_young")
	_ui.open(GameUI.Screen.NONE)
	_player.reads_devices = false


## The guide: its card at different steps, the pin, and the whole list.
func _scene_guide() -> void:
	await _start()
	_game.world.clock.total_minutes = 10.0 * 60.0
	await _renew_sky()
	var guide := _game.guide
	await _frames(20)
	await _snap("guide_start")
	guide._finish_chapter(0)
	guide.finished[&"drink"] = true
	guide.finished[&"eat"] = true
	guide.follow(1)
	guide._seek()
	await _frames(12)
	await _snap("guide_cord")
	guide.follow(2)
	guide.finished[&"fell"] = true
	guide.finished[&"mallet"] = true
	_have({&"stick": 6, &"mallet": 1, &"log": 1})
	guide._seek()
	guide.changed.emit()
	await _frames(40)
	await _snap("guide_house")
	guide._tick_off(guide.current_step(), false)
	await _frames(6)
	await _snap("guide_praise")
	await get_tree().create_timer(2.6).timeout
	_ui._hud.guide_card.use_gamepad(true)
	_ui._hud.guide_card.refresh()
	guide.follow(4)
	await _frames(20)
	await _snap("guide_pad")
	_ui._hud.guide_card.use_gamepad(false)
	_ui.open(GameUI.Screen.PAUSE)
	await _frames(4)
	await _snap_flat("guide_pause")
	guide.follow(2)
	_ui.open_guide()
	await _frames(4)
	await _snap_flat("guide_list")
	_ui._guide._seen = 4
	_ui._guide.refresh()
	await _frames(3)
	await _snap_flat("guide_garden")
	_ui.open(GameUI.Screen.NONE)
	_player.reads_devices = false


## One kind of weather in one season, long enough for the ground to show it.
func _under_the_sky(title: String, season: String, kind: String, hours: int) -> void:
	await _start()
	Settings.write(&"show_guide", false)
	var commands := CheatCommands.new(_game)
	var weather := _game.world.weather
	if season != "spring":
		commands.run("season " + season)
	_game.world.clock.total_minutes = floorf(_game.world.clock.total_minutes / 1440.0) * 1440.0 + 11.0 * 60.0
	commands.run("weather " + kind)
	weather.ground = GroundWeather.new()
	for hour in hours:
		weather.ground.step(weather.now, _game.world.clock.year(), 12.0)
	weather.ground.hour = floori(_game.world.clock.total_minutes / 60.0)
	_game.weather_view._ground_hour = -1
	_game.world.show_season()
	await _renew_sky()
	await _frames(12)
	await _snap(title)
	_player.camera_rig.yaw += 2.2
	await _frames(3)
	await _snap(title + "_2")


func _scene_rain() -> void:
	await _under_the_sky("rain", "spring", "rain", 5)


func _scene_storm() -> void:
	await _under_the_sky("storm", "summer", "storm", 5)


func _scene_autumn() -> void:
	await _under_the_sky("autumn", "autumn", "clear", 0)


func _scene_winter() -> void:
	await _under_the_sky("winter", "winter", "drizzle", 14)


func _scene_thaw() -> void:
	await _under_the_sky("thaw", "winter", "clear", 0)


## The mini map in the meadow, in the woods and beside a camp.
func _scene_minimap() -> void:
	await _start()
	_game.world.clock.total_minutes = 10.0 * 60.0
	_game.atlas.survey.wait()
	_game.atlas.survey.poll()
	await _renew_sky()
	await _frames(20)
	_ui._hud.mini_map.explain()
	await _frames(2)
	await _snap("minimap_shore")
	await _light_fire(17.5)
	_game.atlas.markers.add(Vector2(_player.global_position.x + 20.0, _player.global_position.z - 14.0), "Camp")
	MiniMap.step_range()
	await _frames(20)
	await _snap("minimap_camp")
	MiniMap.step_range()
	MiniMap.step_range()
	_stand_by(_nearest(&"fir"), 4.0)
	_game.world.focus_on(_player.global_position)
	await _frames(20)
	await _snap("minimap_near")


## Rain from inside a house, with a fire, to see that it stays outside.
func _scene_rainhut() -> void:
	await _start()
	Settings.write(&"show_guide", false)
	var commands := CheatCommands.new(_game)
	commands.run("time 14:00")
	commands.run("weather rain")
	commands.run("build hut")
	await _frames(6)
	await _renew_sky()
	await _frames(20)
	await _snap("rainhut_in")
	_player.camera_rig.yaw += PI
	await _frames(6)
	await _snap("rainhut_door")
	_player.global_position += Vector3(7.0, 0.6, 7.0)
	_player.camera_rig.yaw = PI * 0.25
	await _frames(24)
	await _snap("rainhut_out")


## A furnished hut at noon with the player in it. Gives its frame.
func _live_in_hut(kind: String = "hut") -> Building:
	await _start()
	Settings.write(&"show_guide", false)
	var commands := CheatCommands.new(_game)
	commands.run("time 13:00")
	commands.run("weather clear")
	commands.run("build " + kind)
	var hut := _game.buildings.buildings[_game.buildings.buildings.size() - 1]
	_player.place_at(hut.frame * Vector3(1.2, 0.05, 1.4), 0.0)
	_look_along(hut, 0.0, 1.0)
	await _frames(4)
	await _renew_sky()
	await _frames(12)
	return hut


## Turns the view along a way in the house's own directions.
func _look_along(hut: Building, x: float, z: float, pitch: float = 0.0) -> void:
	var ahead := hut.frame.basis * Vector3(x, 0.0, z).normalized()
	_player.camera_rig.yaw = atan2(-ahead.x, -ahead.z)
	_player.camera_rig.pitch = pitch


func _watch_from(hut: Building, from: Vector3, to: Vector3) -> Camera3D:
	var camera := Camera3D.new()
	camera.fov = 60.0
	get_tree().root.add_child(camera)
	camera.look_at_from_position(hut.frame * from, hut.frame * to)
	camera.make_current()
	return camera


## The view through the player's own eyes in a house: ahead, down, sideways, working.
func _scene_eyes() -> void:
	var hut := await _live_in_hut()
	await _snap("eyes_door")
	_look_along(hut, 0.0, 1.0, -1.2)
	await _frames(10)
	await _snap("eyes_down")
	_look_along(hut, 1.0, 0.4, -0.25)
	await _frames(14)
	await _snap("eyes_axe")
	_look_along(hut, 1.0, -0.5, 0.5)
	await _frames(14)
	await _snap("eyes_up")
	_player.input.crouch_pressed = true
	_look_along(hut, 1.0, 0.6, -0.5)
	await _frames(14)
	await _snap("eyes_crouch")
	_player.input.crouch_pressed = true
	_look_along(hut, 0.0, 1.0, -0.6)
	await _frames(12)
	_player.input.move = Vector2(0, -1)
	await _frames(3)
	await _snap("eyes_walk")
	_player.input.clear()


## The body as others would see it while its owner looks around indoors.
func _scene_shoulders() -> void:
	var hut := await _live_in_hut()
	var camera := _watch_from(hut, Vector3(1.2, 1.5, 4.0), Vector3(1.2, 1.0, 1.4))
	for look: Array in [["ahead", 0.0, 0.0], ["left", 0.75, 0.0], ["right", -0.75, 0.0], ["down", 0.4, -1.1], ["up", 0.0, 0.9], ["feet", 1.6, 0.0]]:
		_look_along(hut, sin(look[1]), cos(look[1]), look[2])
		await _frames(3 if look[0] == "feet" else 10)
		await _snap("shoulders_%s" % look[0])
	camera.queue_free()


## The door from the inside and from the outside, opening and falling shut.
func _scene_door() -> void:
	var hut := await _live_in_hut()
	for side: String in ["in", "out"]:
		var way := 1.0 if side == "in" else -1.0
		var spot := hut.frame * Vector3(1.2, 0.05, 4.8 - 1.1 * way)
		spot.y = maxf(spot.y, _game.world.height_at(spot.x, spot.z) + 0.05) if side == "out" else spot.y
		_player.place_at(spot, 0.0)
		_look_along(hut, -0.15, way, -0.35)
		await _frames(16)
		await _use_door("door_%s_open" % side, 6)
		await _use_door("door_%s_shut" % side, 5)


func _use_door(title: String, count: int) -> void:
	_player.input.interact_held = true
	for i in count:
		await _frames(1 if i < 4 else 3)
		await _snap("%s_%d" % [title, i])
	_player.input.clear()
	await _frames(12)


## The same, watched from inside.
func _scene_hinge() -> void:
	var hut := await _live_in_hut()
	_player.place_at(hut.frame * Vector3(1.2, 0.05, 3.7), 0.0)
	_look_along(hut, 0.0, 1.0, -0.2)
	var camera := _watch_from(hut, Vector3(3.3, 1.7, 1.6), Vector3(1.2, 1.0, 4.4))
	await _frames(14)
	await _use_door("hinge_open", 6)
	await _use_door("hinge_shut", 5)
	camera.queue_free()
	_player.place_at(hut.frame * Vector3(1.2, 0.3, 6.0), 0.0)
	_look_along(hut, 0.0, -1.0, -0.2)
	camera = _watch_from(hut, Vector3(3.6, 1.6, 7.6), Vector3(1.2, 0.9, 4.8))
	await _frames(14)
	await _use_door("hinge_out", 6)
	camera.queue_free()


## What people do at home, through their own eyes: light, building, eating, making, sleeping.
func _scene_athome() -> void:
	var hut := await _live_in_hut("stone_hut")
	var fire := _put_in(hut, "campfire", Vector3(3.5, 0.0, 1.3))
	fire.state.is_lit = true
	fire.state.fuel_minutes = 300.0
	_put_in(hut, "chest", Vector3(4.2, 0.0, 3.6), -PI * 0.5)
	_put_in(hut, "bed", Vector3(0.7, 0.0, 1.2))
	_player.place_at(hut.frame * Vector3(2.0, 0.05, 3.2), 0.0)
	_look_along(hut, 1.0, -0.9, -0.25)
	await _frames(12)
	await _snap("athome_day")
	_have({&"boards": 12, &"mallet": 1, &"wild_berries": 6, &"bow": 1, &"arrow": 6, &"stick": 9, &"plant_fibre": 9})
	_hold(&"mallet")
	_look_along(hut, 0.9, -0.2, -0.2)
	_player.builder.choose(_game.buildings.find_part(&"stone_wall"))
	await _frames(12)
	await _snap("athome_build")
	_player.builder.start_removing()
	await _frames(8)
	await _snap("athome_remove")
	_hold(&"wild_berries")
	_player.survival.hunger = 40.0
	_player.input.use_held = true
	for i in 3:
		await _frames(5)
		await _snap("athome_eat_%d" % i)
	_player.input.clear()
	await _frames(12)
	_hold(&"bow")
	await _frames(8)
	_player.input.use_held = true
	await _frames(14)
	await _snap("athome_bow")
	_player.input.clear()
	await _frames(12)
	_have({&"stone_knife": 1})
	_player.inventory.move(_slot_of(&"stone_knife"), 0)
	_player.select_slot(0)
	await _frames(10)
	await _snap("athome_knife")
	_player.crafting.add(Session.recipes.find(&"cord"), 2, _player.inventory)
	await _frames(14)
	await _snap("athome_make")
	_look_along(hut, 0.9, -0.2, -0.55)
	await _frames(8)
	await _snap("athome_make_down")
	CheatCommands.new(_game).run("time 23:00")
	await _renew_sky()
	await _take_only(&"torch")
	_look_along(hut, 1.0, -0.9, -0.25)
	await _frames(12)
	await _snap("athome_torch")
	_look_along(hut, -0.2, 1.0, -0.1)
	await _frames(12)
	await _snap("athome_torch_door")


func _put_in(hut: Building, id: String, at: Vector3, turn: float = 0.0) -> Station:
	return _game.stations.place(load("res://data/stations/%s.tres" % id) as StationDefinition, hut.frame * at, hut.frame.basis.get_euler().y + turn)


func _slot_of(id: StringName) -> int:
	for slot in _player.inventory.size():
		if _player.inventory.stack_at(slot) != null and _player.inventory.stack_at(slot).item.id == id:
			return slot
	return 0


## Walking in and out: the view goes from the shoulder to the eyes and back.
func _scene_threshold() -> void:
	var hut := await _live_in_hut()
	_game.buildings.toggle_door(hut, hut.find(BuildingPart.Layer.DOOR, Vector4i(0, 0, 2, 0)), hut.frame * Vector3(1.2, 0.0, 6.0))
	_player.place_at(hut.frame * Vector3(1.2, 0.4, 7.4), 0.0)
	_look_along(hut, 0.0, -1.0, -0.15)
	await _frames(18)
	for way: String in ["in", "out"]:
		_look_along(hut, 0.0, -1.0 if way == "in" else 1.0, -0.15)
		await _frames(1)
		_player.input.move = Vector2(0, -1)
		for i in 9:
			await _frames(3)
			await _snap("threshold_%s_%d" % [way, i])
			if i == 7:
				_player.input.clear()
		await _frames(12)


func _scene_touchhome() -> void:
	await _start_touch()
	var hut := await _live_in_hut()
	_player.place_at(hut.frame * Vector3(1.2, 0.05, 3.7), 0.0)
	_look_along(hut, -0.15, 1.0, -0.25)
	await _frames(14)
	await _snap("touchhome")


## A stone hearth in a hut by night, from inside and with its chimney from outside.
func _scene_hearth() -> void:
	var hut := await _live_in_hut("stone_hut")
	CheatCommands.new(_game).run("time 20:15")
	await _frames(4)
	var hearth := _put_in(hut, "hearth", Vector3(4.17, 0.0, 2.3), -PI * 0.5)
	hearth.state.fuel_minutes = 600.0
	hearth.state.is_lit = true
	hearth.settle()
	hearth._show_fire()
	_put_in(hut, "bed", Vector3(0.7, 0.0, 1.2))
	_put_in(hut, "clay_lamp", Vector3(0.15, 1.5, 3.4), PI * 0.5).state.fuel_minutes = 400.0
	_game.stations.all().back().state.light()
	_player.place_at(hut.frame * Vector3(1.5, 0.05, 3.3), 0.0)
	_look_along(hut, 1.0, -0.42, -0.1)
	await _renew_sky()
	await _frames(30)
	await _snap("hearth_in")
	_look_along(hut, -1.0, 0.1, 0.0)
	await _frames(6)
	await _snap("hearth_lamp")
	var camera := _watch_from(hut, Vector3(10.5, 2.6, 7.6), Vector3(3.0, 2.4, 2.4))
	CheatCommands.new(_game).run("time 17:40")
	await _renew_sky()
	await _frames(40)
	await _snap("hearth_out")
	camera.queue_free()


## Lights on the walls of a hut, the pale one that is about to be hung, and one outside.
func _scene_lights() -> void:
	var hut := await _live_in_hut()
	CheatCommands.new(_game).run("time 21:30")
	await _frames(4)
	for spot: Array in [[Vector3(0.07, 1.55, 3.6), PI * 0.5], [Vector3(4.73, 1.55, 1.2), -PI * 0.5], [Vector3(2.6, 1.6, 4.87), 0.0]]:
		var light := _put_in(hut, "torch_holder", spot[0], spot[1])
		light.state.fuel_minutes = 500.0
		light.state.light()
	_have({&"torch_holder": 1, &"clay_lamp": 1, &"torch": 1})
	_player.place_at(hut.frame * Vector3(3.3, 0.05, 3.6), 0.0)
	_look_along(hut, -1.0, -0.25, 0.0)
	await _renew_sky()
	await _frames(24)
	await _snap("lights_in")
	_player.place_at(hut.frame * Vector3(1.8, 0.05, 3.5), 0.0)
	_look_along(hut, -1.0, 0.05, 0.05)
	await _frames(8)
	await _snap("lights_near")
	_hold(&"clay_lamp")
	_look_along(hut, -0.9, -0.42, 0.0)
	await _frames(10)
	await _snap("lights_place")
	_player.place_at(hut.frame * Vector3(3.4, 0.3, 8.0), 0.0)
	_look_along(hut, -0.15, -1.0, 0.0)
	await _frames(14)
	await _snap("lights_out")


## The bar behind the door, and shutters from both sides.
func _scene_locks() -> void:
	var hut := await _live_in_hut()
	var where := Vector4i(0, 0, 2, 0)
	_game.buildings.take_down(hut, hut.find(BuildingPart.Layer.DOOR, where))
	Huts.add(hut, &"barred_door", 0, 0, 2, 0, 0)
	Huts.add(hut, &"shutters", 0, 0, 0, 1, 0)
	hut.changed.emit()
	var door := hut.find(BuildingPart.Layer.DOOR, where)
	var shutters := hut.find(BuildingPart.Layer.DOOR, Vector4i(0, 0, 0, 1))
	_player.place_at(hut.frame * Vector3(1.5, 0.05, 3.1), 0.0)
	_look_along(hut, 0.0, 1.0, -0.12)
	await _frames(12)
	await _snap("locks_free")
	_game.buildings.toggle_door(hut, door, _player.global_position)
	await _frames(16)
	await _snap("locks_open")
	_game.buildings.toggle_door(hut, door, _player.global_position)
	await _frames(16)
	await _snap("locks_barred")
	_player.place_at(hut.frame * Vector3(2.2, 0.05, 1.3), 0.0)
	_look_along(hut, -1.0, 0.0, -0.06)
	await _frames(10)
	await _snap("locks_shutters_in_shut")
	_game.buildings.toggle_door(hut, shutters, _player.global_position)
	await _frames(4)
	await _snap("locks_shutters_in_half")
	await _frames(14)
	await _snap("locks_shutters_in_open")
	var camera := _watch_from(hut, Vector3(-3.4, 1.7, 2.6), Vector3(0.0, 1.3, 1.2))
	await _frames(4)
	await _snap("locks_shutters_out_open")
	_game.buildings.toggle_door(hut, shutters, _player.global_position)
	await _frames(14)
	await _snap("locks_shutters_out_shut")
	camera.queue_free()


## Smoking meat and filtering water beside the hut.
func _scene_upkeep() -> void:
	var hut := await _live_in_hut()
	var ground := func(x: float, z: float) -> Vector3:
		var at := hut.frame * Vector3(x, 0.0, z)
		return Vector3(at.x, _game.world.height_at(at.x, at.z), at.z)
	var rack := _game.stations.place(load("res://data/stations/smoke_rack.tres") as StationDefinition, ground.call(7.4, 9.0), hut.frame.basis.get_euler().y + 0.2)
	rack.state.fuel_minutes = 400.0
	rack.state.light()
	_have({&"raw_meat": 6})
	rack.state.queue.add(Session.recipes.find(&"smoked_meat"), 6, _player.inventory)
	var filter := _game.stations.place(load("res://data/stations/sand_filter.tres") as StationDefinition, ground.call(9.2, 9.4), 0.0)
	filter.state.pour_raw(6)
	filter.state.water = 5.0
	filter.state.changed.emit()
	_player.place_at(ground.call(8.3, 12.4) + Vector3.UP * 0.05, 0.0)
	_look_along(hut, 0.0, -1.0, -0.12)
	await _frames(40)
	await _snap("upkeep")
	var camera := _watch_from(hut, Vector3(8.4, 2.4, 11.9), Vector3(8.2, 1.3, 9.2))
	rack.settle()
	await _frames(4)
	await _snap("upkeep_near")
	camera.queue_free()


## The windows for all that: a chest that gets a name, the filter, a worn axe, the hearth.
func _scene_homeui() -> void:
	await _start()
	await _home_windows("")


func _scene_touchhomeui() -> void:
	await _start_touch()
	await _home_windows("touch_")


func _home_windows(prefix: String) -> void:
	Settings.write(&"show_guide", false)
	var place := _player.actions.placement_spot()
	_have({&"stone": 3, &"cord": 4, &"tallow": 2, &"firewood": 6, &"raw_meat": 4, &"salt": 3, &"sand": 4, &"clay_pot": 1})
	_player.inventory.add(Session.catalogue.find(&"stone_axe"), 1, 11)
	_player.inventory.add(Session.catalogue.find(&"bowl_of_water"), 1)
	var chest := _game.stations.place(load("res://data/stations/chest.tres") as StationDefinition, place, 0.0)
	for id: StringName in [&"salted_meat", &"smoked_meat", &"smoked_fish", &"salted_fish"]:
		chest.state.storage.add(Session.catalogue.find(id), 5)
	_ui.use_station(chest)
	await _frames(4)
	_ui._storage._begin_naming()
	_ui._storage._rename.text = "Meat and fish"
	await _frames(3)
	await _snap_flat(prefix + "homeui_naming")
	_ui._storage._end_naming(true)
	await _frames(3)
	await _snap_flat(prefix + "homeui_named")
	var filter := _game.stations.place(load("res://data/stations/sand_filter.tres") as StationDefinition, place + Vector3(2, 0, 0), 0.0)
	filter.state.pour_raw(5)
	filter.state.water = 2.0
	_ui.use_station(filter)
	await _frames(4)
	await _snap_flat(prefix + "homeui_filter")
	_ui.open(GameUI.Screen.INVENTORY)
	await _frames(3)
	_ui._inventory._on_chosen(_slot_of(&"stone_axe"))
	await _frames(3)
	await _snap_flat(prefix + "homeui_mend")
	var hearth := _game.stations.place(load("res://data/stations/hearth.tres") as StationDefinition, place + Vector3(-2, 0, 0), 0.0)
	hearth.state.fuel_minutes = 500.0
	hearth.state.light()
	hearth.state.output.add(Session.catalogue.find(&"roasted_meat"), 3)
	hearth.state.left_on = 120.0
	_ui.use_station(hearth)
	await _frames(4)
	await _snap_flat(prefix + "homeui_hearth")


## The new things in the building menu and in the crafting list.
func _scene_homemenus() -> void:
	await _start()
	_hold(&"mallet")
	_have({&"log": 5, &"stone": 14, &"boards": 26, &"stick": 14, &"cut_stone": 14, &"clay": 9, &"tallow": 3, &"cord": 6, &"salt": 2, &"raw_meat": 3, &"torch": 1})
	for part: StringName in [&"barred_door", &"shutters"]:
		_player.builder.choose(_game.buildings.find_part(part))
		_ui.open_building()
		await _frames(5)
		await _snap_flat("homemenus_%s" % part)
	_ui.open(GameUI.Screen.NONE)
	_ui.open_crafting(null)
	var panel := _ui._crafting
	panel._open_tab(RecipeDefinition.Group.FURNITURE)
	for id: StringName in [&"hearth", &"clay_lamp", &"smoke_rack", &"sand_filter", &"sand"]:
		panel._go_to(Session.recipes.find(id))
		await _frames(5)
		await _snap_flat("homemenus_%s" % id)
	panel._open_tab(RecipeDefinition.Group.FOOD)
	panel._go_to(Session.recipes.find(&"salted_meat"))
	await _frames(5)
	await _snap_flat("homemenus_salted")
	_ui.open(GameUI.Screen.NONE)
	_player.reads_devices = false
	_have({&"hearth": 1})


## A hearth held before a wall: where it would stand, and why it may not.
func _scene_hearthplace() -> void:
	var hut := await _live_in_hut()
	_hold(&"hearth")
	_look_along(hut, 0.0, -1.0, -0.15)
	await _frames(12)
	await _snap("hearthplace_wall")
	_look_along(hut, 1.0, -0.2, -0.3)
	await _frames(12)
	await _snap("hearthplace_side")


## The chapter about the home: its page, and the card of one of its steps.
func _scene_homeguide() -> void:
	await _start()
	var guide := _game.guide
	guide.follow(GuideBook.CHAPTERS.size() - 1)
	guide.finished[&"mend"] = true
	guide.changed.emit()
	await _frames(20)
	await _snap("homeguide_card")
	_have({&"plant_fibre": 9, &"stone": 3})
	_player.crafting.add(Session.recipes.find(&"cord"), 3, _player.inventory)
	_player.survival.injuries.append(Injury.new(Injury.Kind.WOUND))
	await _frames(6)
	await _snap("homeguide_busy")
	_ui.open(GameUI.Screen.GUIDE)
	await _frames(5)
	await _snap("homeguide_page")


## The cheat console: its buttons, what it says while one types, an answer, and the help.
func _scene_cheats() -> void:
	await _start()
	_ui.open(GameUI.Screen.PAUSE)
	await _frames(4)
	await _snap("cheats_pause")
	await _cheat_pictures("cheats_")


func _scene_touchcheats() -> void:
	await _start_touch()
	await _cheat_pictures("touchcheats_")


func _scene_bigcheats() -> void:
	await _start()
	Settings.write(&"text_size", 2)
	Settings.write(&"hud_scale", 1.4)
	await _frames(3)
	await _cheat_pictures("bigcheats_")
	Settings.write(&"text_size", 0)
	Settings.write(&"hud_scale", 1.0)


func _cheat_pictures(prefix: String) -> void:
	var console := _ui._console
	_ui.open(GameUI.Screen.CONSOLE)
	await _frames(5)
	await _snap(prefix + "empty")
	for line: String in ["nohunger", "fly", "speed 4", "give stone axe"]:
		console.say(line)
	await _frames(5)
	await _snap_flat(prefix + "answers")
	console._write("no")
	await _frames(3)
	await _snap_flat(prefix + "typing")
	console._write("give to")
	console._choose(1)
	await _frames(3)
	await _snap_flat(prefix + "things")
	console._write("")
	console.say("help")
	await _frames(6)
	await _snap_flat(prefix + "help")
	Session.cheats.switch(&"fly", false)
	console.say("everything")
	await _frames(6)
	await _snap_flat(prefix + "everything")
	_ui.open(GameUI.Screen.NONE)
	_player.reads_devices = false
	await _frames(4)
	await _snap(prefix + "hud")


## In the air above the start, by day and then with the night made bright.
func _scene_cheatfly() -> void:
	await _start()
	Session.cheats.switch(&"fly", true)
	_player.input.jump = true
	await _frames(24)
	_player.input.jump = false
	_player.input.move = Vector2(0.0, -1.0)
	await _frames(12)
	await _snap("cheatfly_day")
	CheatCommands.new(_game).run("time 23:30")
	await _frames(6)
	await _snap("cheatfly_night")
	Session.cheats.switch(&"daylight", true)
	await _frames(6)
	await _snap("cheatfly_bright")
	_player.input.move = Vector2.ZERO
	Session.cheats.switch(&"fly", false)
	CheatCommands.new(_game).run("go start")
	await _frames(12)
	CheatCommands.new(_game).run("give everything")
	await _frames(12)
	await _snap("cheatfly_chests")


## Making and building for nothing: what the windows say then.
func _scene_cheatmake() -> void:
	Settings.write(&"text_size", 0)
	Settings.write(&"hud_scale", 1.0)
	await _start()
	Session.cheats.switch_all(true)
	_hold(&"mallet")
	_ui.open_crafting(null)
	_ui._crafting._open_tab(RecipeDefinition.Group.FOOD)
	for id: StringName in [&"roasted_meat", &"stone_axe"]:
		_ui._crafting._go_to(Session.recipes.find(id))
		await _frames(5)
		await _snap_flat("cheatmake_%s" % id)
	_player.builder.choose(_game.buildings.find_part(&"foundation"))
	_ui.open_building()
	await _frames(5)
	await _snap_flat("cheatmake_build")
	_ui.open(GameUI.Screen.NONE)
	_player.reads_devices = false
	await _frames(12)
	await _snap("cheatmake_card")
