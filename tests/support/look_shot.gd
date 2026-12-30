extends "res://tests/support/sea_shot.gd"
## Development aid: photographs what the version "The look" is about: fir boughs, trees at the
## distance where their models change, steep rock, shadows of clouds, water at night, rooms.
## SHOT=look_shot tools/photos.sh SCENE

var _eye: Camera3D


## A camera of its own, so that nobody stands in the picture.
func _from(at: Vector3, towards: Vector3, wide: float = 60.0) -> void:
	if _eye == null:
		_eye = Camera3D.new()
		_eye.far = 6000.0
		_game.add_child(_eye)
	_eye.fov = wide
	_eye.look_at_from_position(at, towards)
	_eye.current = true


func _calm(cloud: float = 0.1, wind: float = 0.12) -> void:
	var sky := SkyState.new()
	sky.cloud = cloud
	sky.wind = wind
	sky.wind_angle = 0.6
	_game.world.weather.forced = sky
	_ui._hud.visible = false
	Settings.write(&"show_guide", false)


## Into the middle of a kind of land, or onto a height with a wide view.
func _go(title: String) -> void:
	var island := _game.world.sampler as IslandSampler
	var home := Vector2(island.spawn_point.x, island.spawn_point.z)
	var spot := home
	if title == "height":
		var highest := -INF
		for i in 3000:
			var at := home + Vector2.from_angle(i * 2.4) * sqrt(i) * 16.0
			var ground := island.height(at.x, at.y)
			if ground > highest and island.normal(at.x, at.y).y > 0.75:
				highest = ground
				spot = at
	else:
		for biome in island.biomes:
			if biome.id == StringName(title):
				spot = island.nearest_place(biome, home)
	_player.place_at(Vector3(spot.x, island.height(spot.x, spot.y) + 0.1, spot.y), 0.0)


func _nearest_fir(at: Vector3, least: float = 0.0) -> PlacedResource:
	var best: PlacedResource
	for chunk: ResourceChunk in _game.world.find_children("*", "ResourceChunk", true, false):
		for one in chunk.resources:
			var away := one.transform.origin.distance_to(at)
			if one.definition.id == &"fir" and one.variant == 0 and away > least and (best == null or away < best.transform.origin.distance_to(at)):
				best = one
	return best


func _scene_fir() -> void:
	await _start()
	_calm()
	_hours(10.5)
	_go("forest")
	await _settle()
	var tree := _nearest_fir(_player.global_position).transform.origin
	var sun := _game.world.get_node("Sun") as DirectionalLight3D
	var lit := sun.global_basis.z * Vector3(1, 0, 1)
	lit = lit.normalized().rotated(Vector3.UP, 0.5)
	for view: Array in [["bough", 3.4, 2.7, 3.3, 50.0], ["fir", 9.0, 1.7, 5.5, 65.0], ["wood", 32.0, 6.0, 8.0, 60.0]]:
		var at := tree + lit * float(view[1])
		at.y = _game.world.height_at(at.x, at.z) + float(view[2])
		_from(at, tree + Vector3.UP * float(view[3]), view[4])
		await _frames(4)
		await _snap("look_%s" % view[0])


## The same trees from a little nearer each time. `look_step_0` and so on.
func _scene_step() -> void:
	await _start()
	_calm()
	_hours(11.0)
	_player.place_at(_game.world.sampler.spawn_point + Vector3.UP * 0.1, 0.0)
	await _settle()
	var from := _game.world.sampler.spawn_point + Vector3.UP * 2.2
	from.y = _game.world.height_at(from.x, from.z) + 2.2
	var tree := _nearest_fir(from, 80.0).transform.origin
	var way := (tree - from) * Vector3(1, 0, 1)
	for i in 5:
		var at := tree - way.normalized() * (100.0 - i * 6.0)
		at.y = _game.world.height_at(at.x, at.z) + 3.0
		_from(at, tree + Vector3.UP * 5.0, 14.0)
		await _frames(4)
		await _snap("look_step_%d" % i)


## The steepest slope with rock within reach.
func _cliff(from: float, to: float) -> Vector3:
	var land := _game.world.sampler as IslandSampler
	var best := Vector3.ZERO
	var least := 2.0
	for i in 9000:
		var at := Vector2.from_angle(i * 2.4) * lerpf(from, to, i / 9000.0)
		var up := land.normal(at.x, at.y).y
		var wide := land.normal(at.x + 6.0, at.y).y + land.normal(at.x - 6.0, at.y).y + land.normal(at.x, at.y + 6.0).y + land.normal(at.x, at.y - 6.0).y
		if up + wide * 0.25 < least and land.height(at.x, at.y) > 6.0:
			least = up + wide * 0.25
			best = Vector3(at.x, land.height(at.x, at.y), at.y)
	print("NOTE steepest %.2f at %s" % [least * 0.5, best])
	return best


func _scene_rock() -> void:
	await _start()
	_calm()
	_hours(11.0)
	var spot := _cliff(100.0, 1900.0)
	var slope := (_game.world.sampler as IslandSampler).normal(spot.x, spot.z) * Vector3(1, 0, 1)
	slope = slope.normalized()
	_player.place_at(spot + slope * 14.0 + Vector3.UP * 12.0, 0.0)
	_player.set_physics_process(false)
	await _settle()
	for view: Array in [["near", 6.0, 0.6], ["mid", 24.0, 0.4], ["far", 80.0, 0.0]]:
		var at := spot + slope.rotated(Vector3.UP, view[2]) * float(view[1])
		at.y = maxf(_game.world.height_at(at.x, at.z) + 1.7, spot.y - float(view[1]) * 0.1)
		_from(at, spot, 60.0)
		await _frames(4)
		await _snap("look_rock_%s" % view[0])
	_player.set_physics_process(true)


func _scene_clouds() -> void:
	await _start()
	_calm(0.42, 0.3)
	_hours(12.5)
	_go("height")
	await _settle()
	await _renew_sky()
	var at := _player.global_position + Vector3.UP * 14.0
	var home := _game.world.sampler.spawn_point
	_from(at, Vector3(home.x, 0.0, home.z), 75.0)
	await _snap("look_clouds_0")
	# A cloud over the forest below while the sun shines here, and the other way round.
	var look := _game.day_night
	var sun := (_game.world.get_node("Sun") as DirectionalLight3D).global_basis.z
	var away := Vector2(home.x, home.z) - Vector2(at.x, at.z)
	var there := Vector2(at.x, at.z) + away.normalized() * 700.0
	var cover := lerpf(0.12, 1.0, 0.42)
	for shot: Array in [["below", there, Vector2(at.x, at.z)], ["here", Vector2(at.x, at.z), there]]:
		for i in 4000:
			var drift := Vector2(i * 7.3, i * 3.1)
			if Clouds.thickness(Clouds.before_the_sun(shot[1], sun, drift * 0.001), cover) > 0.85 and Clouds.thickness(Clouds.before_the_sun(shot[2], sun, drift * 0.001), cover) < 0.02:
				look._drift = drift
				break
		await _renew_sky()
		await _frames(4)
		print("NOTE sun %.2f sheet %s drawn %s takes %s" % [(_game.world.get_node("Sun") as DirectionalLight3D).light_energy, look._cloud_shadow.visible, CloudShadow.is_drawn, look._cloud_shadow._look.get_shader_parameter(&"takes")])
		await _snap("look_clouds_%s" % shot[0])


## At the lake with a fire on the shore, the moon over the water.
func _scene_night() -> void:
	var way := await _at_the_lake()
	_calm(0.05, 0.15)
	_hours(21.3)
	await _frames(4)
	var fire_at := _player.global_position + way.cross(Vector3.UP) * 6.0 - way * 1.5
	fire_at.y = _game.world.height_at(fire_at.x, fire_at.z)
	var fire := _game.stations.place(load("res://data/stations/campfire.tres") as StationDefinition, fire_at, 0.0)
	fire.state.fuel_minutes = 300.0
	fire.state.light()
	await _frames(40)
	await _renew_sky()
	for one: FireView in get_tree().get_nodes_in_group(FireView.GROUP):
		print("NOTE fire %s shines %.2f, burning %s, hidden %s" % [one.flame_at(), one.shine(), one.is_burning, _game.buildings.hides_light_at(one.flame_at())])
	print("NOTE lights %d, eye %s" % [_game.water_lights.shown(), get_viewport().get_camera_3d().global_position])
	var moon := (_game.world.get_node("Moon") as DirectionalLight3D).global_basis.z
	var middle := _player.global_position + way * 34.0
	middle.y = _game.world.water_level_at(middle.x, middle.z)
	var flat := (moon * Vector3(1, 0, 1)).normalized()
	var centre := Vector3(_game.world.sampler.lake_centre.x, middle.y, _game.world.sampler.lake_centre.y)
	for view: Array in [["fire", middle + Vector3.UP * 1.6, fire_at + Vector3.UP * 0.4, 45.0], ["moon", centre - flat * 45.0 + Vector3.UP * 1.7, centre + Vector3.UP * 2.0, 75.0]]:
		_from(view[1], view[2], view[3])
		await _frames(12)
		await _snap("look_night_%s" % view[0])


## Rooms at noon: a hut with everything open, with all of it shut, by night with a fire, and
## from outside. Then a long hall.
func _scene_room() -> void:
	await _start()
	_calm()
	_hours(12.0)
	var at := _game.world.sampler.spawn_point
	_player.place_at(Vector3(at.x, _game.world.height_at(at.x, at.z) + 0.05, at.z), 0.0)
	await _settle()
	await _renew_sky()
	CheatCommands.new(_game).run("build hut")
	await _settle()
	var house: Building = _game.buildings.near(_player.global_position, 40.0)[0]
	var middle := _middle_of(house)
	var light := _game.buildings.view_of(house).room_light
	var doors := house.parts().filter(func(placed: PlacedPart) -> bool: return placed.part.layer == BuildingPart.Layer.DOOR)
	print("NOTE %d doors and shutters" % doors.size())
	for state: String in ["open", "shut"]:
		for door: PlacedPart in doors:
			if door.is_open != (state == "open"):
				house.toggle_door(door)
		_player.place_at(middle + Vector3.UP * 0.3 + house.frame.basis.x * 1.4, 0.0)
		_game.day_night.indoors = 1.0
		await _frames(30)
		light.finish()
		await _frames(12)
		for i in 2:
			var way: Vector3 = house.frame.basis * Vector3.FORWARD.rotated(Vector3.UP, i * PI + 0.6)
			_from(middle - way * 1.5 + Vector3.UP * 1.65, middle + way * 3.0 + Vector3.UP * 0.9, 80.0)
			await _frames(2)
			await _snap("look_room_%s_%d" % [state, i])
	_hours(22.0)
	await _frames(4)
	var fire := _game.stations.place(load("res://data/stations/campfire.tres") as StationDefinition, middle - house.frame.basis.x * 1.2, 0.0)
	fire.state.fuel_minutes = 300.0
	fire.state.light()
	await _frames(40)
	_from(middle + house.frame.basis.x * 1.8 + house.frame.basis.z * 1.5 + Vector3.UP * 1.65, middle - house.frame.basis.x * 1.8 - house.frame.basis.z + Vector3.UP * 0.8, 80.0)
	await _frames(8)
	await _snap("look_room_night")
	fire.state.fuel_minutes = 0.0
	_hours(12.0)
	for door: PlacedPart in doors:
		house.toggle_door(door)
	_player.place_at(middle + house.frame.basis.z * 9.0 + Vector3.UP * 0.3, 0.0)
	_game.day_night.indoors = 0.0
	await _frames(40)
	_from(middle + house.frame.basis.z * 7.0 + house.frame.basis.x * 2.0 + Vector3.UP * 1.7, middle + Vector3.UP * 1.2, 60.0)
	await _frames(4)
	await _snap("look_room_outside")


func _scene_hall() -> void:
	await _start()
	_calm()
	_hours(12.0)
	var at := _game.world.sampler.spawn_point
	_player.place_at(Vector3(at.x, _game.world.height_at(at.x, at.z) + 0.05, at.z), 0.0)
	await _settle()
	await _renew_sky()
	CheatCommands.new(_game).run("build hall")
	await _settle()
	var house: Building = _game.buildings.near(_player.global_position, 40.0)[0]
	var middle := _middle_of(house)
	_player.place_at(middle + Vector3.UP * 0.3, 0.0)
	_game.day_night.indoors = 1.0
	await _frames(30)
	_game.buildings.view_of(house).room_light.finish()
	await _frames(12)
	for i in 2:
		var way: Vector3 = house.frame.basis * Vector3.FORWARD.rotated(Vector3.UP, i * PI + 0.35)
		_from(middle - way * 1.6 + Vector3.UP * 1.65, middle + way * 3.0 + Vector3.UP * 1.0, 80.0)
		await _frames(2)
		await _snap("look_hall_%d" % i)


func _middle_of(house: Building) -> Vector3:
	var cells: Array[Vector3] = []
	for placed: PlacedPart in house.parts():
		if placed.part.layer == BuildingPart.Layer.FLOOR and placed.part.on_ground:
			cells.append(house.frame * placed.transform().origin)
	var middle := Vector3.ZERO
	for cell in cells:
		middle += cell / cells.size()
	return middle
