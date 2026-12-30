extends "res://tests/support/shore_shot.gd"
## Development aid: photographs what is below the water, the ice, nets, the still and the islets.
## SHOT=sea_shot tools/photos.sh SCENE


## Somewhere in the sea or in a lake with this much water over the ground. `kind` is what has
## to grow close by.
func _dive_spot(depth: float, is_sea: bool, kind: StringName = &"") -> Vector3:
	var land := _game.world.sampler
	var placer := ResourcePlacer.new(land, GameWorld.load_definitions())
	var start := Vector2(land.spawn_point.x, land.spawn_point.z) if not is_sea else Vector2.ZERO
	for ring: int in (range(80, 170) if is_sea else range(1, 90)):
		for i in 24:
			var at := start + Vector2.from_angle(i * TAU / 24.0 + ring) * ring * (24.0 if is_sea else 8.0)
			if not land.is_inside(at.x, at.y):
				continue
			var here := land.sample(at.x, at.y)
			if absf(here.y - here.x - depth) > 0.6 or land.is_salt_water(at.x, at.y) != is_sea:
				continue
			if kind == &"":
				return Vector3(at.x, here.y, at.y)
			for one in placer.place(Rect2(at.x - 10.0, at.y - 10.0, 20, 20)):
				if one.definition.id == kind:
					var spot := one.transform.origin
					return Vector3(spot.x, here.y, spot.z)
	return Vector3.INF


## The player under water beside a point, looking at it.
func _dive_beside(point: Vector3, gap: float = 2.2, over: float = 0.8) -> void:
	var yaw := 0.6
	var most := -1.0
	for i in 12:
		# From the deeper side.
		var turn := i * TAU / 12.0
		var deep := _game.world.sampler.sample(point.x + sin(turn) * (gap + 1.0), point.z + cos(turn) * (gap + 1.0))
		if deep.y - deep.x > most:
			most = deep.y - deep.x
			yaw = turn
	var at := point + Vector3(sin(yaw), 0.0, cos(yaw)) * gap
	at.y = maxf(_game.world.height_at(at.x, at.z), _game.world.height_at(point.x, point.z)) + over
	_player.place_at(Vector3(at.x, _game.world.water_level_at(at.x, at.z) - 0.9, at.z), yaw)
	_player.camera_rig.yaw = yaw
	await _settle()
	await _frames(8)
	if not _player.diver.dive():
		print("NOTE no dive in %.2f m" % most)
	_player.global_position = at
	await _frames(2)


func _hours(hour: float) -> void:
	var clock := _game.world.clock
	clock.total_minutes = floorf(clock.total_minutes / 1440.0) * 1440.0 + hour * 60.0


func _place_of(kind: StringName) -> Place:
	for place in _game.world.places.places:
		if place.definition.id == kind:
			return place
	return null


func _scene_sunken_ship() -> void:
	await _start()
	Settings.write(&"show_guide", false)
	_hours(12.0)
	_player.reads_devices = false
	var ship := _place_of(&"sunken_ship")
	for shot: Array in [["ship_above", 15.0, 4.6, -0.22, 0.4], ["ship_deck", 8.5, 2.4, -0.12, 1.9], ["ship_side", 10.0, 1.6, 0.05, 4.0]]:
		var away: Vector3 = Vector3(sin(shot[4]), 0.0, cos(shot[4])) * shot[1]
		await _dive_beside(ship.frame.origin, 3.0, 1.0)
		var at := ship.frame.origin + away
		at.y = _game.world.height_at(at.x, at.z) + shot[2]
		_player.global_position = at
		_player.camera_rig.yaw = shot[4]
		_player.camera_rig.pitch = shot[3]
		await _frames(26)
		_player.global_position = at
		await _frames(2)
		await _snap(shot[0])
	for i in 3:
		var find := _game.places.finds_at(ship)[i]
		await _dive_beside(find.transform.origin, 1.9, 0.5)
		_player.camera_rig.pitch = -0.3
		await _frames(20)
		await _snap("ship_find_%d" % i)


func _scene_castaway() -> void:
	await _start()
	Settings.write(&"show_guide", false)
	_hours(17.2)
	var camp := _place_of(&"castaway")
	for shot: Array in [["castaway_near", 7.5, 0.3, -0.16], ["castaway_far", 24.0, 3.0, -0.06]]:
		var at := camp.frame * Vector3(sin(shot[2]) * shot[1], 0.0, cos(shot[2]) * shot[1])
		at.y = _game.world.height_at(at.x, at.z) + 0.05
		var yaw := atan2(at.x - camp.at().x, at.z - camp.at().y)
		_player.place_at(at, yaw)
		_player.camera_rig.yaw = yaw
		_player.camera_rig.pitch = shot[3]
		await _settle()
		await _frames(10)
		await _snap(shot[0])


func _scene_under_sea() -> void:
	await _start()
	Settings.write(&"show_guide", false)
	_hours(12.0)
	for kind: StringName in [&"kelp", &"oyster_bed"]:
		var spot := _dive_spot(4.6, true, kind)
		if spot == Vector3.INF:
			print("NOTE no ", kind)
			continue
		spot.y = _game.world.height_at(spot.x, spot.z)
		await _dive_beside(spot, 2.0, 1.1)
		_player.camera_rig.pitch = -0.2
		await _frames(6)
		await _snap("under_%s" % kind)
		_player.camera_rig.pitch = 0.75
		await _frames(6)
		await _snap("under_%s_up" % kind)


func _scene_under_lake() -> void:
	await _start()
	Settings.write(&"show_guide", false)
	_hours(12.0)
	var spot := _dive_spot(2.6, false, &"pondweed")
	if spot == Vector3.INF:
		print("NOTE no pondweed")
		return
	spot.y = _game.world.height_at(spot.x, spot.z)
	await _dive_beside(spot, 1.8, 0.7)
	_player.camera_rig.pitch = -0.1
	await _frames(6)
	await _snap("under_lake")
	_hours(23.5)
	await _frames(10)
	await _snap("under_lake_night")
	_player.diver.breath = 0.2
	_player.input.jump = true
	await _frames(24)
	await _snap("under_lake_out")


func _freeze(metres: float) -> void:
	var ground := _game.world.weather.ground
	for i in ground.ice.size():
		ground.ice[i] = metres
	_game.ice_field.rebuild(_player.global_position)


func _turn_to(at: Vector3, pitch: float) -> void:
	var way := at - _player.global_position
	_player.camera_rig.yaw = atan2(-way.x, -way.z)
	_player.camera_rig.pitch = pitch


## Walking on a lake, cracks before it breaks, a hole with somebody at it, and a raft held fast.
func _scene_ice() -> void:
	await _start()
	Settings.write(&"show_guide", false)
	_player.reads_devices = false
	CheatCommands.new(_game).run("season winter")
	_hours(10.5)
	_have({&"stone_pickaxe": 1, &"fishing_rod": 1})
	var land := _game.world.sampler
	var from := Vector2(land.spawn_point.x, land.spawn_point.z)
	var at := from
	for i in 400:
		at = from.lerp(land.lake_centre, i / 400.0)
		if _game.world.water_depth(at.x, at.y) > 2.4:
			break
	_freeze(0.16)
	_player.place_at(Vector3(at.x, _game.world.water_level_at(at.x, at.y) + Ice.TOP + 0.02, at.y), 0.0)
	_freeze(0.16)
	_turn_to(Vector3(from.x, 0.0, from.y), -0.12)
	await _settle()
	await _frames(12)
	await _snap("ice_shore")
	_turn_to(Vector3(land.lake_centre.x, 0.0, land.lake_centre.y), -0.9)
	await _frames(8)
	await _snap("ice_target")
	var ahead := _player.camera_rig.forward()
	var spot := _player.global_position + Vector3(ahead.x, 0.0, ahead.z).normalized() * 1.1
	_game.world.ice.open(Vector2(spot.x, spot.z), PlayerActions.ICE_HOLE)
	await _frames(8)
	await _snap("ice_hole")
	_freeze(0.036)
	for i in 40:
		await _frames(1)
		if _game.ice_field.strain > 0.6:
			break
	await _snap("ice_cracks")
	for i in 80:
		await _frames(1)
		if _player.mode == PlayerMovement.Mode.SWIMMING:
			break
	await _frames(8)
	_player.camera_rig.pitch = -0.3
	await _frames(2)
	await _snap("ice_broken")


func _scene_net_and_still() -> void:
	await _start()
	Settings.write(&"show_guide", false)
	_hours(17.6)
	await _at_the_lake(0.0)
	var view := _player.camera_rig.forward()
	var way := Vector3(view.x, 0.0, view.z).normalized()
	var at := _player.global_position + way * 5.0
	at.y = _game.world.water_level_at(at.x, at.z)
	var net := _game.stations.place(load("res://data/stations/fishing_net.tres"), at, _player.camera_rig.yaw)
	net.state.output.add(Session.catalogue.find(&"raw_fish"), 5)
	net.state.changed.emit()
	_player.camera_rig.pitch = -0.3
	await _frames(20)
	await _snap("net_from_shore")
	var side := Vector3(way.z, 0.0, -way.x)
	var still_at := _player.global_position - way * 1.0 + side * 2.4
	still_at.y = _game.world.height_at(still_at.x, still_at.z)
	var still := _game.stations.place(load("res://data/stations/still.tres"), still_at, _player.camera_rig.yaw + 0.5)
	still.state.fuel_minutes = 300.0
	still.state.is_lit = true
	still.state.changed.emit()
	_turn_to(still_at, -0.35)
	await _frames(40)
	await _snap("still_burning")
	await _dive_beside(net.global_position, 2.6, 0.7)
	_turn_to(net.global_position, 0.05)
	await _frames(10)
	await _snap("net_below")


## The outer island as one sees it from the closest beach of the main one.
func _scene_outer_island() -> void:
	await _start()
	Settings.write(&"show_guide", false)
	_hours(15.0)
	var land := _game.world.sampler
	var islet := (land as IslandSampler).plan.islets[0]
	var middle := Vector2(islet.x, islet.y)
	var best := Vector2.INF
	for i in 360:
		var way := Vector2.from_angle(i * TAU / 360.0)
		var out := islet.z
		while out < 1900.0:
			out += 12.0
			var there := middle + way * out
			if not land.is_inside(there.x, there.y):
				break
			var here := land.sample(there.x, there.y)
			if here.x > here.y + 1.2 and land.islet_at(there.x, there.y) < 0:
				if best == Vector2.INF or best.distance_to(middle) > out:
					best = there
				break
	print("NOTE coast %s, %.0f m from its middle" % [best, best.distance_to(middle)])
	var yaw := atan2(best.x - middle.x, best.y - middle.y)
	_player.place_at(Vector3(best.x, land.height(best.x, best.y) + 0.05, best.y), yaw)
	_player.camera_rig.yaw = yaw
	_player.camera_rig.pitch = -0.02
	await _settle()
	await _frames(12)
	await _snap("islet_from_coast")


func _scene_sea_fish() -> void:
	await _start()
	Settings.write(&"show_guide", false)
	_hours(12.0)
	var spot := _dive_spot(5.2, true, &"kelp")
	spot.y = _game.world.height_at(spot.x, spot.z)
	await _dive_beside(spot, 3.0, 1.0)
	var i := 0
	for id: StringName in [&"cod", &"mackerel", &"flounder"]:
		var view := _player.camera_rig.forward()
		var way := Vector3(view.x, 0.0, view.z).normalized()
		var side := Vector3(-way.z, 0.0, way.x)
		_game.wildlife.summon(id, _player.global_position + way * 3.4 + side * (i - 1) * 1.6, 3)
		i += 1
	_player.camera_rig.pitch = -0.22
	await _frames(3)
	await _snap("sea_fish_0")
	await _frames(10)
	await _snap("sea_fish_1")
	_player.camera_rig.pitch = -0.6
	await _frames(12)
	await _snap("sea_fish_2")
	# Close to a flat fish at the bottom.
	for animal in _game.wildlife.animals:
		if animal.kind.id == &"flounder":
			var beside := animal.global_position + Vector3(1.0, 0.7, 1.0)
			_player.global_position = beside
			_turn_to(animal.global_position, -0.55)
			await _frames(3)
			_player.global_position = beside
			_turn_to(animal.global_position, -0.55)
			await _frames(1)
			await _snap("flounder_close")
			break


func _scene_touch_dive() -> void:
	await _start_touch()
	Settings.write(&"show_guide", false)
	var spot := _dive_spot(3.0, false)
	spot.y = _game.world.height_at(spot.x, spot.z)
	await _dive_beside(spot, 1.5, 1.0)
	await _frames(10)
	await _snap("touch_dive")
	Settings.write(&"hud_scale", 1.0)
	Settings.write(&"touch", 0)


## For the front page, without anything of the interface.
func _scene_promo_sea() -> void:
	await _start()
	_ui._hud.visible = false
	Settings.write(&"show_guide", false)
	_hours(12.0)
	_player.reads_devices = false
	var ship := _place_of(&"sunken_ship")
	var eye := Camera3D.new()
	eye.fov = 62.0
	_game.add_child(eye)
	var shot := 0
	# From where to the ship, how far off the diver is, how high, and which way they swim.
	for view: Array in [[1.9, 6.0, 1.7, 1.0], [2.6, 5.5, 2.1, -1.1], [3.6, 6.5, 1.9, 0.8]]:
		var out := Vector3(sin(view[0]), 0.0, cos(view[0]))
		await _dive_beside(ship.frame.origin, 3.0, 1.0)
		var at := ship.frame.origin + out * float(view[1])
		at.y = _game.world.height_at(at.x, at.z) + float(view[2])
		_player.global_position = at
		_player.camera_rig.yaw = view[0] + PI * 0.5 * float(view[3]) + PI
		_player.camera_rig.pitch = 0.05
		_player.input.move = Vector2(0.0, -1.0)
		await _frames(14)
		var body := _player.global_position
		eye.global_position = body + out * 2.5 + Vector3(0.0, 0.35, 0.0)
		eye.look_at(body + Vector3(0.0, 0.25, 0.0) + _player.velocity * 0.12)
		eye.current = true
		await _frames(2)
		await _snap("promo_dive_%d" % shot)
		_player.input.move = Vector2.ZERO
		shot += 1


func _scene_promo_ice() -> void:
	await _start()
	_ui._hud.visible = false
	Settings.write(&"show_guide", false)
	_player.reads_devices = false
	CheatCommands.new(_game).run("season winter")
	CheatCommands.new(_game).run("weather clear")
	_hours(9.2)
	_have({&"stone_pickaxe": 1, &"fishing_rod": 1})
	var land := _game.world.sampler
	var at := Vector2(land.spawn_point.x, land.spawn_point.z)
	var from := at
	for i in 400:
		at = from.lerp(land.lake_centre, i / 400.0)
		if _game.world.water_depth(at.x, at.y) > 2.0:
			break
	_freeze(0.2)
	_player.place_at(Vector3(at.x, _game.world.water_level_at(at.x, at.y) + Ice.TOP + 0.02, at.y), 0.0)
	_freeze(0.2)
	await _settle()
	var away := (land.lake_centre - from).normalized().rotated(0.5)
	_game.world.ice.open(Vector2(at.x, at.y) + away * 2.2, 0.55)
	for slot in _player.inventory.size():
		var stack := _player.inventory.stack_at(slot)
		if stack != null and stack.item.id == &"fishing_rod":
			_player.select_slot(slot)
	_turn_to(Vector3(at.x + away.x * 9.0, 0.0, at.y + away.y * 9.0), -0.16)
	_player.turn_to(_player.camera_rig.yaw, 100.0, 1.0)
	await _frames(24)
	await _snap("promo_ice_0")
	_player.input.use_held = true
	await _frames(2)
	_player.input.use_held = false
	await _frames(30)
	await _snap("promo_ice_1")
	_player.camera_rig.yaw += 1.1
	await _frames(6)
	await _snap("promo_ice_2")
