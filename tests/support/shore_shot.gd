extends "res://tests/support/play_shot.gd"
## Development aid: photographs the shore, the jetty and the raft.
## SHOT=shore_shot tools/photos.sh SCENE

const RAFT := preload("res://data/stations/raft.tres")


func _settle() -> void:
	_game.world.focus_on(_player.global_position)
	var give_up := Time.get_ticks_msec() + 25000
	while not _game.world.is_settled() and Time.get_ticks_msec() < give_up:
		await get_tree().process_frame
	await _frames(6)


## To the shore of the lake at the start. `out` metres beyond the edge of the water.
func _at_the_lake(out: float = 0.0) -> Vector3:
	await _start()
	var lake := _game.world.sampler.lake_centre
	var spot := Vector2(_game.world.sampler.spawn_point.x, _game.world.sampler.spawn_point.z)
	var way := (lake - spot).normalized()
	while _game.world.water_depth(spot.x + way.x, spot.y + way.y) < 0.1:
		spot += way * 0.5
	spot += way * out
	_player.place_at(Vector3(spot.x, _game.world.surface_height_at(spot.x, spot.y) + 0.05, spot.y), atan2(-way.x, -way.y))
	_player.camera_rig.yaw = atan2(-way.x, -way.y)
	_player.camera_rig.pitch = -0.2
	await _settle()
	return Vector3(way.x, 0.0, way.y)


## A raft out on the lake with the player on it.
func _afloat(out: float = 26.0) -> Raft:
	var way := await _at_the_lake()
	var at := _player.global_position + way * out
	at.y = _game.world.water_level_at(at.x, at.z)
	var raft := _game.stations.place(RAFT, at, atan2(-way.x, -way.z)) as Raft
	_player.place_at(raft.to_global(Vector3(-0.5, Raft.DECK + 0.03, 0.6)), raft.rotation.y)
	_player.camera_rig.yaw = raft.rotation.y
	_have({&"paddle": 1})
	await _settle()
	return raft


## Nearest places where something lies, seen from close by.
func _scene_finds() -> void:
	await _start()
	_place_quietly("coast")
	await _settle()
	for kind: StringName in [&"driftwood", &"mussel_bed", &"seaweed"]:
		var found := _nearest(kind)
		if found == null:
			print("no ", kind)
			continue
		_stand_by(found, 1.8)
		_player.camera_rig.pitch = -0.45
		await _settle()
		await _snap("find_%s" % kind)


func _place_quietly(_title: String) -> void:
	var island := _game.world.sampler as IslandSampler
	var spot := Vector2(island.spawn_point.x, island.spawn_point.z)
	while island.height(spot.x, spot.y) > -0.3 or not island.is_salt_water(spot.x, spot.y):
		spot.y += 3.0
	spot.y -= 6.0
	_player.place_at(Vector3(spot.x, island.height(spot.x, spot.y) + 0.1, spot.y), PI)


func _scene_paddle() -> void:
	var raft := await _afloat()
	_player.camera_rig.pitch = -0.25
	await _frames(6)
	await _snap("paddle_deck")
	_player.sailor.take_paddle(raft)
	_player.input.move = Vector2(0.0, -1.0)
	for i in 4:
		await _frames(5)
		if i == 0:
			await _snap("paddle_view")
		var camera := _side_camera(Vector3(-3.4, 0.9, -1.4))
		await _snap("paddle_side_%d" % i)
		camera.queue_free()
		_player.camera_rig.camera.current = true
	_player.input.clear()
	await _frames(30)
	var camera := _side_camera(Vector3(-2.2, 0.8, -2.8))
	await _snap("paddle_rest")
	camera.queue_free()
	_player.camera_rig.camera.current = true


func _scene_haul() -> void:
	var raft := await _afloat()
	_player.place_at(raft.to_global(Vector3(2.0, -1.2, 0.4)), raft.rotation.y + PI * 0.5)
	_player.camera_rig.yaw = raft.rotation.y + PI * 0.5
	_player.camera_rig.pitch = -0.2
	await _frames(16)
	await _snap("haul_prompt")
	_player.input.interact_held = true
	for i in 7:
		await _frames(2)
		_player.input.interact_held = false
		var camera := _side_camera(Vector3(2.6, 0.9, -0.6))
		await _snap("haul_%d" % i)
		camera.queue_free()
		_player.camera_rig.camera.current = true


## Building out from the shore: the first piece, a pier with things on it, and a raft tied to it.
func _scene_jetty() -> void:
	var way := await _at_the_lake(-1.5)
	_have({&"mallet": 1, &"log": 20, &"boards": 40, &"cord": 20})
	_player.builder.take_mallet()
	_player.builder.choose(_game.buildings.find_part(&"jetty"))
	_player.camera_rig.pitch = -0.42
	await _frames(10)
	await _snap("jetty_plan")
	for i in 7:
		_player.builder.choose(_game.buildings.find_part(&"jetty"))
		await _frames(4)
		var plan := _player.builder.plan
		if not plan.problem.is_empty() or not _player.builder.build():
			break
		while _player.actions.is_busy():
			await _frames(1)
		var stand := plan.place() * Vector3(0.0, 0.05, 0.0)
		_player.place_at(stand, _player.camera_rig.yaw)
		await _frames(4)
	await _snap("jetty_deck")
	var end := _player.global_position
	var side := Vector3(-way.z, 0.0, way.x)
	var at := end + side * 3.0
	at.y = _game.world.water_level_at(at.x, at.z)
	var raft := _game.stations.place(RAFT, at, atan2(-way.x, -way.z)) as Raft
	await _frames(4)
	var camera := _side_camera(Vector3(7.0, 2.6, 5.0))
	await _snap("jetty_side")
	camera.queue_free()
	camera = _look_at(raft.global_position + side * -1.5, Vector3(0.6, 1.9, -4.4))
	await _snap("jetty_rope")
	camera.queue_free()
	_player.camera_rig.camera.current = true
	_player.camera_rig.yaw += 0.9
	await _frames(6)
	await _snap("jetty_board")


## The rope between a raft and a jetty, from close by.
func _scene_rope() -> void:
	var way := await _at_the_lake(9.0)
	var turn := atan2(-way.x, -way.z)
	var at := _player.global_position
	at.y = _game.world.water_level_at(at.x, at.z) + 0.42
	var jetty := Building.new(at - Basis(Vector3.UP, turn) * Vector3(1.2, 0.0, 1.2), turn)
	Huts.add(jetty, &"jetty", 0, 0, 0)
	_game.buildings.add(jetty)
	_game.buildings.focus_on(at)
	var side := Basis(Vector3.UP, turn) * Vector3(3.4, 0.0, 0.8)
	var raft := _game.stations.place(RAFT, at + side - Vector3.UP * 0.42, turn) as Raft
	_player.place_at(at + Vector3.UP * 0.05, turn)
	await _frames(10)
	for i in 2:
		var camera := Camera3D.new()
		_game.add_child(camera)
		camera.fov = 45.0
		camera.global_position = at + Basis(Vector3.UP, turn) * ([Vector3(1.9, 2.6, -4.2), Vector3(1.6, 2.4, 4.6)][i] as Vector3)
		camera.look_at(at + side * 0.5)
		camera.current = true
		await _snap("rope_%d" % i)
		camera.queue_free()
	# From the shore, the map tells where raft and jetty are.
	var shore := at - way * 45.0
	shore.y = _game.world.height_at(shore.x, shore.z) + 0.1
	_player.place_at(shore, turn)
	await _frames(20)
	_ui.open(GameUI.Screen.MAP)
	await _frames(12)
	_ui._map.view.zoom(0.12)
	await _frames(6)
	await _snap_flat("rope_map")


## A stretch of the sea shore where driftwood, mussels and seaweed lie close together.
func _at_the_coast() -> void:
	await _start()
	Settings.write(&"show_guide", false)
	var island := _game.world.sampler as IslandSampler
	var placer := ResourcePlacer.new(island, GameWorld.load_definitions())
	var best := Vector2.ZERO
	var most := -1.0
	for i in 40:
		var way := Vector2.from_angle(i * TAU / 40.0)
		var out := island.half_size - 70.0
		while out > 100.0 and island.height(way.x * out, way.y * out) < 0.1:
			out -= 5.0
		var at := way * out
		var count := {&"driftwood": 0, &"mussel_bed": 0, &"seaweed": 0}
		for one in placer.place(Rect2(at.x - 24.0, at.y - 24.0, 48, 48)):
			if count.has(one.definition.id):
				count[one.definition.id] += 1
		var score := minf(count[&"driftwood"], 6) + minf(count[&"mussel_bed"], 6) * 1.5 + minf(count[&"seaweed"], 10)
		if score > most:
			most = score
			best = at
	_player.place_at(Vector3(best.x, island.height(best.x, best.y) + 0.1, best.y), 0.0)
	await _settle()


func _scene_coast() -> void:
	await _at_the_coast()
	var out := Vector2(_player.global_position.x, _player.global_position.z).normalized()
	_player.camera_rig.yaw = atan2(-out.x, -out.y) + 0.9
	_player.camera_rig.pitch = -0.28
	await _frames(6)
	await _snap("coast_wide")
	for kind: StringName in [&"driftwood", &"mussel_bed", &"seaweed"]:
		var found := _nearest(kind)
		if found == null:
			print("no ", kind)
			continue
		_stand_by(found, 1.5)
		_player.camera_rig.pitch = -0.5
		await _settle()
		await _snap("coast_%s" % kind)
		var camera := _look_at(found.transform.origin + Vector3.UP * 0.1, Vector3(0.9, 1.7, 1.3))
		await _snap("coast_%s_near" % kind)
		camera.queue_free()
		_player.camera_rig.camera.current = true
	# Under the water, where the seaweed sways.
	var weed := _nearest(&"seaweed")
	if weed != null:
		var camera := _look_at(weed.transform.origin + Vector3.UP * 0.35, Vector3(1.4, 0.05, 1.9))
		await _snap("coast_below")
		camera.queue_free()
		_player.camera_rig.camera.current = true


func _scene_touch_raft() -> void:
	await _start_touch()
	Settings.write(&"show_guide", false)
	var raft := await _afloat()
	await _frames(6)
	await _snap("touch_raft_deck")
	_player.sailor.take_paddle(raft)
	var window := Vector2(get_window().size)
	_finger(0, window * Vector2(0.14, 0.72), true)
	_slide(0, window * Vector2(0.14, 0.72), window * Vector2(0.15, 0.58))
	await _frames(20)
	await _snap("touch_raft_steer")
	_finger(0, window * Vector2(0.15, 0.58), false)
	Settings.write(&"hud_scale", 1.0)
	Settings.write(&"touch", 0)


## A controller's names, and the raft in a white winter.
func _scene_winter_raft() -> void:
	var raft := await _afloat(9.0)
	_player.sailor.take_paddle(raft)
	_ui._hud.follow_device(true)
	await _under_the_sky("winter_raft", "winter", "drizzle", 14)
	_ui._hud.follow_device(false)


func _scene_shore_screens() -> void:
	await _afloat()
	Settings.write(&"show_guide", true)
	_have({&"driftwood": 6, &"resin": 3, &"mussels": 5, &"mussel_shells": 4, &"seaweed": 9, &"bucket_raw": 1, &"boards": 6, &"cord": 9, &"stone_knife": 1})
	_ui.open_crafting(null)
	await _frames(5)
	await _snap_flat("shore_crafting")
	_ui.open(GameUI.Screen.INVENTORY)
	await _frames(4)
	await _snap_flat("shore_pack")
	_game.guide.follow(GuideBook.CHAPTERS.size() - 1)
	_ui.open(GameUI.Screen.GUIDE)
	await _frames(4)
	await _snap_flat("shore_guide")
	_ui.open_controls()
	await _frames(3)
	await _snap_flat("shore_help")
	_ui._controls.show_page(ControlsPanel.Page.CONTROLLER)
	await _frames(3)
	await _snap_flat("shore_help_pad")
	_ui.open(GameUI.Screen.MAP)
	await _frames(12)
	await _snap_flat("shore_map")
	_ui._map.view.zoom(0.12)
	await _frames(6)
	await _snap_flat("shore_map_near")
	_ui.open(GameUI.Screen.NONE)
