extends "res://tests/support/play_shot.gd"
## Development aid: photographs platforms, long stairs, bridges and levelled ground.
## SHOT=hill_shot tools/photos.sh SCENE


func _settle() -> void:
	_game.world.focus_on(_player.global_position)
	_game.buildings.focus_on(_player.global_position)
	var give_up := Time.get_ticks_msec() + 25000
	while not _game.world.is_settled() and Time.get_ticks_msec() < give_up:
		await get_tree().process_frame
	await _frames(6)


## At the top of a slope, looking down. Returns the way down.
func _on_a_slope(index: int = 0) -> Vector3:
	await _start()
	_game.buildings.load_data([])
	var spot: Vector2 = [Vector2(431.8, -88.0), Vector2(470.9, 111.5)][index]
	var fall := _game.world.sampler.normal(spot.x, spot.y)
	var way := Vector3(fall.x, 0.0, fall.z).normalized()
	_player.place_at(Vector3(spot.x, _game.world.height_at(spot.x, spot.y) + 0.1, spot.y), atan2(-way.x, -way.z))
	await _settle()
	for thing in _game.world.solid_resources_near(_player.global_position, 13.0):
		_game.world.mark_harvested(thing)
	_player.place_at(Vector3(spot.x, _game.world.height_at(spot.x, spot.y) + 0.1, spot.y), atan2(-way.x, -way.z))
	await _settle()
	return way


## A house on platforms, its door at the top and stairs down the hill.
func _hill_house(way: Vector3) -> Building:
	var at := _player.global_position
	var house := Building.new(at + Vector3.UP * 0.35 + way * 1.5, atan2(-way.x, -way.z))
	for z in 3:
		for x in 2:
			Huts.add(house, &"platform", x, 0, -z)
	for x in 2:
		Huts.add(house, &"wall" if x == 1 else &"doorway", x, 0, 0, 0, 0)
		Huts.add(house, &"window_wall", x, 0, -2, 0, 1)
	for z: int in [-1, -2]:
		Huts.add(house, &"window_wall" if z == -1 else &"wall", 0, 0, z, 1, 1)
		Huts.add(house, &"wall", 2, 0, z, 1, 0)
	for z: int in [-1, -2]:
		for x in 2:
			Huts.add(house, &"roof", x, 2, z, 0, 0 if z == -1 else 2)
	Huts.add(house, &"platform", 2, 0, -1)
	for flight in 5:
		Huts.add(house, &"stairs", 2, -1 - flight, -2 - flight, 0, 2)
	_game.buildings.add(house)
	return house


func _look(from: Vector3, to: Vector3) -> void:
	_player.place_at(from, 0.0)
	var away := to - (from + Vector3.UP * 1.55)
	_player.camera_rig.yaw = atan2(-away.x, -away.z)
	_player.camera_rig.pitch = atan2(away.y, Vector2(away.x, away.z).length())
	_player.animator.rotation.y = _player.camera_rig.yaw


func _on_ground(at: Vector3) -> Vector3:
	return Vector3(at.x, _game.world.height_at(at.x, at.z) + 0.05, at.z)


func _scene_hill() -> void:
	var way := await _on_a_slope()
	var house := _hill_house(way)
	var side := house.frame.basis.x
	_look(_on_ground(_player.global_position + way * 13.0 + side * 10.0), house.frame * Vector3(3.0, 0.0, -3.0))
	await _settle()
	await _snap("hill_below")
	_look(_on_ground(_player.global_position - side * 15.0 - way * 6.0), house.frame * Vector3(2.0, 0.3, -3.0))
	await _settle()
	await _snap("hill_side")
	_look(house.frame * Vector3(6.0, 0.05, -1.4), house.frame * Vector3(6.0, -2.4, -8.0))
	await _settle()
	await _snap("hill_stairs")


## The preview of a platform over the drop, of stairs and of a bridge.
func _scene_planned() -> void:
	var way := await _on_a_slope()
	var house := Building.new(_player.global_position + Vector3.UP * 0.35 + way * 1.5, atan2(-way.x, -way.z))
	for z in 2:
		Huts.add(house, &"platform", 0, 0, -z)
	_game.buildings.add(house)
	_have({&"mallet": 1})
	_player.builder.take_mallet()
	for step: Array in [[&"platform", Vector3(1.2, 0.05, -0.6), Vector3(1.2, 0.0, -3.8)], [&"stairs", Vector3(1.2, 0.05, -0.8), Vector3(1.2, -0.6, -3.6)], [&"bridge", Vector3(1.2, 0.05, -1.8), Vector3(1.6, -3.9, -10.4)]]:
		_player.builder.choose(_game.buildings.find_part(step[0]))
		_look(house.frame * (step[1] as Vector3), house.frame * (step[2] as Vector3))
		await _settle()
		await _frames(10)
		print("NOTE ", step[0], " ", _player.builder.plan.problem, " ", _player.builder.plan.placed.at)
		await _snap("planned_%s" % step[0])


func _scene_bridge() -> void:
	var way := await _on_a_slope()
	var at := _player.global_position
	var one := Building.new(at + Vector3.UP * 0.35, atan2(-way.x, -way.z))
	Huts.add(one, &"platform", 0, 0, 0)
	var side := one.frame.basis.x
	var other := Building.new(at + Vector3.UP * 1.0 + side * 11.0 + way * 1.5, atan2(-way.x, -way.z) + 0.4)
	Huts.add(other, &"platform", 0, 0, 0)
	var bridge := PlacedPart.new(Huts.part(&"bridge"), BuildingGrid.edge(Vector3i.ZERO, 3), 1)
	bridge.span = one.frame.affine_inverse() * (other.frame * BuildingGrid.edge_centre(BuildingGrid.edge(Vector3i.ZERO, 1))) - BuildingGrid.edge_centre(bridge.at)
	bridge.ends = Vector2(0.15, 0.3)
	print("NOTE bridge ", one.problem_with(bridge), " ", bridge.span)
	one.put(bridge)
	_game.buildings.add(one)
	_game.buildings.add(other)
	_look(_on_ground(at + way * 9.0 + side * 6.0), at + side * 6.0 + Vector3.UP * 0.8)
	await _settle()
	await _snap("bridge_below")
	_look(one.frame * Vector3(1.2, 0.05, 1.2), other.frame * Vector3(1.2, 0.0, 1.2))
	await _settle()
	await _snap("bridge_across")


## A spade at work: the card, the preview, a terrace, and the strokes one after the other.
func _scene_dig() -> void:
	var way := await _on_a_slope()
	var top := _player.global_position
	_have({&"spade": 1})
	_player.held_slot = _player.actions.take_in_hand(_player.inventory.find_tool(&"spade"))
	_look(top, top + way * 2.4 + Vector3.DOWN * 0.7)
	await _settle()
	await _frames(8)
	print("NOTE ", _player.digger.plan.problem, " ", _player.digger.plan.points.size())
	await _snap("dig_plan")
	_look(top, top - way * 2.6 + Vector3.UP * 0.5)
	await _frames(10)
	await _snap("dig_plan_up")
	_look(top, top + way * 2.4 + Vector3.DOWN * 0.7)
	await _frames(10)
	var side := Vector3(-way.z, 0.0, way.x)
	var yaw := _player.camera_rig.yaw
	for i in 4:
		_player.digger.look()
		_player.survival.stamina = 100.0
		_player.digger.dig()
		if i == 1:
			_player.camera_rig.yaw = yaw + 1.9
			_player.camera_rig.pitch = -0.1
			for k in 6:
				await _frames(3 if k < 3 else 2)
				await _snap("dig_stroke_%d" % k)
			await _frames(12)
			_player.camera_rig.yaw = yaw
			_player.camera_rig.pitch = -0.75
			await _frames(3)
		else:
			await _frames(24)
	await _snap("dig_begun")
	# The rest at once.
	for round_ in 14:
		for x in range(-6, 7, 2):
			for z in range(-4, 7, 2):
				var plan := Levelling.plan(_game.world, _game.buildings, _game.stations, top + side * x + way * z, top.y)
				_game.world.dig(plan.points)
	_game.world.finish_digging()
	_look(top + way * 1.0, top - way * 6.0)
	await _settle()
	await _snap("dig_bank")
	_look(_on_ground(top - way * 9.0 + side * 7.0), top)
	await _settle()
	await _snap("dig_terrace")
	_look(_on_ground(top + way * 15.0 + side * 5.0), top)
	await _settle()
	await _snap("dig_below")
	_game.world.clock.ahead_minutes += 6.0 * WorldClock.MINUTES_PER_DAY
	_game.world._grow_over()
	_game.world.finish_digging()
	_look(_on_ground(top - way * 9.0 + side * 7.0), top)
	await _settle()
	await _snap("dig_grown")


func _take_spade() -> void:
	_have({&"spade": 1})
	_player.held_slot = _player.actions.take_in_hand(_player.inventory.find_tool(&"spade"))


## The spade in snow, at night and in the player's own eyes, and what explains it.
func _scene_dig_more() -> void:
	var way := await _on_a_slope()
	_take_spade()
	var top := _player.global_position
	var weather := _game.world.weather
	var commands := CheatCommands.new(_game)
	commands.run("season winter")
	commands.run("weather snow")
	for hour in 30:
		weather.ground.step(weather.now, _game.world.clock.year(), -8.0)
	_game.weather_view._ground_hour = -1
	_game.world.show_season()
	await _renew_sky()
	_look(top, top + way * 2.4 + Vector3.DOWN * 0.7)
	await _frames(12)
	await _snap("dig_winter")
	commands.run("weather clear")
	_game.world.clock.total_minutes = floorf(_game.world.clock.total_minutes / 1440.0) * 1440.0 + 23.0 * 60.0
	await _renew_sky()
	await _frames(12)
	await _snap("dig_night")
	commands.run("season spring")
	_game.world.clock.total_minutes = floorf(_game.world.clock.total_minutes / 1440.0) * 1440.0 + 10.0 * 60.0
	await _renew_sky()
	var house := _hill_house(way)
	_look(house.frame * Vector3(1.6, 0.05, -1.2), house.frame * Vector3(1.0, 0.6, -4.0))
	await _settle()
	await _frames(14)
	await _snap("dig_eyes")


func _scene_dig_screens() -> void:
	await _start()
	_have({&"stone_knife": 1, &"boards": 9, &"stick": 4, &"cord": 6, &"log": 6, &"mallet": 1})
	_ui.open_controls()
	await _frames(3)
	await _snap_flat("dig_help_keys")
	_ui._controls.show_page(ControlsPanel.Page.CONTROLLER)
	await _frames(3)
	await _snap_flat("dig_help_pad")
	_ui.open(GameUI.Screen.NONE)
	_game.guide.follow(GuideBook.CHAPTERS.size() - 1)
	_game.guide.finished[&"spade"] = true
	_game.guide.changed.emit()
	_ui.open(GameUI.Screen.GUIDE)
	await _frames(5)
	await _snap_flat("dig_guide")
	_ui.open(GameUI.Screen.NONE)
	_ui.open_crafting(null)
	_ui._crafting._go_to(Session.recipes.find(&"spade"))
	await _frames(8)
	await _snap_flat("dig_craft")
	_ui.open(GameUI.Screen.NONE)
	_player.builder.take_mallet()
	_player.builder.choose(_game.buildings.find_part(&"platform"))
	await _frames(6)
	_ui.open_building()
	await _frames(6)
	await _snap_flat("dig_build_menu")


func _scene_dig_touch() -> void:
	await _start_touch(1.45)
	_take_spade()
	_player.camera_rig.pitch = -0.6
	await _frames(12)
	await _snap("dig_touch_card")
	_ui.open(GameUI.Screen.CONTROLS)
	await _frames(5)
	await _snap_flat("dig_touch_help")
	_ui._controls._scroll.scroll_vertical = 2000
	await _frames(3)
	await _snap_flat("dig_touch_help_end")
	_ui.open_building()
	await _frames(5)
	await _snap_flat("dig_touch_building")
	Settings.write(&"hud_scale", 1.0)
