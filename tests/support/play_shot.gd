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


func _snap(title: String) -> void:
	print("%d ms: %s" % [Time.get_ticks_msec(), title])
	get_viewport().disable_3d = false
	for i in 2:
		await RenderingServer.frame_post_draw
	get_viewport().disable_3d = true
	get_viewport().get_texture().get_image().save_jpg(_folder.path_join(title + ".jpg"), 0.9)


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
