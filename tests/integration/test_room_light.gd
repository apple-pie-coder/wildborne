extends BuildTest
## Light in the running game: in rooms, under clouds and on the water.


func _fire(at: Vector3) -> Station:
	var fire := _station("campfire", at)
	fire.state.fuel_minutes = 300.0
	fire.state.light()
	return fire


## The light is worked out on another thread, so this waits by the clock on the wall.
func _soon(condition: Callable) -> bool:
	var give_up := Time.get_ticks_msec() + 20000
	while not condition.call() and Time.get_ticks_msec() < give_up:
		await tree.process_frame
	return condition.call()


func _door(hut: Building) -> PlacedPart:
	for placed in hut.parts():
		if placed.part.swings():
			return placed
	return null


func test_a_room_follows_its_door() -> void:
	var hut := await _raise_hut()
	var room := game.buildings.view_of(hut).room_light
	check(await _soon(func() -> bool: return room.daylight != null), "the light is worked out by itself")
	if room.daylight == null:
		return
	check(room.visible, "and shown")
	var corner := Vector3(4.4, 1.0, 0.6)
	var shut := room.daylight.at_point(corner)
	hut.toggle_door(_door(hut))
	check(await _soon(func() -> bool: return room.daylight.at_point(corner) > shut + 0.1), "an open door makes the corner brighter")
	hut.toggle_door(_door(hut))
	check(await _soon(func() -> bool: return absf(room.daylight.at_point(corner) - shut) < 0.001), "and it is as before when it is shut")


func test_a_house_that_goes_takes_its_light_along() -> void:
	var hut := await _raise_hut()
	var room := game.buildings.view_of(hut).room_light
	await _soon(func() -> bool: return room.daylight != null)
	for placed in hut.parts():
		if placed.part.layer == BuildingPart.Layer.ROOF or placed.part.is_gable:
			hut.take(placed)
	check(await _soon(func() -> bool: return not room.visible), "without a roof there is no room to darken")


func test_no_light_shines_between_the_planks() -> void:
	var hut := await _raise_hut()
	var filling := WallFilling.new()
	game.add_child(filling)
	var rising: Dictionary[PlacedPart, Array] = {}
	filling.fill(hut, rising)
	var boxes: Array[int] = []
	for one: MultiMeshInstance3D in filling.get_children():
		boxes.append(one.multimesh.instance_count)
	check(boxes[0] >= 12 and boxes[1] >= 12, "every wall has its shade and its dark sheet: %s" % [boxes])


func test_the_sun_is_weaker_under_a_cloud() -> void:
	var light := game.day_night
	var sun := game.world.get_node("Sun") as DirectionalLight3D
	var sky := SkyState.new()
	sky.cloud = 0.35
	var strongest := 0.0
	var weakest := INF
	for i in 400:
		light._drift = Vector2(i * 7.0, i * 3.0)
		light.show_time(12.0, DayNight.HIGHEST, sky)
		strongest = maxf(strongest, sun.light_energy)
		weakest = minf(weakest, sun.light_energy)
	check(strongest > 2.5, "full sun between the clouds (%.2f)" % strongest)
	check(weakest < strongest * 0.5, "and much less under one (%.2f)" % weakest)


func test_the_water_mirrors_flames_but_not_those_in_houses() -> void:
	var hut := await _raise_hut()
	var before := game.water_lights.shown()
	_fire(hut.frame * Vector3(2.4, 0.02, 2.4))
	await seconds(1.2)
	equal(game.water_lights.shown(), before, "nobody sees a fire behind walls in the water")
	var out := hut.frame * Vector3(2.4, 0.0, 9.0)
	out.y = game.world.height_at(out.x, out.z)
	var fire := _fire(out)
	check(await wait_until(func() -> bool: return game.water_lights.shown() == before + 1, 3.0), "but one outside")
	fire.state.put_out()
	check(await wait_until(func() -> bool: return game.water_lights.shown() == before, 12.0), "until it is out")
