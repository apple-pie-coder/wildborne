extends TestCase
## Platforms on posts, stairs of many flights and bridges, without a world.


func _bridge(span: Vector3, at := Vector4i(0, 0, 0, 0), turn: int = 0) -> PlacedPart:
	var bridge := PlacedPart.new(Huts.part(&"bridge"), at, turn)
	bridge.span = span
	bridge.ends = Vector2(0.1, 0.1)
	return bridge


func test_a_house_stands_on_platforms() -> void:
	var house := Building.new()
	for x in 2:
		for z in 2:
			equal(Huts.add(house, &"platform", x, 0, z), "", "platform %d %d" % [x, z])
	equal(Huts.add(house, &"wall", 0, 0, 0), "", "a wall stands on it")
	equal(Huts.add(house, &"floor", 0, 2, 0), "", "and carries a floor")
	check(not house.is_sunk(Vector4i(0, -1, 0, 0)), "posts hide no wall in them")


func test_posts_stand_once_at_every_corner() -> void:
	var house := Building.new()
	for x in 3:
		Huts.add(house, &"platform", x, 0, 0)
	Huts.add(house, &"platform", 0, -1, 1)
	var view := BuildingView.new()
	view.building = house
	var legs := view._find_legs()
	equal(legs.size(), 10, "eight corners in a row, and two more of the lower one")
	var lower := 0
	for at in legs:
		lower += int(at.origin.y < -0.1)
	equal(lower, 2, "a corner that two heights share belongs to the higher one")
	view.free()


func test_stairs_go_down_a_long_way() -> void:
	var house := Building.new()
	Huts.add(house, &"foundation", 0, 0, 0)
	for flight in 6:
		equal(Huts.add(house, &"stairs", 0, -1 - flight, 1 + flight), "", "flight %d hangs on the one above" % (flight + 1))
	check(not Huts.add(house, &"stairs", 0, -7, 7).is_empty(), "a seventh would be too many")
	check(not Huts.add(house, &"stairs", 1, -2, 2).is_empty(), "nothing holds one beside them")
	equal(house.falls_with(house.floor_at(Vector3i.ZERO)).size(), 7, "all of it falls with the floor")
	equal(house.falls_with(house.find(BuildingPart.Layer.STAIRS, Vector4i(0, -3, 3, 0))).size(), 4, "the flights below fall with one of them")
	var again := Building.new()
	equal(again.load_data(house.to_data()["parts"], Huts.book()).size(), 0, "they stand after loading as well")


func test_stairs_inside_need_no_posts() -> void:
	var house := Building.new()
	for z in 3:
		Huts.add(house, &"foundation", 0, 0, z)
	Huts.add(house, &"stairs", 0, 0, 2)
	Huts.add(house, &"stairs", 0, 1, 1)
	Huts.add(house, &"foundation", 1, 0, 0)
	Huts.add(house, &"stairs", 1, -1, 1)
	var view := BuildingView.new()
	view.building = house
	equal(view._find_legs().size(), 1, "only those outside have some")
	view.free()


func test_a_bridge_begins_at_a_floor() -> void:
	var house := Building.new()
	var bridge := _bridge(Vector3(0.5, 0.6, -4.0))
	check(not house.problem_with(bridge).is_empty(), "nothing to begin at")
	Huts.add(house, &"foundation", 0, 0, 0)
	equal(house.problem_with(bridge), "", "now there is")
	house.put(bridge)
	near(bridge.deck_at(Vector3(1.2 + 0.25, 0.0, -2.0)), 0.3 + PlacedPart.BRIDGE_LIFT, "half way up in the middle", 0.01)
	equal(bridge.deck_at(Vector3(3.0, 0.0, -2.0)), -INF, "nothing beside it")
	near(house.surface_below(Vector3(1.45, 0.5, -2.0)), 0.33, "one can stand on it", 0.01)
	equal(house.surface_below(Vector3(1.45, -0.5, -2.0)), -INF, "but not from below")
	check(house.stops(Vector3(1.45, -0.9, -6.0), Vector3(1.45, -0.9, -2.0), 0.4, 1.4), "a tall animal does not walk through it")
	check(not house.stops(Vector3(1.45, -4.0, -6.0), Vector3(1.45, -4.0, -2.0), 0.4, 1.4), "far below it can pass")
	check(not Huts.add(house, &"foundation", 0, 0, -1).is_empty(), "no floor where the bridge lies")
	check(not Huts.add(house, &"wall", 0, 0, 0).is_empty(), "no wall across it")
	equal(Huts.add(house, &"doorway", 0, 0, 0), "", "but a doorway")
	check(house.radius() > 5.0, "it belongs to the building in all its length")
	check(Shelter.cell_of(house, Vector3(1.45, 0.4, -2.0)) == Vector3i.MAX, "it is no room")
	equal(house.falls_with(house.floor_at(Vector3i.ZERO)).size(), 3, "it falls with its floor")


func test_a_bridge_goes_all_ways() -> void:
	# From every side of one floor, always away from it.
	for way in 4:
		var house := Building.new()
		Huts.add(house, &"foundation", 0, 0, 0)
		var out := BuildingGrid.DIRECTIONS[way]
		var bridge := _bridge(Vector3(out.x, 0.0, out.y) * 5.0, BuildingGrid.edge(Vector3i.ZERO, way), 0 if way < 2 else 1)
		equal(house.problem_with(bridge), "", "way %d" % way)
		house.put(bridge)
		equal(house.surface_below(BuildingGrid.edge_centre(bridge.at) + bridge.span * 0.5 + Vector3.UP * 0.2) > -1.0, true, "it is there")
		var place := bridge.transform()
		check(place.basis.determinant() > 0.0, "not inside out")
		near(place.basis.z.length(), 5.2, "it lies on both ends", 0.01)
		var pieces := bridge.models()
		equal(pieces.size(), 4, "made of four pieces")
		near(pieces[0].origin.distance_to(pieces[3].origin), 5.2 * 0.75, "evenly along it", 0.01)
		check(bridge.legs()[0].origin.distance_to(BuildingGrid.edge_centre(bridge.at) + bridge.span) < 0.35, "posts at the far end")


func test_a_bridge_survives_saving() -> void:
	var house := Building.new()
	Huts.add(house, &"platform", 0, 0, 0)
	house.put(_bridge(Vector3(1.0, -1.0, -5.0)))
	var data: Dictionary = JSON.parse_string(JSON.stringify(house.to_data()))
	var again := Building.new()
	equal(again.load_data(data["parts"], Huts.book()).size(), 0, "nothing is lost")
	var bridge := again.bridges()[0]
	check(bridge.span.is_equal_approx(Vector3(1.0, -1.0, -5.0)), "it leads to the same place")
	for nonsense: Variant in [null, [0, 0], [0, 0, -400], [NAN, 0, -4], [0, 30, -4], "far"]:
		for entry: Dictionary in data["parts"]:
			if entry["part"] == "bridge":
				entry["span"] = nonsense
		var broken := Building.new()
		equal(broken.load_data(data["parts"], Huts.book()).size(), 1, "a span of %s is paid back" % [nonsense])
		equal(broken.size(), 1, "the platform stays")
