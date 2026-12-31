extends TestCase
## Roofs of every material and slope, windows of three sizes, panes, windows in roofs, frames.

const ROOFS: Array[StringName] = [&"roof", &"shingle_roof", &"slab_roof", &"steep_roof", &"steep_shingle_roof", &"steep_slab_roof"]
const OUTLINES: Array[Array] = [["#"], ["##", "##"], ["###", "###", "###"], ["##..", "##..", "####", "####"], [".#.", "###", ".#."], ["#####", "#####", "#####", "..#.."]]
const WINDOWS: Dictionary[StringName, BuildingPart.Size] = {
	&"window_wall": BuildingPart.Size.USUAL, &"wide_window_wall": BuildingPart.Size.WIDE, &"small_window_wall": BuildingPart.Size.SMALL,
	&"stone_window_wall": BuildingPart.Size.USUAL, &"stone_wide_window_wall": BuildingPart.Size.WIDE, &"stone_small_window_wall": BuildingPart.Size.SMALL,
}

var _field: BuildingField


func before_each() -> void:
	_field = BuildingField.new()
	for part: BuildingPart in Huts.book().values():
		_field._book[part.id] = part


func after_each() -> void:
	_field.free()


## A house with walls all around, without a roof.
func _house(rows: Array, wall: StringName = &"wall") -> Building:
	var house := Building.new()
	for z in rows.size():
		for x in (rows[z] as String).length():
			if rows[z][x] == "#":
				Huts.add(house, &"foundation", x, 0, z)
	for placed in house.parts():
		for way in 4:
			if house.floor_at(BuildingGrid.ahead(placed.cell(), way)) == null:
				var at := BuildingGrid.edge(placed.cell(), way)
				equal(Huts.add(house, wall, at.x, at.y, at.z, at.w), "", "a wall")
	return house


func _lay(house: Building, id: StringName, start: Vector3i, turns: int) -> RoofPlan:
	var plan := RoofPlan.over(house, Huts.part(id), start, turns)
	var before := -1
	while before != house.size():
		before = house.size()
		for wanted in plan.open_pieces(house):
			if house.problem_with(wanted).is_empty():
				house.put(wanted)
	return plan


func test_every_roof_lies_on_every_house_and_is_closed_at_its_ends() -> void:
	var planner := BuildPlanner.new(_field, null)
	for id in ROOFS:
		for rows in OUTLINES:
			var start := Vector3i((rows[0] as String).find("#"), 2, 0)
			for turns in 2:
				var house := _house(rows)
				var plan := _lay(house, id, start, turns)
				var what := "%s over %s, turn %d" % [id, rows, turns]
				if plan.style.x == RoofPlan.Style.LEAN:
					continue
				equal(plan.open_pieces(house).size(), 0, "%s is finished" % what)
				for round_ in 8:
					for gable in planner.open_gables(house):
						if house.problem_with(gable).is_empty():
							house.put(gable)
				equal(planner.open_gables(house).filter(func(gable: PlacedPart) -> bool: return house.find(gable.part.layer, gable.at) == null).size(), 0, "%s has no open end" % what)
				var room := Shelter.measure(house, BuildingGrid.cell_centre(Vector3i(start.x, 0, 0)) + Vector3.UP * 0.1)
				equal(room.cover, 1.0, "%s keeps the rain off" % what)
				check(room.closed > 0.85, "%s keeps the wind out: %.2f" % [what, room.closed])
				for placed in house.parts():
					if placed.part.is_gable:
						check(placed.part.looks.has(placed.shape) or placed.shape == 0, "%s: a gable has the shape %d" % [what, placed.shape])
						equal(placed.shape >> 1, Huts.part(id).rise - 1, "%s: as steep as its roof" % what)


func test_there_is_a_model_for_every_piece_of_every_roof() -> void:
	for id in ROOFS:
		var part := Huts.part(id)
		var reference := Huts.part(&"roof")
		for form in reference.looks:
			check(part.looks.has(form), "%s has the form %d" % [id, form])
		var top := 0.0
		for form: int in part.looks:
			var box := part.looks[form].get_mesh().get_aabb()
			top = maxf(top, box.end.y)
			check(box.size.x < 3.4 and box.size.z < 3.4, "%s %d fits its cell: %s" % [id, form, box.size])
		check(top > BuildingGrid.STEP * part.rise and top < BuildingGrid.STEP * part.rise + 0.6, "%s rises %d: %.2f m" % [id, part.rise, top])


func test_one_roof_takes_the_place_of_another() -> void:
	var house := _house(["###", "###"])
	_lay(house, &"roof", Vector3i(0, 2, 0), 0)
	var size := house.size()
	var gone := 0
	for wanted in RoofPlan.over(house, Huts.part(&"slab_roof"), Vector3i(0, 2, 0), 0).open_pieces(house):
		equal(house.problem_with(wanted), "", "slabs instead of straw")
		var old := house.put(wanted)
		check(old != null and old.part.id == &"roof", "the straw comes back")
		gone += 1
	equal([gone, house.size()], [6, size], "piece by piece, and nothing falls")
	check(house.parts().all(func(placed: PlacedPart) -> bool: return placed.part.id != &"roof"), "no straw is left")


func test_windows_of_every_size_take_shutters_and_a_pane() -> void:
	for id in WINDOWS:
		var house := _house(["##", "##"])
		_lay(house, &"roof", Vector3i(0, 2, 0), 0)
		var at := Vector4i(0, 0, 0, 0)
		equal(Huts.add(house, id, 0, 0, 0, 0), "", "%s in the place of a wall" % id)
		var wall := house.find(BuildingPart.Layer.EDGE, at)
		equal([wall.part.id, wall.part.window_size], [id, WINDOWS[id]], "it is there")
		var before := Shelter.measure(house, Vector3(1.2, 0.1, 1.2)).closed
		equal(Huts.add(house, &"pane", 0, 0, 0, 0), "", "a pane fits %s" % id)
		check(Shelter.measure(house, Vector3(1.2, 0.1, 1.2)).closed > before + 0.005, "%s: it keeps the wind out" % id)
		equal(Huts.add(house, &"shutters", 0, 0, 0, 0), "", "and shutters before it")
		for layer: BuildingPart.Layer in [BuildingPart.Layer.PANE, BuildingPart.Layer.DOOR]:
			var inside := house.find(layer, at)
			equal(inside.shape, int(WINDOWS[id]), "%s: %s has its size" % [id, inside.part.id])
			var opening := wall.part.window
			var box := inside.visual().get_mesh().get_aabb()
			check(absf(box.size.x - opening.x) < 0.45, "%s: %s is as wide as the hole: %.2f of %.2f" % [id, inside.part.id, box.size.x, opening.x])
		# Another window in the same place: both change with it.
		var other := &"wide_window_wall" if WINDOWS[id] != BuildingPart.Size.WIDE else &"small_window_wall"
		equal(Huts.add(house, other, 0, 0, 0, 0), "", "another window")
		equal(house.find(BuildingPart.Layer.PANE, at).shape, int(WINDOWS[other]), "the pane fits that one")
		check(house.problem_with(PlacedPart.new(Huts.part(&"wall"), at)) != "" or house.falls_with(house.find(BuildingPart.Layer.EDGE, at)).size() > 1, "a pane needs its window")
	var blind := _house(["#"])
	equal(blind.problem_with(PlacedPart.new(Huts.part(&"pane"), Vector4i.ZERO)), "It needs a window", "no pane without one")


func test_a_window_in_the_roof() -> void:
	for id: StringName in [&"shingle_roof", &"steep_slab_roof"]:
		var house := _house(["####", "####", "####", "####"])
		_lay(house, id, Vector3i(0, 2, 0), 0)
		var fitting := 0
		for roof in house.parts().filter(func(placed: PlacedPart) -> bool: return placed.part.layer == BuildingPart.Layer.ROOF):
			var hatch := PlacedPart.new(Huts.part(&"roof_window"), roof.at, roof.turn, roof.part.rise - 1)
			var is_plain: bool = RoofForm.usual(roof.form()).x == RoofForm.SLOPE
			equal(house.problem_with(hatch).is_empty(), is_plain, "%s: only where it slopes one way, form %d" % [id, roof.form()])
			if is_plain and fitting < 1:
				fitting += 1
				house.put(hatch)
				var box := hatch.models()[0] * hatch.visual().get_mesh().get_aabb()
				var middle: Vector3 = roof.centre()
				check(box.has_point(Vector3(middle.x, box.get_center().y, middle.z)), "it lies in the middle of its piece")
				equal(house.falls_with(roof).size(), 2, "and goes with it")
		equal(fitting, 1, "%s took one" % id)
		equal(Shelter.measure(house, Vector3(1.2, 0.1, 1.2)).cover, 1.0, "no rain comes in")


func _light_at(house: Building, at: Vector3) -> float:
	var light := Daylight.survey(house)
	light.spread()
	return light.at_point(at)


func test_light_comes_through_panes_roof_windows_and_holes() -> void:
	var house := _house(["###", "###", "###"])
	_lay(house, &"shingle_roof", Vector3i(0, 2, 0), 1)
	var middle := Vector3(3.6, 1.0, 1.2)
	var dark := _light_at(house, middle)
	for one: Array in [[&"small_window_wall", 0.0], [&"window_wall", 0.0], [&"wide_window_wall", 0.0]]:
		Huts.add(house, one[0], 1, 0, 0, 0)
		one[1] = _light_at(house, middle)
		check(one[1] > dark + 0.02, "%s lights the room: %.2f, dark %.2f" % [one[0], one[1], dark])
		dark = one[1]
	Huts.add(house, &"pane", 1, 0, 0, 0)
	var behind_a_pane := _light_at(house, middle)
	check(behind_a_pane < dark and behind_a_pane > dark * 0.4, "a pane takes some of it: %.2f of %.2f" % [behind_a_pane, dark])
	var hall := _house(["###", "###", "###"])
	_lay(hall, &"shingle_roof", Vector3i(0, 2, 0), 0)
	var under: PlacedPart = hall.parts().filter(func(placed: PlacedPart) -> bool: return placed.part.layer == BuildingPart.Layer.ROOF and RoofForm.usual(placed.form()).x == RoofForm.SLOPE)[0]
	var below := BuildingGrid.cell_centre(Vector3i(under.at.x, 0, under.at.z)) + Vector3.UP
	var before := _light_at(hall, below)
	hall.put(PlacedPart.new(Huts.part(&"roof_window"), under.at, under.turn, 0))
	var lit := _light_at(hall, below)
	check(lit > before + 0.05, "a window in the roof: %.2f instead of %.2f" % [lit, before])
	hall.take(hall.find(BuildingPart.Layer.HATCH, under.at))
	under.sound = 0.0
	check(_light_at(hall, below) > before + 0.05, "so does a hole")


func test_a_porch_carries_its_roof_and_stays_open() -> void:
	var house := _house(["##", "##"])
	for x in 2:
		Huts.add(house, &"foundation", x, 0, 2)
		equal(Huts.add(house, &"open_frame" if x == 0 else &"railed_frame", x, 0, 3, 0), "", "a frame before the porch")
	for at: Vector4i in [Vector4i(0, 0, 2, 1), Vector4i(2, 0, 2, 1)]:
		equal(Huts.add(house, &"open_frame", at.x, 0, at.z, 1), "", "and beside it")
	var plan := _lay(house, &"shingle_roof", Vector3i(0, 2, 0), 0)
	equal(plan.cells.size(), 6, "the roof goes on over the porch")
	equal(plan.open_pieces(house).size(), 0, "and lies there whole")
	var porch := Shelter.measure(house, BuildingGrid.cell_centre(Vector3i(0, 0, 2)) + Vector3.UP * 0.1)
	check(porch.cover > 0.99 and porch.closed < 0.5, "dry, but windy: %.2f" % porch.closed)
	check(Shelter.measure(house, Vector3(1.2, 0.1, 1.2)).closed > 0.7, "the house behind it is not")
	var out := func(x: float) -> bool: return house.stops(Vector3(x, 0.05, 6.4), Vector3(x, 0.05, 8.0), 0.3, 1.2)
	check(not out.call(1.2), "one can leave through an open frame")
	check(out.call(3.6), "but not over the railing")


func test_a_railing_stands_on_platforms_and_bears_nothing() -> void:
	for floor_: StringName in [&"platform", &"jetty", &"floor"]:
		var deck := Building.new()
		var up := 2 if floor_ == &"floor" else 0
		if up > 0:
			Huts.add(deck, &"foundation", 0, 0, 0)
			for way in 4:
				var wall := BuildingGrid.edge(Vector3i.ZERO, way)
				Huts.add(deck, &"wall", wall.x, 0, wall.z, wall.w)
		equal(Huts.add(deck, floor_, 0, up, 0), "", "%s stands" % floor_)
		equal(Huts.add(deck, &"railing", 0, up, 0, 0), "", "a railing along the edge of a %s" % floor_)
		if up == 0:
			check(not deck.problem_with(PlacedPart.new(Huts.part(&"roof"), Vector4i(0, 1, 0, 0))).is_empty(), "it carries no roof")


func test_all_new_parts_are_kept_by_a_save() -> void:
	var house := _house(["###", "###", "###"], &"stone_wall")
	_lay(house, &"steep_shingle_roof", Vector3i(0, 2, 0), 0)
	Huts.add(house, &"stone_wide_window_wall", 1, 0, 0, 0)
	Huts.add(house, &"pane", 1, 0, 0, 0)
	Huts.add(house, &"shutters", 1, 0, 0, 0)
	for roof in house.parts().filter(func(placed: PlacedPart) -> bool: return placed.part.layer == BuildingPart.Layer.ROOF and RoofForm.usual(placed.form()).x == RoofForm.SLOPE):
		house.put(PlacedPart.new(Huts.part(&"roof_window"), roof.at, roof.turn, 1))
	var copy := Building.new()
	equal(copy.load_data(JSON.parse_string(JSON.stringify(house.to_data()["parts"])), Huts.book()), [] as Array[Dictionary], "nothing is lost")
	equal(copy.size(), house.size(), "every part")
	for placed in house.parts():
		var other := copy.find(placed.part.layer, placed.at)
		equal([other.part, other.turn, other.shape], [placed.part, placed.turn, placed.shape], "%s at %s" % [placed.part.id, placed.at])


## The boxes that keep the sun out of a gable once stood up through thin roofs and threw shadows from nowhere.
func test_what_fills_a_gable_stays_below_its_slope() -> void:
	for shape in 4:
		var top := PartShapes.gable_top(shape)
		var climb := top.y / (BuildingGrid.CELL * (0.5 if top.x == 0.0 else 1.0))
		var last := -BuildingGrid.CELL * 0.5
		for i in WallFilling.STRIPS:
			var strip := WallFilling.gable_strip(shape, i, 0.05)
			var seen := WallFilling.gable_strip(shape, i, 0.05, false)
			var from := strip * Vector3(-0.5, 0.5, 0.0)
			check(from.x <= last + 0.001, "shape %d, strip %d: no gap beside the one before" % [shape, i])
			last = (strip * Vector3(0.5, 0.5, 0.0)).x
			for side: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
				var at := strip * Vector3(side, 0.5, 0.0)
				var above := at.y - (top.y - absf(at.x - top.x) * climb)
				check(above > -0.001 and above < 0.075 * climb, "shape %d, strip %d: its top lies in the slope, %.3f above" % [shape, i, above])
				check((strip * Vector3(side, -0.5, 0.0)).y < 0.001, "it leaves no gap above the wall")
				check((seen * Vector3(side, -0.5, 0.0)).y > -0.03, "and what can be seen does not hang down over it")
		check(last >= BuildingGrid.CELL * 0.5 - 0.001, "they reach from end to end")


## A thick wall of stone reaches out from under the slope that lies on it.
func test_walls_and_posts_end_below_the_roof_on_them() -> void:
	for id: StringName in [&"slab_roof", &"steep_shingle_roof"]:
		for floors in [1, 2]:
			var house := _house(["###", "###"], &"stone_wall")
			if floors == 2:
				for x in 3:
					for z in 2:
						equal(Huts.add(house, &"floor", x, 2, z), "", "a floor above")
				for wall in house.parts().filter(func(placed: PlacedPart) -> bool: return placed.part.id == &"stone_wall"):
					equal(Huts.add(house, &"stone_wall", wall.at.x, 2, wall.at.z, wall.at.w), "", "and its walls")
			var top: int = floors * 2
			_lay(house, id, Vector3i(0, top, 0), 0)
			var view := BuildingView.new()
			view.building = house
			var wanted := view._wanted_models()
			var climb: float = Huts.part(id).rise * BuildingGrid.STEP / BuildingGrid.CELL
			var pressed := 0
			for part: StringName in [&"stone_wall"]:
				for source: VisualSource in [Huts.part(part).visual, Huts.part(part).post]:
					var box := source.get_mesh().get_aabb()
					var reach := maxf(-box.position.z, box.end.z)
					for one: Array in wanted.get(source, []):
						var place: Transform3D = one[0]
						var ends: float = (one[1] as Color).a
						if ends <= 0.0:
							continue
						pressed += 1
						near(place.origin.y + ends, top * BuildingGrid.STEP - reach * climb, "%s, %d floors: it ends under the slope" % [id, floors], 0.025)
			# Three walls along each of the two lower edges, and the posts that end there.
			check(pressed >= 6, "%s, %d floors: %d of them carry the lower edge" % [id, floors, pressed])
			check(pressed < house.size(), "but not those of the floor below")
			view.free()
