extends "res://tests/support/place_shot.gd"
## The pictures of the front page: the game without its interface.
## RES=1600x900 SHOT=promo_shot tools/photos.sh SCENE, then tools/assets/build_banner.py for the title


func _clean() -> void:
	await _start()
	_ui.visible = false


func _scene_banner() -> void:
	await _clean()
	_game.world.clock.total_minutes = 8.6 * 60.0
	await _renew_sky()
	_player.camera_rig.pitch = -0.06
	_player.input.move = Vector2(0, -1)
	_player.input.walk = true
	await _frames(20)
	await _snap("promo_banner")
	_player.input.clear()


func _scene_night() -> void:
	await _clean()
	var fire := await _light_fire(20.6)
	await _renew_sky()
	_player.select_slot(5)
	_player.camera_rig.yaw += 0.75
	_player.camera_rig.pitch = -0.1
	fire.settle()
	await _frames(12)
	await _snap("promo_night")


func _scene_deer_herd() -> void:
	await _on_the_heath("8:00")
	_ui.visible = false
	_game.wildlife.presence.is_dead = true
	var deer := _bring(&"deer", 9.0, 0.0, 5, 1.7)
	await _frames(16)
	var middle := Vector3.ZERO
	for one in deer:
		middle += one.global_position / deer.size()
	_player.visible = false
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 46.0
	# From the side, a little ahead of them, with the sun behind the camera.
	eye.global_position = middle + Basis(Vector3.UP, _player.camera_rig.yaw) * Vector3(8.0, 1.5, -3.5)
	eye.global_position.y = _game.world.height_at(eye.global_position.x, eye.global_position.z) + 1.5
	eye.look_at(middle + Vector3.UP * 0.9)
	eye.make_current()
	await _frames(3)
	await _snap("promo_deer")
	eye.queue_free()
	_player.visible = true
	_player.camera_rig.camera.make_current()


## A house of stone and timber under a roof that slopes to all sides, late in the day.
func _scene_house() -> void:
	await _clean()
	_game.grass.visible = true
	var base := _player.global_position
	var ahead := Basis(Vector3.UP, _player.facing())
	_game.world.clock.total_minutes = 17.2 * 60.0
	await _hut_views("hut")
	_ui.visible = false
	var eye := Camera3D.new()
	add_child(eye)
	_player.visible = false
	for view: Array in [["a", Vector3(-4.2, 1.7, 9.8), Vector3(2.6, 1.5, 2.2)], ["b", Vector3(9.4, 1.8, 8.4), Vector3(2.2, 1.5, 2.0)]]:
		_film(eye, view[1], view[2])
		await _frames(3)
		await _snap("promo_house_" + str(view[0]))
	eye.queue_free()
	_player.visible = true


## A furnished house by night: the hearth burns, a lamp and a torch light the walls.
func _scene_inside() -> void:
	await _raise("hut")
	var hut := _game.buildings.buildings[0]
	var turn := hut.frame.basis.get_euler().y
	CheatCommands.new(_game).run("time 21:10")
	await _frames(4)
	for thing: Array in [["hearth", 2.4, 0.55, 0.0], ["bed", 0.75, 1.5, 0.0], ["chest", 4.2, 0.6, 0.0], ["storage_basket", 4.3, 1.6, 0.3], ["clay_lamp", 0.07, 3.3, PI * 0.5], ["torch_holder", 4.73, 2.6, -PI * 0.5]]:
		var is_light: bool = thing[0] in ["clay_lamp", "torch_holder"]
		var station := _game.stations.place(load("res://data/stations/%s.tres" % thing[0]) as StationDefinition, hut.frame * Vector3(thing[1], 1.55 if is_light else 0.0, thing[2]), turn + thing[3])
		if station.state.definition.burns:
			station.state.fuel_minutes = 400.0
			station.state.light()
			station.settle()
	_ui.visible = false
	_player.place_at(hut.frame * Vector3(3.4, 0.1, 2.0), turn + PI * 0.9)
	# Looked at from outside, the figure keeps its head.
	Settings.write(&"own_eyes", false)
	var eye := Camera3D.new()
	add_child(eye)
	await _frames(20)
	await _renew_sky()
	_film(eye, Vector3(4.0, 1.75, 4.45), Vector3(1.6, 0.85, 0.6))
	await _frames(3)
	await _snap("promo_home")
	_film(eye, Vector3(0.45, 1.75, 4.45), Vector3(3.0, 0.85, 0.7))
	await _frames(3)
	await _snap("promo_home_b")
	Settings.write(&"own_eyes", true)


func _scene_places() -> void:
	await _clean()
	CheatCommands.new(_game).run("time 16:10")
	await _face(_first(&"camp"), Vector3(3.6, 0, 1.6), Vector3(-0.2, 0, -0.8), -0.12)
	await _snap("promo_camp")
	CheatCommands.new(_game).run("give lantern 1")
	_hold(&"lantern")
	await _stand_in(_first(&"cave_painted"), Vector3(1.6, 0, -20.0), -0.15, 0.03)
	await _frames(6)
	await _snap("promo_cave")


func _scene_sky_winter() -> void:
	await _clean()
	await _under_the_sky("promo_winter", "winter", "drizzle", 14)


func _scene_sky_storm() -> void:
	await _clean()
	await _under_the_sky("promo_storm", "summer", "storm", 5)


## Out on the lake in the evening, a chest on board.
func _scene_raft() -> void:
	await _clean()
	_game.world.clock.total_minutes = 18.1 * 60.0
	await _renew_sky()
	var lake := _game.world.sampler.lake_centre
	var from := Vector2(_player.global_position.x, _player.global_position.z)
	var way := (lake - from).normalized()
	var spot := from
	while _game.world.water_depth(spot.x, spot.y) < 1.2:
		spot += way
	spot += way * 30.0
	var raft := _game.stations.place(load("res://data/stations/raft.tres"), Vector3(spot.x, _game.world.water_level_at(spot.x, spot.y), spot.y), atan2(-way.x, -way.y)) as Raft
	_player.place_at(raft.to_global(Vector3(-0.5, Raft.DECK + 0.03, 0.6)), raft.rotation.y)
	_player.inventory.add(load("res://data/items/paddle.tres"), 1)
	await _frames(12)
	_player.sailor.take_paddle(raft)
	_player.input.move = Vector2(0.0, -1.0)
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 42.0
	var number := 0
	for view: Array in [[Vector3(-7.5, 1.7, -7.0), 11], [Vector3(8.0, 1.5, -5.5), 4], [Vector3(6.5, 2.2, 8.5), 4], [Vector3(-9.0, 1.6, 4.5), 4]]:
		await _frames(view[1])
		eye.global_position = raft.to_global(view[0])
		eye.look_at(raft.to_global(Vector3(0.0, 1.15, 0.0)))
		eye.current = true
		await _snap("promo_raft_%d" % number)
		number += 1
	_player.input.clear()
	eye.queue_free()


## A house on posts in the hillside, with stairs down to the ground and a bridge to a lookout.
func _scene_hill() -> void:
	await _clean()
	_game.world.clock.total_minutes = 17.2 * 60.0
	var spot := Vector2(431.8, -88.0)
	var fall := _game.world.sampler.normal(spot.x, spot.y)
	var way := Vector3(fall.x, 0.0, fall.z).normalized()
	var top := Vector3(spot.x, _game.world.height_at(spot.x, spot.y) + 0.1, spot.y)
	_player.place_at(top, atan2(-way.x, -way.z))
	_game.world.focus_on(top)
	while not _game.world.is_settled():
		await get_tree().process_frame
	for thing in _game.world.solid_resources_near(top + way * 5.0, 15.0):
		_game.world.mark_harvested(thing)
	var house := Building.new(top + Vector3.UP * 0.35 + way * 1.5, atan2(-way.x, -way.z))
	for z in 4:
		for x in 2:
			Huts.add(house, &"platform", x, 0, -z)
	for x in 2:
		Huts.add(house, &"doorway" if x == 0 else &"window_wall", x, 0, 0, 0, 0)
		Huts.add(house, &"window_wall" if x == 0 else &"doorway", x, 0, -2, 0, 1)
	for z: int in [-1, -2]:
		Huts.add(house, &"window_wall", 0, 0, z, 1, 1)
		Huts.add(house, &"wall" if z == -1 else &"window_wall", 2, 0, z, 1, 0)
	for z: int in [-1, -2]:
		for x in 2:
			Huts.add(house, &"roof", x, 2, z, 0, 0 if z == -1 else 2)
	for side: int in [0, 2]:
		for z: int in [-1, -2]:
			Huts.add(house, &"gable", side, 2, z, 1, 1 if z == -1 else 0)
	Huts.add(house, &"door", 0, 0, 0, 0, 0)
	for x in 2:
		Huts.add(house, &"fence", x, 0, -3, 0, 0)
	Huts.add(house, &"fence", 0, 0, -3, 1, 0)
	Huts.add(house, &"platform", 2, 0, -3)
	for flight in 5:
		Huts.add(house, &"stairs", 2, -1 - flight, -4 - flight, 0, 2)
	var right := house.frame.basis.x
	var lookout := Building.new(house.frame * Vector3(12.0, 0.6, -5.0), house.frame.basis.get_euler().y - 0.3)
	Huts.add(lookout, &"platform", 0, 0, 0)
	for place: Array in [[0, 0, 0, 0], [1, 0, 0, 1]]:
		Huts.add(lookout, &"fence", place[0], place[1], place[2], place[3])
	var bridge := PlacedPart.new(Huts.part(&"bridge"), BuildingGrid.edge(Vector3i(2, 0, -3), 3), 1)
	bridge.span = house.frame.affine_inverse() * (lookout.frame * BuildingGrid.edge_centre(BuildingGrid.edge(Vector3i.ZERO, 1))) - BuildingGrid.edge_centre(bridge.at)
	bridge.ends = Vector2(0.2, 0.3)
	print("NOTE bridge ", house.problem_with(bridge), " ", bridge.span)
	if house.problem_with(bridge).is_empty():
		house.put(bridge)
	_game.buildings.add(house)
	_game.buildings.add(lookout)
	_player.place_at(house.frame * Vector3(5.6, 0.1, -6.2), house.frame.basis.get_euler().y)
	_game.buildings.focus_on(top)
	await _renew_sky()
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 48.0
	eye.current = true
	var number := 0
	for view: Array in [[Vector3(15.0, -1.8, -19.0), Vector3(4.0, 0.2, -5.0)], [Vector3(19.0, 3.2, -13.0), Vector3(3.6, 0.2, -4.0)]]:
		eye.global_position = house.frame * view[0]
		eye.global_position.y = maxf(eye.global_position.y, _game.world.height_at(eye.global_position.x, eye.global_position.z) + 1.1)
		eye.look_at(house.frame * view[1])
		await _frames(8)
		await _snap("promo_hill_%d" % number)
		number += 1
	eye.queue_free()


## Riding along the lake in the evening, and a pen in the morning.
func _scene_ride() -> void:
	await _clean()
	_game.world.clock.total_minutes = 17.6 * 60.0
	await _renew_sky()
	var lake := _game.world.sampler.lake_centre
	var spot := Vector2(_player.global_position.x, _player.global_position.z)
	var way := (lake - spot).normalized()
	while _game.world.water_depth(spot.x + way.x * 7.0, spot.y + way.y * 7.0) < 0.05:
		spot += way
	var along := Vector3(-way.y, 0.0, way.x)
	var yaw := atan2(-along.x, -along.z)
	for thing in _game.world.solid_resources_near(Vector3(spot.x, 0.0, spot.y), 26.0):
		_game.world.mark_harvested(thing)
	_player.place_at(Vector3(spot.x, _game.world.height_at(spot.x, spot.y) + 0.05, spot.y), yaw)
	_game.world.focus_on(_player.global_position)
	while not _game.world.is_settled():
		await get_tree().process_frame
	var kind := _game.wildlife.habitat.species[_game.wildlife.habitat.index_of(&"horse")]
	var horse := _game.livestock.add(kind, 0, _player.global_position + along * 2.0)
	horse.has_halter = true
	horse.bags = Inventory.new(kind.bag_slots)
	while horse.body == null:
		await get_tree().process_frame
	horse.body._yaw = yaw
	horse.body.show_gear(true, true)
	_player.rider.mount(horse.body)
	_player.camera_rig.yaw = yaw
	await _frames(12)
	_player.input.move = Vector2(0.0, -1.0)
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 40.0
	var number := 0
	for view: Array in [[Vector3(-4.6, 1.3, -3.4), 10], [Vector3(-5.4, 1.5, -1.2), 3], [Vector3(-3.6, 1.9, 5.2), 3], [Vector3(4.4, 1.2, -4.6), 3]]:
		await _frames(view[1])
		var frame := Transform3D(Basis(Vector3.UP, horse.body.yaw()), horse.body.global_position)
		eye.global_position = frame * (view[0] as Vector3)
		eye.global_position.y = maxf(eye.global_position.y, maxf(_game.world.height_at(eye.global_position.x, eye.global_position.z), 0.0) + 0.6)
		eye.look_at(frame * Vector3(0.0, 1.35, -0.3))
		eye.current = true
		await _snap("promo_ride_%d" % number)
		number += 1
	_player.input.clear()
	eye.queue_free()
