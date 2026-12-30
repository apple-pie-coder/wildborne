extends "res://tests/support/site_shot.gd"
## Development aid: photographs the player's own animals, their pens and riding.
## SHOT=keep_shot tools/photos.sh SCENE

var _eye: Camera3D


func _own(id: StringName, at: Vector3, look: int = 0, turned: float = 0.0) -> KeptAnimal:
	var habitat := _game.wildlife.habitat
	var knows := _game.livestock.add(habitat.species[habitat.index_of(id)], look, at)
	for i in 40:
		if knows.body != null:
			break
		await _frames(1)
	if knows.body != null:
		knows.body._yaw = turned
		knows.body.facts.alarm = 0.0
	return knows


func _look(from: Vector3, to: Vector3, wide: float = 50.0) -> void:
	if _eye == null:
		_eye = Camera3D.new()
		_game.add_child(_eye)
	_eye.fov = wide
	_view(_eye, from, to)


func _on_ground(at: Vector3, above: float = 0.0) -> Vector3:
	return Vector3(at.x, _game.world.height_at(at.x, at.z) + above, at.z)


## A slope of about `rise` metres a metre without trees, looking along it.
func _on_a_slope(rise: float) -> Vector3:
	await _start()
	var start := _game.world.sampler.spawn_point
	var best := start
	var off := INF
	for i in range(1, 6000):
		var at := Vector2(start.x, start.z) + Vector2.from_angle(i * 2.4) * sqrt(i) * 14.0
		var here := _game.world.height_at(at.x, at.y)
		var steep := absf(_game.world.height_at(at.x + 2.0, at.y) - _game.world.height_at(at.x - 2.0, at.y)) * 0.25
		if range(8).any(func(k: int) -> bool: return _game.world.water_depth(at.x + cos(k * 0.8) * 12.0, at.y + sin(k * 0.8) * 12.0) > 0.0):
			continue
		if absf(steep - rise) < off and _game.world.solid_resources_near(Vector3(at.x, here, at.y), 5.0).is_empty():
			off = absf(steep - rise)
			best = Vector3(at.x, here, at.y)
			if off < 0.03:
				break
	print("NOTE slope off by ", off)
	_player.place_at(_on_ground(best + Vector3(0, 0, 7.0), 0.05), 0.0)
	_game.world.focus_on(_player.global_position)
	await _frames(14)
	return best


func _pen(at: Vector3, width: int = 4, depth: int = 3) -> Building:
	var middle := at + Vector3(0, 0, -6.5)
	for thing in _game.world.solid_resources_near(middle, 14.0):
		_game.world.mark_harvested(thing)
	var building := Building.new(middle - Vector3(width, 0.0, depth) * BuildingGrid.CELL * 0.5, 0.0)
	print("NOTE pen ", Huts.pen(building, width, depth, _game.world.height_at))
	_game.buildings.add(building)
	_game.buildings.focus_on(_player.global_position)
	return building


func _scene_yard() -> void:
	var at := await _on_open_ground()
	_ui.visible = false
	var fence := _pen(at)
	var trough := _game.stations.place(load("res://data/stations/trough.tres"), _on_ground(at + Vector3(-2.4, 0, -4.6)), 0.2)
	trough.state._set_water(trough.state.definition.most_water)
	trough.state.storage.add(Session.catalogue.find(&"hay"), 8)
	var nest := _game.stations.place(load("res://data/stations/nest.tres"), _on_ground(at + Vector3(2.6, 0, -4.2)), 0.2)
	nest.state.output.add(Session.catalogue.find(&"egg"), 4)
	await _own(&"goat", _on_ground(at + Vector3(-1.2, 0, -6.2)), 0, 1.1)
	await _own(&"goat", _on_ground(at + Vector3(0.6, 0, -8.0)), 1, -0.9)
	var kid := await _own(&"goat", _on_ground(at + Vector3(0.2, 0, -5.8)), 2, 2.0)
	kid.grown = 0.2
	kid.body.grow_to(0.2)
	await _own(&"fowl", _on_ground(at + Vector3(1.8, 0, -5.2)), 0, 1.6)
	await _own(&"fowl", _on_ground(at + Vector3(3.2, 0, -5.8)), 1, -1.3)
	var horse := await _own(&"horse", _on_ground(at + Vector3(-2.2, 0, -8.4)), 0, 1.2)
	horse.has_halter = true
	horse.body.show_gear(true, true)
	_look(at + Vector3(-1.5, 2.3, 1.6), at + Vector3(0.2, 0.5, -6.4), 58.0)
	await _frames(4)
	await _snap("yard_far")
	_look(at + Vector3(-3.4, 1.5, -2.2), _on_ground(at + Vector3(-1.6, 0, -5.4), 0.4), 50.0)
	await _frames(1)
	await _snap("yard_trough")
	_look(at + Vector3(2.2, 1.2, -2.6), _on_ground(at + Vector3(2.6, 0, -4.8), 0.2), 42.0)
	await _frames(1)
	await _snap("yard_nest")
	var shut := fence.frame * _gate(fence).centre()
	_look(shut + Vector3(0.4, 1.0, 2.4), shut, 50.0)
	await _frames(1)
	await _snap("yard_shut")
	_game.buildings.toggle_door(fence, _gate(fence), at)
	await _frames(14)
	var gate := fence.frame * _gate(fence).centre()
	_look(gate + Vector3(-1.6, 1.4, 2.6), gate + Vector3(0, 0.3, 0), 50.0)
	await _frames(1)
	await _snap("yard_gate")


func _gate(fence: Building) -> PlacedPart:
	for placed in fence.parts():
		if placed.part.is_gate:
			return placed
	return null


func _mounted(at: Vector3, turned: float) -> KeptAnimal:
	var horse := await _own(&"horse", _on_ground(at), 0, turned)
	horse.has_halter = true
	horse.water = 1.4
	horse.food = 1.4
	horse.body.show_gear(true, true)
	_player.camera_rig.yaw = turned
	print("NOTE mounted ", _player.rider.mount(horse.body), " ", _player.rider.problem(horse.body))
	await _frames(12)
	return horse


func _from_the_side(horse: KeptAnimal, side: float, ahead: float, up: float, wide: float = 40.0) -> void:
	var frame := Basis(Vector3.UP, horse.body.rotation.y)
	_look(horse.body.global_position + frame * Vector3(side, up, -ahead), horse.body.global_position + Vector3(0, 1.25, 0), wide)


func _scene_ride() -> void:
	var at := await _on_open_ground()
	_game.world.clock.total_minutes = floorf(_game.world.clock.total_minutes / 1440.0) * 1440.0 + 660.0
	_ui.visible = false
	var horse := await _mounted(at + Vector3(0, 0, -3), 0.0)
	_from_the_side(horse, 4.2, 0.6, 1.5)
	await _frames(1)
	await _snap("ride_side")
	_from_the_side(horse, 1.7, 3.4, 1.7)
	await _frames(1)
	await _snap("ride_front")
	_player.input.move = Vector2(0.0, -1.0)
	await _frames(14)
	_from_the_side(horse, 4.2, 1.6, 1.5)
	await _frames(1)
	await _snap("ride_trot")
	_player.input.sprint = true
	await _frames(16)
	_from_the_side(horse, 4.6, 2.4, 1.5)
	await _frames(1)
	await _snap("ride_gallop")
	_player.camera_rig.camera.make_current()
	_ui.visible = true
	await _frames(3)
	await _snap("ride_behind")


func _scene_slope() -> void:
	var at := await _on_a_slope(0.42)
	_ui.visible = false
	for pair: Array in [[&"goat", 0.0, 0.0], [&"horse", -2.6, 0.0], [&"fowl", 1.2, 0.8]]:
		var there := _on_ground(at + Vector3(0.0, 0, pair[1]))
		var knows := await _own(pair[0], there, 0, PI * 0.5)
		knows.body._yaw = PI * 0.5
	for id: StringName in [&"wolf", &"boar"]:
		var herd := _game.wildlife.summon(id, _on_ground(at + Vector3(2.4 if id == &"wolf" else 4.6, 0, -1.2)), 1)
		herd.members[0]._yaw = -PI * 0.5
	await _frames(8)
	_look(_on_ground(at + Vector3(1.0, 0, 5.4), 1.0), _on_ground(at + Vector3(0.8, 0, 0.0), 0.5), 50.0)
	await _frames(1)
	await _snap("slope_all")
	_look(_on_ground(_nearest_goat() + Vector3(0.2, 0, 2.6), 0.5), _on_ground(_nearest_goat(), 0.35), 42.0)
	await _frames(1)
	await _snap("slope_goat")


func _scene_window() -> void:
	var at := await _on_open_ground()
	var hour := func(knows: KeptAnimal) -> void: _player.actions.animal_opened.emit(knows)
	var goat := await _own(&"goat", _on_ground(at + Vector3(0.6, 0, -2.6)), 0, 1.3)
	goat.food = 0.9
	goat.water = 0.4
	_have({&"hay": 3, &"wooden_bowl": 1, &"stone_knife": 1})
	hour.call(goat)
	await _frames(6)
	await _snap("window_goat")
	_ui.open(GameUI.Screen.NONE)
	var horse := await _own(&"horse", _on_ground(at + Vector3(-1.8, 0, -3.6)), 1, 1.0)
	horse.rename("Bartholomew the Third of Alder")
	horse.has_halter = true
	horse.bags = Inventory.new(horse.kind.bag_slots)
	horse.bags.add(Session.catalogue.find(&"log"), 2)
	horse.food = 0.0
	horse.water = 0.0
	hour.call(horse)
	await _frames(6)
	await _snap("window_horse")
	_ui.open(GameUI.Screen.NONE)
	var hen := await _own(&"fowl", _on_ground(at + Vector3(1.4, 0, -2.0)), 0, 1.0)
	hen.trust = 0.5
	hour.call(hen)
	await _frames(6)
	await _snap("window_hen")


func _scene_meadow() -> void:
	if _game != null:
		_ui.open(GameUI.Screen.NONE)
	await _place("meadow")
	_have({&"stone_knife": 1})
	var at := _player.global_position
	for i in 26:
		_game.world.meadow.cut(at + Vector3((i % 5 - 2) * 0.6, 0, -2.0 - (i / 5) * 0.6))
	await _frames(10)
	_player.camera_rig.pitch = -0.35
	await _frames(6)
	await _snap("meadow_mown")


func _nearest_goat() -> Vector3:
	for knows in _game.livestock.kept:
		if knows.kind.id == &"goat" and knows.body != null:
			return knows.body.global_position
	return _player.global_position


func _scene_map() -> void:
	var at := await _on_open_ground()
	for i in 3:
		await _own(&"goat", _on_ground(at + Vector3(4.0 + i, 0, -9.0)), i % 2)
	await _own(&"fowl", _on_ground(at + Vector3(-9.0, 0, -4.0)))
	await _own(&"horse", _on_ground(at + Vector3(12.0, 0, 11.0)))
	_player.camera_rig.pitch = -0.15
	await _frames(10)
	await _snap("map_mini")
	_ui.open(GameUI.Screen.MAP)
	await _frames(8)
	await _snap("map_open")
	_ui.open(GameUI.Screen.NONE)


func _scene_store() -> void:
	var at := await _on_open_ground()
	var trough := _game.stations.place(load("res://data/stations/trough.tres"), _on_ground(at + Vector3(0.3, 0, -2.0)), 0.2)
	trough.state._set_water(6.0)
	trough.state.storage.add(Session.catalogue.find(&"hay"), 5)
	_have({&"barley_grain": 8, &"hay": 2})
	_player.camera_rig.pitch = -0.45
	await _frames(10)
	await _snap("store_look")
	_ui._station = trough
	_ui.open(GameUI.Screen.STORAGE)
	await _frames(6)
	await _snap("store_trough")
