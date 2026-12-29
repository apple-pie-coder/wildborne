extends TestCase
## Roofs over houses of every outline: no gaps, no steps, and each piece rests on something.

const OUTLINES: Dictionary[String, Array] = {
	"corner": ["##..", "##..", "####", "####"],
	"narrow corner": ["#..", "#..", "###"],
	"tee": ["..##..", "..##..", "######", "######"],
	"narrow tee": [".#.", ".#.", "###"],
	"cross": [".#.", "###", ".#."],
	"wide cross": ["..##..", "..##..", "######", "######", "..##..", "..##.."],
	"court": ["##..##", "##..##", "######", "######"],
	"steps": ["##...", "###..", ".####", "..###"],
	"bay": ["#####", "#####", "#####", "..#.."],
	"hall and porch": ["####", "####", "####", ".##."],
}


func test_every_rectangle_gets_a_whole_roof() -> void:
	for x in range(1, 7):
		for z in range(1, 7):
			var rows: Array[String] = []
			for i in z:
				rows.append("#".repeat(x))
			_roof_over("%d by %d" % [x, z], rows)


func test_every_outline_gets_a_whole_roof() -> void:
	for title in OUTLINES:
		_roof_over(title, OUTLINES[title])


func test_a_long_house_has_its_ridge_along_it_and_two_gables() -> void:
	var house := _house(["###", "###", "###", "###", "###"])
	var plan := RoofPlan.over(house, Huts.part(&"roof"), Vector3i(1, 2, 1), 0)
	equal(plan.styles[0], Vector2i(RoofPlan.Style.GABLE, 1), "the ridge runs the long way")
	for z in 5:
		equal([plan.piece(Vector2i(0, z)).turn, plan.piece(Vector2i(2, z)).turn], [3, 1], "both sides rise to the middle")
		equal([plan.piece(Vector2i(1, z)).shape, plan.piece(Vector2i(1, z)).at.y], [5, 3], "where the ridge lies one step higher")
	plan = RoofPlan.over(house, Huts.part(&"roof"), Vector3i(1, 2, 1), 1)
	equal(plan.piece(Vector2i(0, 0)).shape, 3, "a hip at the corner")
	equal(plan.piece(Vector2i(1, 1)).shape, 7, "the ridge ends before the wall")


func test_a_house_remembers_the_kind_of_its_roof() -> void:
	var house := _house(["###", "###", "###"])
	var part := Huts.part(&"roof")
	var hipped := RoofPlan.over(house, part, Vector3i(0, 2, 0), 1)
	equal(hipped.style.x, RoofPlan.Style.HIP, "chosen with the turn button")
	# This piece would suit a roof with gables as well.
	house.put(hipped.piece(Vector2i(1, 0)))
	equal(RoofPlan.over(house, part, Vector3i(2, 2, 2), 0).style, hipped.style, "the rest follows")
	var again := Building.new()
	equal(again.load_data(JSON.parse_string(JSON.stringify(house.to_data()["parts"])), Huts.book()), [] as Array[Dictionary], "read back")
	equal(RoofPlan.over(again, part, Vector3i(2, 2, 2), 0).style, hipped.style, "also after loading")


func test_old_roofs_make_way() -> void:
	# As the game built them until 0.8.0: everything flat on the walls.
	var house := _house(["###", "###", "###"])
	var part := Huts.part(&"roof")
	for x in 3:
		for z in 3:
			equal(Huts.add(house, &"roof", x, 2, z, 0, 2 if z == 0 else 0), "", "an old piece")
	var plan := RoofPlan.over(house, part, Vector3i(1, 2, 1), 0)
	var open := plan.open_pieces(house)
	check(open.size() >= 3, "%d pieces are wrong" % open.size())
	for i in 20:
		for wanted in plan.open_pieces(house):
			if house.problem_with(wanted).is_empty():
				for other in house.roofs_across(wanted):
					house.take(other)
				house.put(wanted)
	equal(plan.open_pieces(house).size(), 0, "a whole roof in the end")
	equal(house.parts().filter(func(one: PlacedPart) -> bool: return one.part == part).size(), 9, "with one piece over each cell")


func test_a_terrace_stays_open_and_upper_floors_carry_the_roof() -> void:
	var house := _house(["##", "##"])
	for x in 2:
		equal(Huts.add(house, &"foundation", x, 0, 2), "", "a terrace in front")
	var part := Huts.part(&"roof")
	equal(RoofPlan.over(house, part, Vector3i(0, 2, 0), 0).cells.size(), 4, "it is not under the roof")
	for x in 2:
		for z in 2:
			equal(Huts.add(house, &"floor", x, 2, z), "", "a ceiling")
	equal(RoofPlan.over(house, part, Vector3i(0, 2, 0), 0).cells.size(), 4, "a loft under the roof")
	equal(Huts.add(house, &"wall", 0, 2, 0), "", "a wall upstairs")
	equal(RoofPlan.over(house, part, Vector3i(0, 2, 0), 0), null, "now the roof goes higher")
	check(RoofPlan.over(house, part, Vector3i(0, 4, 0), 0) != null, "onto that wall")


func test_inner_walls_do_not_divide_the_roof() -> void:
	var house := _house(["####", "####"])
	for z in 2:
		equal(Huts.add(house, &"wall", 2, 0, z, 1), "", "between two rooms")
	equal(RoofPlan.over(house, Huts.part(&"roof"), Vector3i(0, 2, 0), 0).cells.size(), 8, "one roof over both")


## Every number of closed sides and corners has a model, and models and collisions agree.
func test_all_forms_have_a_look_and_an_outline() -> void:
	var part := Huts.part(&"roof")
	var forms := 0
	for form in range(1, 256):
		var fits := true
		for i in 4:
			fits = fits and not (form & (16 << i) and form & ((1 << i) | (1 << ((i + 1) % 4))))
		if not fits:
			continue
		var usual := RoofForm.usual(form)
		equal(RoofForm.turned(usual.x, usual.y), form, "turned back")
		if usual.y == 0 or not part.looks.has(usual.x):
			forms += 1
		check(usual.x == RoofForm.SLOPE or part.looks.has(usual.x), "form %d has a model" % usual.x)
		var area := 0.0
		for facet in RoofForm.facets(form):
			check(Geometry2D.convex_hull(facet).size() - 1 <= facet.size(), "flat pieces")
			for i in range(1, facet.size() - 1):
				area += absf((facet[i] - facet[0]).cross(facet[i + 1] - facet[0])) * 0.5
			# Flat means that every corner lies in one plane.
			var middle := Vector2.ZERO
			var high := 0.0
			for spot in facet:
				middle += spot / facet.size()
				high += RoofForm.height(form, spot) / facet.size()
			near(RoofForm.height(form, middle), high, "form %d is flat between its corners" % form, 0.0001)
		near(area, 4.0, "form %d covers its cell" % form, 0.0001)
	check(forms >= 14, "%d forms" % forms)


func _house(rows: Array) -> Building:
	var house := Building.new()
	var cells: Dictionary[Vector2i, bool] = {}
	for z in rows.size():
		for x in (rows[z] as String).length():
			if rows[z][x] == "#":
				cells[Vector2i(x, z)] = true
				Huts.add(house, &"foundation", x, 0, z)
	for cell in cells:
		for way in 4:
			if not cells.has(cell + BuildingGrid.DIRECTIONS[way]):
				var at := BuildingGrid.edge(Vector3i(cell.x, 0, cell.y), way)
				equal(Huts.add(house, &"wall", at.x, at.y, at.z, at.w), "", "a wall")
	return house


func _roof_over(title: String, rows: Array) -> void:
	var empty := _house(rows)
	var part := Huts.part(&"roof")
	var start := Vector2i((rows[0] as String).find("#"), 0)
	var many := RoofPlan.over(empty, part, Vector3i(start.x, 2, start.y), 0).styles.size()
	for turns in many:
		var house := Building.new()
		house.load_data(empty.to_data()["parts"], Huts.book())
		var plan := RoofPlan.over(house, part, Vector3i(start.x, 2, start.y), turns)
		var what := "%s, %s %s" % [title, RoofPlan.Style.find_key(plan.style.x), plan.style.y]
		equal(plan.cells.size(), "".join(rows).count("#"), "%s covers the house" % what)
		# In whatever order it works out, as a player would.
		var before := -1
		while before != house.size():
			before = house.size()
			for wanted in plan.open_pieces(house):
				if house.problem_with(wanted).is_empty():
					house.put(wanted)
		if plan.style.x != RoofPlan.Style.LEAN:
			equal(plan.open_pieces(house).size(), 0, "%s is finished" % what)
		for cell in plan.cells:
			var here := plan.piece(cell)
			for way in [2, 3]:
				var next: Vector2i = cell + BuildingGrid.DIRECTIONS[way]
				if not plan.cells.has(next) or plan.style.x == RoofPlan.Style.LEAN:
					continue
				var there := plan.piece(next)
				var ahead := Vector2(BuildingGrid.DIRECTIONS[way])
				for side: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
					var mine := here.at.y + RoofForm.height(here.form(), ahead + ahead.orthogonal() * side)
					var theirs := there.at.y + RoofForm.height(there.form(), -ahead + ahead.orthogonal() * side)
					if not is_equal_approx(mine, theirs):
						check(false, "%s has a step between %s and %s: %.2f and %.2f" % [what, cell, next, mine, theirs])
						break
		checks += 1
