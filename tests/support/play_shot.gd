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
		if scene.begins_with("place_"):
			await _place(scene.trim_prefix("place_"))
		else:
			await call("_scene_" + scene)
	get_tree().quit()


func _start() -> void:
	if _game != null:
		return
	Session.world_seed = 1234
	Session.world_name = "Alder Valley"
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
	(_ui._crafting._rows[-1] as RecipeRow).grab_focus()
	await _frames(4)
	await _snap("craft_low")
	_ui.open(GameUI.Screen.NONE)
	_player.reads_devices = false
	await _frames(6)
	await _snap("craft_hud")


func _scene_cook() -> void:
	var fire := await _light_fire(10.0)
	_have({&"stick": 9, &"firewood": 6, &"bowl_of_water": 2, &"nettle_leaves": 9, &"reed_root": 6, &"wild_berries": 5})
	fire.state.output.add(Session.catalogue.find(&"roasted_root"), 3)
	fire.state.queue.add(Session.recipes.find(&"nettle_soup"), 1, _player.inventory)
	_ui.open_crafting(fire)
	await _frames(20)
	await _snap("cook")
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
	DebugCommands.new(_game).run("build " + kind)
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

