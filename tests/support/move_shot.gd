extends "res://tests/support/play_shot.gd"
## Development aid: photographs how the survivor moves and stands.
## SHOT=move_shot tools/photos.sh SCENE


## Open ground near the start that rises by about `wanted` (1 is 45 degrees).
func _find_slope(wanted: float) -> Vector3:
	var world := _game.world
	var best := _player.global_position
	var closest := INF
	for i in 9000:
		var spot := Vector2(best.x, best.z) if i == 0 else Vector2(world.sampler.spawn_point.x, world.sampler.spawn_point.z) + Vector2.from_angle(i * 2.4) * (12.0 + i * 0.07)
		var rise := _slope_at(spot)
		if absf(rise.length() - wanted) > 0.06 or world.sampler.cover(spot.x, spot.y, world.height_at(spot.x, spot.y)).r > 0.4:
			continue
		var uneven := (_slope_at(spot + Vector2(1.5, 0)) - rise).length() + (_slope_at(spot + Vector2(0, 1.5)) - rise).length()
		if world.water_depth_around(Vector3(spot.x, world.height_at(spot.x, spot.y), spot.y)) < 0.01 and uneven < closest:
			closest = uneven
			best = Vector3(spot.x, world.height_at(spot.x, spot.y), spot.y)
	return best


func _slope_at(at: Vector2) -> Vector2:
	var world := _game.world
	return Vector2(world.height_at(at.x + 0.6, at.y) - world.height_at(at.x - 0.6, at.y), world.height_at(at.x, at.y + 0.6) - world.height_at(at.x, at.y - 0.6)) / 1.2


## The player from the side, close enough to see the shoes.
func _portrait(title: String, side: Vector3 = Vector3(2.3, 0.75, 0.0), at_height: float = 0.55) -> void:
	var turn := Basis(Vector3.UP, _player.animator.rotation.y)
	var camera := Camera3D.new()
	_game.add_child(camera)
	camera.fov = 50.0
	camera.global_position = _player.global_position + turn * side
	camera.global_position.y = maxf(camera.global_position.y, _game.world.height_at(camera.global_position.x, camera.global_position.z) + 0.25)
	camera.look_at(_player.global_position + Vector3.UP * at_height)
	camera.current = true
	await _snap(title)
	camera.queue_free()
	_player.camera_rig.camera.current = true


func _scene_slope() -> void:
	await _start()
	DebugCommands.new(_game).run("time 10:30")
	_ui.visible = false
	var at := _find_slope(0.55)
	_game._set_the_stage(at)
	_game.grass.visible = false
	var rise := _slope_at(Vector2(at.x, at.z))
	print("slope ms: %.2f" % rise.length())
	var up := atan2(-rise.x, -rise.y)
	for i in 3:
		_player.place_at(at + Vector3.UP * 0.05, up + [0.0, PI * 0.5, PI][i])
		_player.camera_rig.yaw = up + [0.0, PI * 0.5, PI][i]
		await _frames(12)
		await _portrait("slope_stand_%s" % ["up", "across", "down"][i], Vector3(2.3, 0.75, 0.0) if i != 1 else Vector3(0.0, 0.9, -2.4))
	for i in 2:
		_player.place_at(at + Vector3.UP * 0.05, up + [0.0, PI][i])
		_player.camera_rig.yaw = up + [0.0, PI][i]
		_player.input.move = Vector2(0, -0.4)
		await _frames(13)
		await _portrait("slope_walk_%s" % ["up", "down"][i], Vector3(2.6, 0.9, 0.0), 0.8)
		_player.input.clear()


func _scene_stairs() -> void:
	await _start()
	DebugCommands.new(_game).run("time 10:30")
	_ui.visible = false
	var open := Building.new(_player.global_position + Basis(Vector3.UP, _player.facing()) * Vector3(-3.6, 0.35, -8.0), _player.facing())
	for x in 2:
		Huts.add(open, &"foundation", x, 0, 0)
	Huts.add(open, &"stairs", 0, 0, 0, 0, 3)
	_game.buildings.add(open)
	_game.buildings.focus_on(_player.global_position)
	await _frames(4)
	var across := _player.facing() - PI * 0.5
	for i in 2:
		_player.place_at(open.frame * (Vector3(1.3, 0.75, 1.2) if i == 0 else Vector3(0.25, 0.1, 1.2)), across)
		_player.camera_rig.yaw = across
		if i == 1:
			_player.input.move = Vector2(0, -0.4)
		await _frames(12 if i == 0 else 9)
		await _portrait(["stairs_stand", "stairs_walk"][i], Vector3(2.5, 0.9, 0.0), 0.7)
		_player.input.clear()


## Six moments of a movement, at the thing it is meant for.
func _moments(title: String, count: int, gap: int, side: Vector3) -> void:
	for i in count:
		await _portrait("%s_%d" % [title, i], side, 0.95)
		await _frames(gap)


func _scene_axe() -> void:
	await _start()
	DebugCommands.new(_game).run("time 10:30")
	DebugCommands.new(_game).run("give stone_axe 1")
	_ui.visible = false
	_stand_by(_nearest(&"fir"), 1.15, 0.4)
	await _frames(8)
	_player.input.interact_held = true
	await _frames(3)
	await _moments("axe", 6, 1, Vector3(2.4, 1.2, -1.6))
	_player.input.clear()


func _scene_pickaxe() -> void:
	await _start()
	DebugCommands.new(_game).run("time 10:30")
	DebugCommands.new(_game).run("give stone_pickaxe 1")
	_ui.visible = false
	_stand_by(_nearest(&"boulder"), 1.4, 0.4)
	await _frames(8)
	_player.input.interact_held = true
	await _frames(4)
	await _moments("pickaxe", 5, 1, Vector3(2.4, 1.2, -1.6))
	_player.input.clear()


func _scene_berries() -> void:
	await _start()
	DebugCommands.new(_game).run("time 10:30")
	_ui.visible = false
	_stand_by(_nearest(&"berry_bush"), 1.1, 0.4)
	await _frames(8)
	_player.input.interact_held = true
	await _frames(5)
	await _moments("berries", 3, 2, Vector3(2.4, 1.2, -1.6))
	_player.input.clear()


func _scene_sleep() -> void:
	await _start()
	DebugCommands.new(_game).run("time 20:15")
	_ui.visible = false
	var turn := _player.facing()
	var ahead := Basis(Vector3.UP, turn) * Vector3.FORWARD
	var spot := _player.global_position + ahead * 1.3
	spot.y = _game.world.height_at(spot.x, spot.z)
	var mat := _game.stations.place(load("res://data/stations/reed_mat.tres") as StationDefinition, spot, turn + 1.2)
	await _frames(6)
	_game.sleeper.begin(0.7) if mat == null else _game.fall_asleep(mat)
	await _frames(10)
	await _portrait("sleep_0", Vector3(-1.6, 2.0, -2.6), 0.3)
	await _frames(24)
	await _portrait("sleep_1", Vector3(-1.6, 2.0, -2.6), 0.2)
	_game.sleeper.end("")
	await _frames(1)
	await _portrait("sleep_2", Vector3(-1.6, 2.0, -2.6), 0.2)
	await _frames(9)
	await _portrait("sleep_3", Vector3(-1.6, 2.0, -2.6), 0.5)
	await _frames(20)
	await _portrait("sleep_4", Vector3(-1.6, 2.0, -2.6), 0.8)


func _scene_jump() -> void:
	await _start()
	DebugCommands.new(_game).run("time 10:30")
	_ui.visible = false
	_player.input.move = Vector2(0, -1)
	await _frames(14)
	_player.input.jump = true
	for i in 5:
		await _frames(2)
		await _portrait("jump_%d" % i, Vector3(2.8, 0.9, 0.0), 0.9)
	_player.input.clear()
