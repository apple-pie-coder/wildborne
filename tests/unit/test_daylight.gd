extends TestCase
## How much light of the sky reaches the spots of a room.

const NEAR_WINDOW := Vector3(0.4, 1.0, 1.2)
const FAR_CORNER := Vector3(4.4, 1.0, 4.4)


func _light(building: Building) -> Daylight:
	var light := Daylight.survey(building)
	light.spread()
	return light


func _hut() -> Building:
	var building := Building.new()
	equal(Huts.hut(building), PackedStringArray(), "the hut stands")
	return building


func _swing(building: Building, is_open: bool) -> void:
	for placed in building.parts():
		if placed.part.swings() and placed.is_open != is_open:
			building.toggle_door(placed)


func test_bright_at_the_window_dark_in_the_corner() -> void:
	var light := _light(_hut())
	check(light.at_point(NEAR_WINDOW) > 0.9, "bright beside the window (%.2f)" % light.at_point(NEAR_WINDOW))
	check(light.at_point(FAR_CORNER) < 0.45, "dim in the far corner (%.2f)" % light.at_point(FAR_CORNER))
	near(light.at_point(Vector3(2.0, 1.0, 9.0)), 1.0, "outside nothing changes")
	near(light.at_point(Vector3(2.0, 7.0, 2.0)), 1.0, "nor above the roof")


func test_an_open_door_lets_light_in() -> void:
	var building := _hut()
	_swing(building, false)
	var shut := _light(building)
	_swing(building, true)
	var open := _light(building)
	for at: Vector3 in [NEAR_WINDOW, FAR_CORNER, Vector3(1.2, 1.0, 4.0), Vector3(3.6, 1.0, 1.0)]:
		check(open.at_point(at) > shut.at_point(at) + 0.05, "brighter at %s: %.2f after %.2f" % [at, open.at_point(at), shut.at_point(at)])


func test_shutters_make_a_room_dark() -> void:
	var building := _hut()
	equal(Huts.add(building, &"shutters", 0, 0, 0, 1), "", "shutters fit the window")
	_swing(building, false)
	var dark := _light(building)
	check(dark.at_point(NEAR_WINDOW) < 0.35, "dark even at the window (%.2f)" % dark.at_point(NEAR_WINDOW))
	check(dark.at_point(FAR_CORNER) < 0.12, "and almost black in the corner (%.2f)" % dark.at_point(FAR_CORNER))
	check(dark.at_point(FAR_CORNER) > 0.04, "but never quite, eyes get used to it")


## A house of three rooms in a row with a window only in the first.
func test_light_does_not_go_through_walls() -> void:
	var building := Building.new()
	for x in 3:
		Huts.add(building, &"foundation", x, 0, 0)
	for x in 3:
		Huts.add(building, &"wall", x, 0, 0, 0)
		Huts.add(building, &"wall", x, 0, 1, 0)
	Huts.add(building, &"window_wall", 0, 0, 0, 1)
	Huts.add(building, &"doorway", 1, 0, 0, 1)
	Huts.add(building, &"wall", 2, 0, 0, 1)
	Huts.add(building, &"wall", 3, 0, 0, 1)
	for x in 3:
		equal(Huts.add(building, &"floor", x, 2, 0), "", "a ceiling")
	var light := _light(building)
	var rooms: Array[float] = []
	for x in 3:
		rooms.append(light.at_point(Vector3(1.2 + x * 2.4, 1.0, 1.2)))
	check(rooms[0] > rooms[1] + 0.2, "brightest where the window is: %s" % [rooms])
	check(rooms[1] > rooms[2] + 0.1, "some gets through the doorway: %s" % [rooms])
	near(rooms[2], Daylight.DARKEST, "and none through the wall", 0.01)


func test_an_open_shelter_stays_light() -> void:
	var building := Building.new()
	Huts.add(building, &"foundation", 0, 0, 0)
	Huts.add(building, &"wall", 0, 0, 0, 0)
	Huts.add(building, &"wall", 0, 0, 0, 1)
	Huts.add(building, &"floor", 0, 2, 0)
	near(_light(building).at_point(Vector3(1.2, 1.0, 1.2)), 1.0, "two walls and a roof make no dark room", 0.02)


func test_light_comes_from_the_window() -> void:
	var light := _light(_hut())
	var storey := light.storeys[0]
	var from := storey.from[light.index_of(Vector2i(0, 0), Vector2i(2, 1))]
	check(from.x < -0.4, "in the middle of the room most comes from the window in the west (%s)" % from)
	for spot in storey.from:
		check(spot.length() <= 1.001, "never more than all of it")


## Upstairs is lit by its own windows.
func test_every_floor_has_its_own_light() -> void:
	var building := Building.new()
	Huts.add(building, &"foundation", 0, 0, 0)
	for y: int in [0, 2]:
		Huts.add(building, &"wall", 0, y, 0, 0)
		Huts.add(building, &"wall", 0, y, 1, 0)
		Huts.add(building, &"wall", 0, y, 0, 1)
		Huts.add(building, &"wall" if y == 0 else &"window_wall", 1, y, 0, 1)
		equal(Huts.add(building, &"floor", 0, y + 2, 0), "", "a ceiling")
	var light := _light(building)
	equal(light.storeys.size(), 2, "two floors")
	var high := BuildingGrid.STEP * 2.0
	near(light.at_point(Vector3(1.2, 1.0, 1.2)), Daylight.DARKEST, "dark below", 0.01)
	check(light.at_point(Vector3(1.2, high + 1.0, 1.2)) > 0.6, "light above")
	equal(light.pictures().size(), 4, "a picture of the light and one of its side for each")


func test_nothing_built_gives_no_light_to_work_out() -> void:
	var light := _light(Building.new())
	check(light.storeys.is_empty() and light.pictures().is_empty(), "nothing to show")
	near(light.at_point(Vector3.ZERO), 1.0, "and nothing gets darker")


func test_a_large_house_is_quick() -> void:
	var building := Building.new()
	Huts.hall(building, 300)
	var start := Time.get_ticks_usec()
	Daylight.survey(building)
	var took := (Time.get_ticks_usec() - start) / 1000.0
	check(took < 60.0, "reading off a house of 300 parts takes %.1f ms" % took)
