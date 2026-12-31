extends "res://tests/support/look_shot.gd"
## Development aid: photographs what the version about building brings: roofs of other materials
## and slopes, windows, porches, wear, storms.
## SHOT=house_shot tools/photos.sh SCENE

const OPENINGS: PackedStringArray = ["window_wall", "wide_window_wall", "small_window_wall"]


func _stage(hour: float = 10.5) -> void:
	await _start()
	_calm()
	_hours(hour)
	var at := _game.world.sampler.spawn_point
	_player.place_at(Vector3(at.x, _game.world.height_at(at.x, at.z) + 0.05, at.z), 0.0)
	_game.grass.visible = false
	await _settle()
	await _renew_sky()


## A house over an outline of cells. `kinds` are walls to use in turn, `roof` and its turns.
func _house(rows: Array, kinds: Array, roof: StringName, turns: int = 0, stone: String = "", away: float = 13.0) -> Building:
	_game.buildings.load_data([])
	var base := _player.global_position
	var wide := (rows[0] as String).length()
	var house := Building.new(base + Vector3(wide * -1.2, 0.5, -away - rows.size() * 1.2), 0.0)
	for z in rows.size():
		for x in wide:
			if rows[z][x] != ".":
				Huts.add(house, StringName(stone + "foundation"), x, 0, z)
	var n := 0
	for placed in house.parts():
		for way in 4:
			if house.floor_at(BuildingGrid.ahead(placed.cell(), way)) == null:
				var edge := BuildingGrid.edge(placed.cell(), way)
				Huts.add(house, StringName(kinds[n % kinds.size()]), edge.x, 0, edge.z, edge.w, _outwards(house, edge))
				n += 1
	_roof_over(house, roof, turns, stone)
	_game.buildings.add(house)
	_game.buildings.focus_on(base)
	return house


## The boards look away from the floor.
func _outwards(house: Building, edge: Vector4i) -> int:
	return int((house.floor_at(Vector3i(edge.x, edge.y, edge.z)) != null) == (edge.w == 0))


func _roof_over(house: Building, roof: StringName, turns: int, stone: String = "") -> void:
	var start := Vector3i.ZERO
	for placed in house.parts():
		if placed.part.layer == BuildingPart.Layer.FLOOR and placed.part.on_ground:
			start = placed.cell() + Vector3i(0, 2, 0)
			break
	var plan := RoofPlan.over(house, Huts.part(roof), start, turns)
	for round_ in 6:
		for piece in plan.open_pieces(house):
			var problem := house.problem_with(piece)
			if problem.is_empty():
				house.put(piece)
			elif round_ == 5:
				print("NOTE ", roof, piece.at, problem)
	for gable in _player.builder._planner.open_gables(house, StringName(stone + "half_wall"), StringName(stone + "gable")):
		if house.problem_with(gable).is_empty():
			house.put(gable)


func _look_at_house(house: Building, side: Vector3, over: float = 1.8, wide: float = 58.0) -> void:
	var middle := _middle_of(house)
	_from(middle + side, middle + Vector3.UP * over, wide)


func _scene_kinds() -> void:
	await _stage()
	var houses: Array[Array] = [
		[["###", "###"], ["wall", "window_wall"], &"shingle_roof", 0, ""], [["###", "###", "###"], ["stone_wall", "stone_window_wall"], &"slab_roof", 1, "stone_"],
		[["###", "###"], ["wall", "wide_window_wall"], &"steep_roof", 0, ""], [["##..", "##..", "####", "####"], ["wall", "window_wall"], &"steep_shingle_roof", 0, ""],
		[["###", "###", "###"], ["stone_wall", "stone_small_window_wall"], &"steep_slab_roof", 1, "stone_"], [["#..", "###", "###"], ["wall"], &"slab_roof", 0, ""],
	]
	for i in houses.size():
		var one: Array = houses[i]
		var house := _house(one[0], one[1], one[2], one[3], one[4])
		_look_at_house(house, Vector3(-7.5, 4.6, 9.0), 1.6)
		await _frames(3)
		await _snap("house_kinds_%d" % i)


## Every part as worn as this, and some more than others.
func _wear(house: Building, sound: float) -> void:
	for placed in house.parts():
		placed.sound = clampf(sound + (float(hash(placed.at) & 0xff) / 255.0 - 0.5) * 0.24 * (1.0 - sound), 0.0, 1.0)
	house.changed.emit()


func _scene_worn() -> void:
	await _stage()
	var kinds: Array[Array] = [[["wall", "window_wall"], &"shingle_roof", ""], [["wall", "wide_window_wall"], &"steep_roof", ""], [["stone_wall", "stone_window_wall"], &"slab_roof", "stone_"]]
	for i in kinds.size():
		var one: Array = kinds[i]
		var house := _house(["###", "###"], one[0], one[1], 0, one[2], 10.0)
		_look_at_house(house, Vector3(-6.0, 4.4, 7.4), 1.6)
		for state: float in [0.55, 0.05]:
			_wear(house, state)
			await _frames(3)
			await _snap("house_worn_%d_%d" % [i, roundi(state * 100.0)])


## A house with a porch in front, every kind of window, and a window in its roof.
func _porch_house() -> Building:
	_game.buildings.load_data([])
	var base := _player.global_position
	var house := Building.new(base + Vector3(-4.8, 0.0, -16.0), 0.0)
	for i in 25:
		var spot := house.frame * Vector3(i % 5 * 2.4, 0.0, floorf(i / 5.0) * 2.4)
		house.frame.origin.y = maxf(house.frame.origin.y, _game.world.height_at(spot.x, spot.z) + 0.15)
	for x in 4:
		for z in 4:
			Huts.add(house, &"foundation", x, 0, z)
	# The house itself is three cells deep, the porch one.
	var front: Array[StringName] = [&"wide_window_wall", &"doorway", &"window_wall", &"small_window_wall"]
	for x in 4:
		var edge := BuildingGrid.edge(Vector3i(x, 0, 0), 0)
		for at: Vector4i in [Vector4i(x, 0, 0, 0), Vector4i(x, 0, 3, 0)]:
			var kind: StringName = front[x] if at.z == 3 else &"wall"
			Huts.add(house, kind, at.x, 0, at.z, 0, _outwards(house, at) if at.z == 0 else 0)
		Huts.add(house, &"open_frame" if x == 1 else &"railed_frame", x, 0, 4, 0, 0)
	for z in 4:
		for at: Vector4i in [Vector4i(0, 0, z, 1), Vector4i(4, 0, z, 1)]:
			Huts.add(house, [&"wide_window_wall", &"wall", &"small_window_wall", &"railed_frame"][z], at.x, 0, at.z, 1, _outwards(house, at))
	Huts.add(house, &"door", 1, 0, 3, 0, 0)
	for at: Vector4i in [Vector4i(0, 0, 3, 0), Vector4i(0, 0, 0, 1), Vector4i(4, 0, 0, 1)]:
		Huts.add(house, &"pane", at.x, 0, at.z, at.w)
	for at: Vector4i in [Vector4i(2, 0, 3, 0), Vector4i(3, 0, 3, 0), Vector4i(0, 0, 2, 1), Vector4i(0, 0, 3, 0)]:
		Huts.add(house, &"shutters", at.x, 0, at.z, at.w)
	_roof_over(house, &"shingle_roof", 0)
	for placed in house.parts():
		if placed.part.layer == BuildingPart.Layer.ROOF and placed.form() in [1, 2, 4, 8] and placed.at.x == 1:
			Huts.add(house, &"roof_window", placed.at.x, placed.at.y, placed.at.z)
	_game.buildings.add(house)
	_game.buildings.focus_on(base)
	return house


func _scene_porch() -> void:
	await _stage()
	var house := _porch_house()
	for placed in house.parts():
		if placed.part.is_shutter and placed.at.x != 3:
			house.toggle_door(placed)
	await _frames(30)
	_from(house.frame * Vector3(-3.0, 2.8, 15.5), house.frame * Vector3(4.6, 1.5, 7.0), 55.0)
	await _frames(3)
	await _snap("house_porch_out")
	_from(house.frame * Vector3(7.6, 1.75, 12.2), house.frame * Vector3(3.6, 1.5, 6.5), 62.0)
	await _frames(3)
	await _snap("house_porch_near")
	var middle := house.frame * Vector3(4.8, 0.0, 3.6)
	_player.place_at(middle + Vector3.UP * 0.05, 0.0)
	_game.day_night.indoors = 1.0
	await _frames(20)
	_game.buildings.view_of(house).room_light.finish()
	await _frames(12)
	_from(house.frame * Vector3(8.6, 1.7, 1.0), house.frame * Vector3(2.4, 1.5, 6.0), 78.0)
	await _frames(2)
	await _snap("house_porch_in")
	_from(house.frame * Vector3(5.6, 1.6, 6.2), house.frame * Vector3(2.6, 3.2, 1.8), 78.0)
	await _frames(2)
	await _snap("house_porch_up")


## Lightning in a tree and in a roof, seen in a storm.
func _scene_bolt() -> void:
	await _stage(16.0)
	CheatCommands.new(_game).run("weather storm")
	var house := _house(["###", "###"], ["wall", "window_wall"], &"steep_roof")
	await _frames(20)
	_look_at_house(house, Vector3(-9.0, 3.0, 15.0), 6.0, 66.0)
	var top := Weathering.highest_roof(house)
	var at := house.frame * (top.transform() * Vector3(0.0, 1.4, 0.0))
	var bolt := Bolt.create(at, _eye.global_position, 5)
	add_child(bolt)
	bolt.set_process(false)
	bolt.show_at(0.0)
	_game.weather_view._flicker = 1.0
	await _frames(1)
	bolt.show_at(0.02)
	await _snap("house_bolt_roof")
	bolt.queue_free()
	_game.buildings.weathering.strike(house, false)
	_game.weather_view._flicker = 0.0
	await _frames(6)
	await _snap("house_bolt_after")


## What the screen says to somebody with a mallet at a worn wall, and a bed after a storm.
func _scene_mending() -> void:
	await _stage()
	_ui._hud.visible = true
	var house := _house(["###", "###"], ["wall", "window_wall"], &"roof")
	_wear(house, 0.3)
	_have({&"boards": 6, &"reed": 5, &"stick": 4})
	_hold(&"mallet")
	_player.place_at(house.frame * Vector3(1.2, 0.0, 7.2), 0.0)
	_player.camera_rig.yaw = 0.0
	_player.camera_rig.pitch = -0.08
	if _eye != null:
		_eye.current = false
	_player.camera_rig.camera.current = true
	await _frames(20)
	await _snap("house_mend_wall")
	_player.camera_rig.pitch = 0.22
	await _frames(12)
	await _snap("house_mend_roof")
	var bed := load("res://data/stations/garden_bed.tres") as StationDefinition
	var beds: Array[Station] = []
	for i in 2:
		var one := _game.stations.place(bed, _player.global_position + Vector3(3.0 + i * 2.6, 0.0, -1.0), PI * 0.5)
		one.state.garden.crop = CropDefinition.all()[0]
		one.state.garden.growth = 0.7
		one.state.garden.moisture = 0.8
		one.state.garden.lodged = 0.95 * i
		one.state.garden.changed.emit()
		beds.append(one)
	_ui._hud.visible = false
	var middle := (beds[0].global_position + beds[1].global_position) * 0.5
	_from(middle + Vector3(0.0, 1.7, 3.2), middle + Vector3.UP * 0.3, 55.0)
	await _frames(4)
	await _snap("house_beds")


## The menu of parts with its four groups, and the new chapter of the guide.
func _scene_menus() -> void:
	await _stage()
	_ui._hud.visible = true
	_hold(&"mallet")
	_have({&"boards": 20, &"log": 6, &"stick": 20, &"cut_stone": 9})
	_ui.open(GameUI.Screen.BUILDING)
	await _frames(6)
	await _snap_flat("house_menu_0")
	var parts := _ui._building.find_children("*", "Button", true, false)
	for pair: Array in [["house_menu_1", 24], ["house_menu_2", parts.size() - 3]]:
		(parts[mini(pair[1], parts.size() - 1)] as Button).grab_focus()
		await _frames(6)
		await _snap_flat(pair[0])
	_ui.open(GameUI.Screen.NONE)
	_game.guide.follow(GuideBook.CHAPTERS.size() - 1)
	Settings.write(&"show_guide", true)
	await _frames(6)
	await _snap_flat("house_guide")


## The same house on a phone: the button for mending under the thumb.
func _scene_mendtouch() -> void:
	await _start_touch()
	_calm()
	_ui._hud.visible = true
	_hours(10.5)
	_game.grass.visible = false
	var house := _house(["###", "###"], ["wall", "wide_window_wall"], &"shingle_roof")
	_wear(house, 0.35)
	_have({&"boards": 6, &"reed": 5, &"stick": 4})
	_hold(&"mallet")
	_player.place_at(house.frame * Vector3(1.2, 0.0, 7.2), 0.0)
	_player.camera_rig.yaw = 0.0
	_player.camera_rig.pitch = -0.08
	await _settle()
	await _frames(12)
	await _snap("house_mendtouch")


## For the front page: a house with a porch by the lake, towards evening.
func _scene_promo_porch() -> void:
	await _stage(17.4)
	_game.grass.visible = true
	var house := _porch_house()
	for placed in house.parts():
		if placed.part.is_shutter:
			house.toggle_door(placed)
	var turn := house.frame.basis.get_euler().y
	for thing: Array in [["clay_lamp", Vector3(2.2, 1.6, 7.28), 0.0], ["clay_lamp", Vector3(5.0, 1.6, 7.28), 0.0], ["storage_basket", Vector3(8.9, 0.0, 7.7), 0.4], ["chest", Vector3(6.6, 0.0, 7.7), 0.0]]:
		var station := _game.stations.place(load("res://data/stations/%s.tres" % thing[0]) as StationDefinition, house.frame * (thing[1] as Vector3), turn + float(thing[2]))
		if station.state.definition.burns:
			station.state.fuel_minutes = 400.0
			station.state.light()
			station.settle()
	Settings.write(&"own_eyes", false)
	_player.visible = true
	_player.place_at(house.frame * Vector3(3.6, 0.1, 8.9), turn + PI)
	await _frames(30)
	var views: Array[Array] = [[Vector3(-4.6, 1.7, 16.4), Vector3(4.6, 1.9, 6.2), 52.0], [Vector3(13.6, 1.7, 15.6), Vector3(4.4, 1.9, 6.0), 52.0], [Vector3(2.0, 1.6, 18.5), Vector3(5.0, 2.1, 5.0), 50.0]]
	for i in views.size():
		_from(house.frame * (views[i][0] as Vector3), house.frame * (views[i][1] as Vector3), views[i][2])
		await _frames(4)
		await _snap("promo_porch_%d" % i)
	Settings.write(&"own_eyes", true)


## Thick walls of stone under the lower edge of thin roofs, flat and steep.
func _scene_eaves() -> void:
	await _stage()
	for i in 4:
		var house := _house(["###", "###"], ["wall", "window_wall"] if i == 3 else ["stone_wall", "stone_wide_window_wall"], [&"slab_roof", &"steep_shingle_roof", &"steep_slab_roof", &"steep_shingle_roof"][i], i % 2, "" if i == 3 else "stone_")
		await _frames(12)
		_look_at_house(house, Vector3(-6.0, 5.4, 7.5), 1.6, 52.0)
		await _frames(3)
		await _snap("house_eaves_%d" % i)


## The edge of a roof over a gable from close up, in low sun and at noon.
func _scene_edge() -> void:
	for hour: float in [17.4, 12.0]:
		await _stage(hour)
		var house := _porch_house()
		await _frames(20)
		for i in 2:
			_from(house.frame * [Vector3(1.6, 5.2, 10.8), Vector3(-1.6, 3.4, 9.6)][i], house.frame * [Vector3(0.1, 3.0, 8.0), Vector3(0.0, 3.0, 7.6)][i], 45.0)
			await _frames(3)
			await _snap("house_edge_%d_%d" % [hour, i])
