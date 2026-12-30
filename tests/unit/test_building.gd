extends TestCase
## Grid, support, shelter and refunds of buildings, without a world.


func _total(of: Building) -> Dictionary:
	var sum := {}
	for placed in of.parts():
		for id in placed.paid:
			sum[id] = sum.get(id, 0) + placed.paid[id]
	return sum


func _floating(in_building: Building) -> int:
	# The same question asked from nothing, to check the running account.
	var fresh := Building.new()
	return fresh.load_data(in_building.to_data()["parts"], Huts.book()).size()


func test_all_parts_are_complete() -> void:
	var catalogue := ItemCatalogue.load_default()
	for id in Huts.book():
		var part := Huts.part(id)
		equal(part.validation_errors(), PackedStringArray(), "%s" % id)
		check(part.icon != null, "%s has a picture" % id)
		for item in part.cost:
			check(catalogue.has(item), "%s costs %s, which exists" % [id, item])


func test_a_hut_stands_and_shelters() -> void:
	var hut := Building.new()
	equal(Huts.hut(hut), PackedStringArray(), "every part finds its place")
	equal(_floating(hut), 0, "nothing floats")
	var room := Shelter.measure(hut, Vector3(1.0, 0.1, 1.0))
	equal(room.cells.size(), 4, "one room of four cells")
	near(room.cover, 1.0, "roof everywhere")
	check(room.value() > 0.75, "sound: %.2f" % room.value())
	hut.toggle_door(hut.find(BuildingPart.Layer.DOOR, Vector4i(0, 0, 2, 0)))
	check(Shelter.measure(hut, Vector3(1.0, 0.1, 1.0)).value() < room.value() - 0.1, "an open door lets the cold in")
	equal(Shelter.measure(hut, Vector3(-3.0, 0.1, 1.0)).value(), 0.0, "no shelter outside")


func test_stone_is_tighter_than_timber() -> void:
	var timber := Building.new()
	var stone := Building.new()
	Huts.hut(timber)
	equal(Huts.hut(stone, "stone_"), PackedStringArray(), "a stone hut stands")
	check(Shelter.measure(stone, Vector3.ONE * 0.5).value() > Shelter.measure(timber, Vector3.ONE * 0.5).value(), "warmer")


func test_missing_parts_make_a_room_worse() -> void:
	var whole := Building.new()
	Huts.hut(whole)
	var best := Shelter.measure(whole, Vector3(1.0, 0.1, 1.0)).value()
	for taken: Array in [[BuildingPart.Layer.ROOF, Vector4i(0, 2, 0, 0)], [BuildingPart.Layer.EDGE, Vector4i(0, 2, 1, 1)], [BuildingPart.Layer.DOOR, Vector4i(0, 0, 2, 0)]]:
		var hut := Building.new()
		Huts.hut(hut)
		hut.take(hut.find(taken[0], taken[1]))
		check(Shelter.measure(hut, Vector3(1.0, 0.1, 1.0)).value() < best, "without %s" % [taken])


func test_nothing_stands_on_air() -> void:
	var building := Building.new()
	for id: StringName in [&"wall", &"floor", &"roof", &"door", &"stairs", &"gable"]:
		check(not Huts.add(building, id, 0, 0, 0).is_empty(), "%s needs support" % id)
	equal(Huts.add(building, &"foundation", 0, 0, 0), "", "a foundation stands on the ground")
	equal(Huts.add(building, &"wall", 0, 0, 0), "", "a wall on it")
	check(not Huts.add(building, &"door", 0, 0, 0).is_empty(), "a door needs a doorway")
	check(not Huts.add(building, &"wall", 0, 0, 0).is_empty(), "nothing is built twice")


func test_floors_reach_only_so_far() -> void:
	var building := Building.new()
	Huts.add(building, &"foundation", 0, 0, 0)
	Huts.add(building, &"wall", 1, 0, 0, 1)
	var far := 0
	for x in range(1, 6):
		if Huts.add(building, &"floor", x, 2, 0).is_empty():
			far = x
	equal(far, 3, "one beside the wall and two beyond it")
	equal(_floating(building), 0, "nothing floats")


func test_taking_a_wall_brings_down_what_it_carries() -> void:
	var building := Building.new()
	Huts.add(building, &"foundation", 0, 0, 0)
	Huts.add(building, &"wall", 0, 0, 0)
	Huts.add(building, &"floor", 0, 2, 0)
	Huts.add(building, &"wall", 0, 2, 0, 1)
	var wall := building.find(BuildingPart.Layer.EDGE, Vector4i(0, 0, 0, 0))
	var paid := _total(building)
	equal(building.falls_with(wall).size(), 3, "wall, floor and the wall on it")
	equal(building.size(), 4, "asking changes nothing")
	var given := {}
	for fallen in building.take(wall):
		for id in fallen.paid:
			given[id] = given.get(id, 0) + fallen.paid[id]
	for id: StringName in _total(building):
		given[id] = given.get(id, 0) + _total(building)[id]
	equal(building.size(), 1, "the foundation is left")
	equal(given, paid, "every board comes back")


func test_a_second_wall_keeps_the_floor_up() -> void:
	var building := Building.new()
	Huts.add(building, &"foundation", 0, 0, 0)
	Huts.add(building, &"wall", 0, 0, 0)
	Huts.add(building, &"wall", 0, 0, 1)
	Huts.add(building, &"floor", 0, 2, 0)
	equal(building.take(building.find(BuildingPart.Layer.EDGE, Vector4i(0, 0, 0, 0))).size(), 1, "only the wall")
	equal(building.size(), 3, "the rest stays")


func test_exchanging_keeps_the_place() -> void:
	var building := Building.new()
	Huts.hut(building)
	var count := building.size()
	var stone := PlacedPart.new(Huts.part(&"stone_wall"), Vector4i(1, 0, 0, 0))
	equal(building.problem_with(stone), "", "stone for timber")
	var old := building.put(stone)
	equal(old.part.id, &"wall", "the old wall comes out")
	equal(building.size(), count, "as many parts as before")
	equal(_floating(building), 0, "the roof is still up")
	check(not building.problem_with(PlacedPart.new(Huts.part(&"wall"), Vector4i(0, 0, 2, 0))).is_empty(), "a wall cannot replace a doorway with a door in it")
	equal(building.size(), count, "asking changes nothing")
	var low := Building.new()
	Huts.add(low, &"foundation", 0, 0, 0)
	Huts.add(low, &"wall", 0, 0, 0)
	Huts.add(low, &"floor", 0, 2, 0)
	check(not low.problem_with(PlacedPart.new(Huts.part(&"half_wall"), Vector4i(0, 0, 0, 0))).is_empty(), "nor a low wall one that carries a floor")


func test_stairs_lead_up_and_down() -> void:
	var building := Building.new()
	Huts.add(building, &"foundation", 0, 0, 0)
	Huts.add(building, &"foundation", 0, 0, 1)
	equal(Huts.add(building, &"stairs", 0, -1, 2, 0, 0), "", "down to the ground")
	equal(Huts.add(building, &"stairs", 0, 0, 1, 0, 0), "", "up from the floor")
	equal(Huts.add(building, &"stairs", 0, 1, 0, 0, 0), "", "and on from there")


func test_random_building_never_loses_doubles_or_floats() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 4711
	var ids := Huts.book().keys()
	var building := Building.new()
	var spent := {}
	var returned := {}
	var most := 0
	for i in 900:
		if random.randf() < 0.8 or building.size() == 0:
			# Most random places are impossible, so several are tried.
			for attempt in 25:
				var part := Huts.part(ids[random.randi() % ids.size()])
				var placed := PlacedPart.new(part, Vector4i(random.randi_range(0, 3), random.randi_range(0, 5), random.randi_range(0, 3), random.randi() % 2 if part.layer in [BuildingPart.Layer.EDGE, BuildingPart.Layer.DOOR, BuildingPart.Layer.BRIDGE] else 0), random.randi() % 4)
				placed.span = Vector3(random.randf_range(-6.0, 6.0), random.randf_range(-3.0, 3.0), random.randf_range(-6.0, 6.0))
				if part.on_ground:
					placed.at.y = 0
				if not building.problem_with(placed).is_empty():
					continue
				for id in placed.paid:
					spent[id] = spent.get(id, 0) + placed.paid[id]
				var old := building.put(placed)
				if old != null:
					for id in old.paid:
						returned[id] = returned.get(id, 0) + old.paid[id]
				break
		else:
			var all := building.parts()
			var taken: PlacedPart = all[random.randi() % all.size()]
			if taken.part.on_ground and random.randf() < 0.9:
				continue
			var expected := building.falls_with(taken).size()
			var fallen := building.take(taken)
			equal(fallen.size(), expected, "what falls is what was shown")
			for gone in fallen:
				for id in gone.paid:
					returned[id] = returned.get(id, 0) + gone.paid[id]
		most = maxi(most, building.size())
		if i % 50 == 0:
			equal(_floating(building), 0, "nothing floats after %d steps" % i)
	check(most > 40, "it grew to %d parts" % most)
	var standing := _total(building)
	for id: StringName in spent:
		equal(standing.get(id, 0) + returned.get(id, 0), spent[id], "%s adds up" % id)


func test_buildings_survive_saving() -> void:
	var building := Building.new(Vector3(3, 2, 1), 0.7)
	Huts.hut(building)
	building.toggle_door(building.find(BuildingPart.Layer.DOOR, Vector4i(0, 0, 2, 0)))
	var data: Variant = JSON.parse_string(JSON.stringify(building.to_data()))
	var copy := Building.new(building.frame.origin, data["turn"])
	equal(copy.load_data(data["parts"], Huts.book()), [] as Array[Dictionary], "nothing is left over")
	equal(copy.size(), building.size(), "every part")
	equal(_total(copy), _total(building), "at the same price")
	check(copy.find(BuildingPart.Layer.DOOR, Vector4i(0, 0, 2, 0)).is_open, "the door is still open")
	check(copy.frame.is_equal_approx(building.frame), "in the same place")


func test_a_fence_down_a_hill_survives_saving() -> void:
	var building := Building.new()
	var fence: BuildingPart = Huts.book()[&"fence"]
	for i in 30:
		var piece := PlacedPart.new(fence, Vector4i(i, 0, 0, 0), 0)
		piece.ends = Vector2(-1.4 * i, -1.4 * (i + 1))
		building.put(piece)
	equal(building.size(), 30, "a long fence stands")
	var copy := Building.new()
	copy.load_data(JSON.parse_string(JSON.stringify(building.to_data()))["parts"], Huts.book())
	equal(copy.size(), 30, "every piece is back")
	for i in 30:
		var piece := copy.find(BuildingPart.Layer.EDGE, Vector4i(i, 0, 0, 0))
		check(piece != null and piece.ends.is_equal_approx(Vector2(-1.4 * i, -1.4 * (i + 1))), "piece %d follows the ground as before" % i)


func test_damaged_saves_pay_back() -> void:
	var building := Building.new()
	Huts.hut(building)
	var data: Array = building.to_data()["parts"]
	var paid := 0
	for entry: Dictionary in data:
		for id: String in entry["paid"]:
			paid += entry["paid"][id]
	data[0]["part"] = "no_such_part"
	data.append(data[1].duplicate(true))
	var extra := 0
	for id: String in data[1]["paid"]:
		extra += data[1]["paid"][id]
	data.append("nonsense")
	var copy := Building.new()
	var given := 0
	for back in copy.load_data(data, Huts.book()):
		for id: StringName in back:
			given += back[id]
	for id: StringName in _total(copy):
		given += _total(copy)[id]
	equal(given, paid + extra, "all material is accounted for")
	equal(_floating(copy), 0, "and nothing floats")


func test_large_buildings_answer_quickly() -> void:
	var hall := Building.new()
	Huts.hall(hall, 300)
	check(hall.size() >= 300, "%d parts" % hall.size())
	var slowest := {"ask": 0.0, "take and put": 0.0, "room": 0.0}
	for placed: PlacedPart in hall.parts().slice(0, 300, 7):
		var began := Time.get_ticks_usec()
		hall.falls_with(placed)
		slowest["ask"] = maxf(slowest["ask"], (Time.get_ticks_usec() - began) / 1000.0)
	var wall := hall.find(BuildingPart.Layer.EDGE, Vector4i(0, 2, 3, 1))
	var before := Time.get_ticks_usec()
	hall.take(wall)
	hall.put(PlacedPart.new(Huts.part(&"wall"), Vector4i(0, 2, 3, 1)))
	slowest["take and put"] = (Time.get_ticks_usec() - before) / 1000.0
	before = Time.get_ticks_usec()
	Shelter.measure(hall, Vector3(1, 0.1, 1))
	slowest["room"] = (Time.get_ticks_usec() - before) / 1000.0
	print("  %d parts, in ms: %s" % [hall.size(), slowest])
	# Generous, because test computers are busy. The real figure is in docs/PERFORMANCE.md.
	check(slowest.values().max() < 60.0, "fast enough: %s" % slowest)
