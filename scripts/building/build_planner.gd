class_name BuildPlanner
extends RefCounted
## Turns a look and a chosen part into a place on a grid. Prefers places where the part
## can really stand, the nearest to the line of sight first.

## From the player.
const REACH := 6.0
const SNAP_CELL := 1.9
const SNAP_EDGE := 1.5
## Roofs are large and mostly seen at a slant.
const SNAP_ROOF := 3.0
const MOST_TRIES := 60
const LEVEL_BONUS := 0.9
## So much worse is a wall half hidden in the floor one stands on.
const SUNK := 4.0
## Better than every place that is only near to the look.
const ON_TOP := -1.0
## A foundation goes this far into a slope, and stands this far out of it.
const DEEPEST := 1.8
const CLEARANCE := 0.06
const MOST_LIFT := 0.6
## The deck of a jetty is this high above the water, and as low as this it still stays dry.
const OVER_WATER := 0.42
const LEAST_OVER_WATER := 0.16
## More than this is a bridge that nobody gets onto.
const MOST_OVER_WATER := 1.7
## How deep the bed may be below the deck, a little less than its posts are long.
const POSTS := 4.9
## The same for a platform, whose posts are longer. In water it stands only near the shore.
const LONG_POSTS := 6.0
const DEEPEST_WATER := 1.1
## A new floor this close to a house lies on the same grid, unless the player turns it.
const IN_LINE_WITHIN := 12.0
## So far above the ground it still does, on one of the levels of that house.
const MOST_ABOVE := 0.75
## The first piece of a jetty reaches back to a shore that is no further than this.
const SHORE_WITHIN := 4.2
## Turning a new building, in steps of this.
const FREE_TURN := PI / 12.0

var _field: BuildingField
var _stations: StationField
## Whether the look ended on something solid within reach.
var _met: bool = false
## The part it ended on, or null.
var _seen: Removal
## The roofs that were worked out for one state of one building: a look around asks for the
## same ones again and again.
var _roofs := RoofSurvey.new()
var _bridges: BridgePlanner


func _init(field: BuildingField, stations: StationField) -> void:
	_field = field
	_stations = stations
	_bridges = BridgePlanner.new(field)


## `turns` counts how often the player pressed the turn button.
func plan(part: BuildingPart, eye: Vector3, view: Vector3, body: Vector3, turns: int) -> BuildPlan:
	if part.layer == BuildingPart.Layer.BRIDGE:
		return _bridges.plan(part, eye, view, body)
	var aim := _aim_point(eye, view, body)
	if part.over_water:
		aim = _on_the_water(aim, eye)
	var best: BuildPlan
	var tries: Array[Dictionary] = []
	# Over a drop the look ends far beyond the house one stands on.
	var close := _field.near(aim, 3.0)
	for building in _field.near(body, 1.5):
		if building not in close:
			close.append(building)
	for building in close:
		tries.append_array(_roofs_on(building, part, eye, view, aim, body, turns) if part.layer == BuildingPart.Layer.ROOF else _places_on(building, part, eye, view, aim, body))
	var top := _place_on_top(part, eye, body)
	if not top.is_empty():
		tries.append(top)
	tries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] < b["score"])
	for i in mini(tries.size(), MOST_TRIES):
		var option := BuildPlan.new()
		option.building = tries[i]["building"]
		if tries[i].has("roof"):
			var roof: RoofPlan = tries[i]["roof"]
			option.placed = tries[i]["placed"]
			option.others = _roofs.open_pieces(roof).filter(func(other: PlacedPart) -> bool: return other.at != option.placed.at)
			option.way = roof.title()
		else:
			option.placed = _fitted(option.building, part, tries[i]["at"], view, turns)
		option.problem = option.building.problem_with(option.placed)
		if option.problem.is_empty():
			option.problem = _problem_in_world(option, body)
		if option.problem.is_empty():
			return option
		if best == null:
			best = option
	if part.on_ground:
		if turns == 0 and not part.follows_ground:
			var beside := _in_line(part, aim, view)
			if beside != null:
				beside.problem = beside.building.problem_with(beside.placed) if beside.building != null else ""
				if beside.problem.is_empty():
					beside.problem = _problem_in_world(beside, body)
				if beside.problem.is_empty():
					return beside
		var fresh := _free_place(part, aim, view, turns)
		fresh.problem = _problem_in_world(fresh, body)
		# Close to a building the player means that one, not a new one beside it.
		if fresh.problem.is_empty() or best == null:
			return fresh
	if best == null:
		best = BuildPlan.new()
		best.placed = PlacedPart.new(part, Vector4i.ZERO)
		best.frame = Transform3D(Basis(Vector3.UP, atan2(-view.x, -view.z)), aim)
		best.frame.origin -= best.frame.basis * best.placed.transform().origin
		best.problem = Building.missing_below(part)
	return best


## Where the look meets something, or the end of what can be reached. `_met` tells which.
func _aim_point(eye: Vector3, view: Vector3, body: Vector3) -> Vector3:
	var to := eye + view * 14.0
	var hit := _field.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, to, GameLayers.SOLID))
	var at: Vector3 = hit["position"] if not hit.is_empty() else to
	var flat := Vector2(at.x - body.x, at.z - body.z)
	_met = not hit.is_empty() and flat.length() <= REACH
	_seen = _field.part_hit(hit) if _met else null
	if flat.length() > REACH:
		at = eye.lerp(at, REACH / flat.length())
	return at


## Who looks at the bed through the water means the spot on the surface.
func _on_the_water(aim: Vector3, eye: Vector3) -> Vector3:
	var level := _field.world.water_level_at(aim.x, aim.z)
	if aim.y >= level or eye.y <= level + 0.05:
		return aim
	return eye.lerp(aim, (eye.y - level) / (eye.y - aim.y))


## Who looks at a wall with another one like it in the hand wants it on top.
func _place_on_top(part: BuildingPart, eye: Vector3, body: Vector3) -> Dictionary:
	if part.layer != BuildingPart.Layer.EDGE or part.on_ground or part.is_gable or _seen == null or _seen.placed == null:
		return {}
	var below := _seen.placed.part
	var building := _seen.building
	if below.layer != BuildingPart.Layer.EDGE or not below.carries:
		return {}
	# Another kind of wall is meant to take its place, except along the upper end.
	var high := (building.frame.affine_inverse() * _seen.at).y / BuildingGrid.STEP - _seen.placed.at.y
	if below != part and high < below.steps_high * 0.75:
		return {}
	var at := _seen.placed.at + Vector4i(0, below.steps_high, 0, 0)
	if building.find(BuildingPart.Layer.EDGE, at) != null or (building.is_sunk(_seen.placed.at) and _stands_above(building, _seen.placed.at, body)):
		return {}
	var beside := BuildingGrid.cells_beside(at)
	if beside.any(func(cell: Vector3i) -> bool: return building.roof_at(cell) != null):
		return {}
	# Nobody builds above a ceiling without seeing it.
	var from := building.frame.affine_inverse() * eye
	var is_here := (from.z > at.z * BuildingGrid.CELL) if at.w == 0 else (from.x > at.x * BuildingGrid.CELL)
	if from.y < at.y * BuildingGrid.STEP and building.floor_at(beside[0 if is_here else 1]) != null:
		return {}
	return {"building": building, "at": at, "score": ON_TOP}


## Whether somebody stands on the higher one of two floors rather than beside the foot of a wall.
func _stands_above(building: Building, at: Vector4i, body: Vector3) -> bool:
	return (building.frame.affine_inverse() * body).y > (at.y + 0.6) * BuildingGrid.STEP


## Every place along the look where the part could go, with how well each one is meant.
func _places_on(building: Building, part: BuildingPart, eye: Vector3, view: Vector3, aim: Vector3, body: Vector3) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var inside := building.frame.affine_inverse()
	var from := inside * eye
	var way := inside.basis * view
	var point := inside * aim
	var limit := from.distance_to(point) + 0.9
	var on_edge := part.layer in [BuildingPart.Layer.EDGE, BuildingPart.Layer.DOOR, BuildingPart.Layer.PANE]
	# Doors, shutters and panes are meant by their middle, which is above their foot.
	var least := float(part.rise) if part.is_slope or part.layer == BuildingPart.Layer.HATCH else (2.0 if part.layer in [BuildingPart.Layer.DOOR, BuildingPart.Layer.PANE] else 0.0)
	var high := maxf(part.steps_high, least) * BuildingGrid.STEP * 0.5
	var seen: Dictionary[Vector4i, bool] = {}
	for i in ceili(limit / BuildingGrid.STEP) + 1:
		var spot := from + way * minf(i * BuildingGrid.STEP, limit)
		var cell := BuildingGrid.cell_at(spot)
		var level := floori((spot.y - high) / BuildingGrid.STEP)
		for y in range(level - 1, level + 3):
			for z in range(cell.y - 1, cell.y + 2):
				for x in range(cell.x - 1, cell.x + 2):
					for side in (2 if on_edge else 1):
						var at := Vector4i(x, y, z, side)
						if seen.has(at):
							continue
						seen[at] = true
						var centre := (BuildingGrid.edge_centre(at) if on_edge else BuildingGrid.cell_centre(Vector3i(x, y, z))) + Vector3.UP * high
						# Nobody means a wall behind their back.
						if on_edge and (centre - from).dot(way) < 0.0:
							continue
						var along := clampf((centre - from).dot(way), 0.0, limit)
						var gap := centre.distance_to(from + way * along)
						if gap > (SNAP_EDGE if on_edge else SNAP_CELL):
							continue
						var score := gap + (centre.distance_to(point) * 0.25 if _met else along * 0.05)
						if _met and part.layer == BuildingPart.Layer.EDGE and not part.is_gable:
							# A look at the floor means the edge beside that spot, however high a wall gets.
							var foot := centre - Vector3.UP * high
							var nearest := Geometry3D.get_closest_points_between_segments(from, from + way * limit, foot, centre + Vector3.UP * high)
							score = nearest[0].distance_to(nearest[1]) + Geometry3D.get_closest_point_to_segment(point, foot, centre + Vector3.UP * high).distance_to(point) * 0.5
						if part.is_gable and _roof_beside(building, at) == null:
							score += 4.0
						if part.layer == BuildingPart.Layer.EDGE and not part.on_ground and building.is_sunk(at) and _stands_above(building, at, body):
							score += SUNK
						if part.layer == BuildingPart.Layer.FLOOR and _continues_floor(building, Vector3i(x, y, z)):
							# Who looks past the edge of a platform sees ground far below it.
							score -= LEVEL_BONUS * (2.5 if part.on_posts else 1.0)
						if part.layer == BuildingPart.Layer.STAIRS and _continues_stairs(building, Vector3i(x, y, z)):
							score -= LEVEL_BONUS
						found.append({"building": building, "at": at, "score": score})
	return found


## Roofs belong to a plan for the whole house. Beyond its walls they go on from the roofs
## that are there.
func _roofs_on(building: Building, part: BuildingPart, eye: Vector3, view: Vector3, aim: Vector3, body: Vector3, turns: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var inside := building.frame.affine_inverse()
	var from := inside * eye
	var way := inside.basis * view
	var point := inside * aim
	var limit := from.distance_to(point) + 0.9
	_roofs.begin(building, part, turns)
	var plans: Array[RoofPlan] = []
	var tried: Dictionary[Vector3i, bool] = {}
	for i in ceili(limit / BuildingGrid.STEP) + 1:
		var spot := from + way * minf(i * BuildingGrid.STEP, limit)
		var cell := BuildingGrid.cell_at(spot)
		for z in range(cell.y - 1, cell.y + 2):
			for x in range(cell.x - 1, cell.x + 2):
				for y in range(floori(spot.y / BuildingGrid.STEP) - RoofPlan.HIGHEST * part.rise, floori(spot.y / BuildingGrid.STEP) + 3):
					var at := Vector3i(x, y, z)
					if tried.has(at):
						continue
					tried[at] = true
					var plan := _roofs.over(at)
					if plan != null and plan not in plans:
						plans.append(plan)
	for roof in plans:
		var open := _roofs.open_pieces(roof)
		for cell in roof.cells:
			var placed := roof.piece(cell)
			var centre := BuildingGrid.cell_centre(placed.cell()) + Vector3.UP * BuildingGrid.STEP * part.rise * 0.5
			var along := clampf((centre - from).dot(way), 0.0, limit)
			var gap := centre.distance_to(from + way * along)
			if gap > SNAP_ROOF:
				continue
			# What is there already comes last, so that one goes on to the next open cell.
			var is_there := placed not in open
			var score := gap + (centre.distance_to(point) * 0.25 if _met else along * 0.05) + (10.0 if is_there else 0.0)
			found.append({"building": building, "at": placed.at, "score": score, "roof": roof, "placed": placed})
	for place in _places_on(building, part, eye, view, aim, body):
		var at: Vector4i = place["at"]
		if not plans.any(func(known: RoofPlan) -> bool: return known.cells.has(Vector2i(at.x, at.z))):
			place["score"] += 2.0
			found.append(place)
	return found


## Floors mostly go on at the height of the one beside them.
func _continues_floor(building: Building, cell: Vector3i) -> bool:
	for way in 4:
		if building.floor_at(BuildingGrid.ahead(cell, way)) != null:
			return true
	return false


## Stairs mostly go on from a flight above or below.
func _continues_stairs(building: Building, cell: Vector3i) -> bool:
	for turn in 4:
		if _is_flight(building, BuildingGrid.ahead(cell, turn, 1), turn) or _is_flight(building, BuildingGrid.ahead(cell, turn + 2, -1), turn):
			return true
	return false


func _is_flight(building: Building, cell: Vector3i, turn: int) -> bool:
	var other := building.find(BuildingPart.Layer.STAIRS, Vector4i(cell.x, cell.y, cell.z, 0))
	return other != null and other.turn == posmod(turn, 4)


## A part turned the way that suits its neighbours, and then as often as asked.
func _fitted(building: Building, part: BuildingPart, at: Vector4i, view: Vector3, turns: int) -> PlacedPart:
	var way := building.frame.basis.inverse() * view
	var placed := PlacedPart.new(part, at, _natural_turn(building, part, at, way) + turns)
	if part.is_gable:
		var roof := _roof_beside(building, at)
		if roof != null:
			placed.shape = int(RoofForm.edge(roof.form(), _way_to(roof, at)) == RoofForm.Edge.PEAK) + 2 * (roof.part.rise - 1)
	if part.layer == BuildingPart.Layer.HATCH:
		var below := building.roof_at(placed.cell())
		if below != null:
			placed.shape = below.part.rise - 1
			placed.turn = below.turn
	if part.follows_ground:
		placed.ends = _ground_at_ends(building.frame, at)
	return placed


func _natural_turn(building: Building, part: BuildingPart, at: Vector4i, way: Vector3) -> int:
	var cell := Vector3i(at.x, at.y, at.z)
	if part.over_water:
		# What stands there already only turns when the player asks for it.
		var there := building.find(part.layer, at)
		if there != null and there.part == part:
			return there.turn
		# A jetty goes the way one looks.
		return 1 if absf(way.x) > absf(way.z) else 0
	match part.layer:
		BuildingPart.Layer.EDGE:
			if part.is_gable:
				var roof := _roof_beside(building, at)
				if roof != null:
					var side := _way_to(roof, at)
					var look := RoofForm.edge(roof.form(), side)
					if look == RoofForm.Edge.PEAK:
						return 0 if side in [2, 1] else 1
					# Gables rise towards their own +X, which looks to +X or +Z.
					var up := posmod(side + (1 if look == RoofForm.Edge.RISING else 3), 4)
					return 0 if up in [2, 3] else 1
				return 0
			# The boards go outside: away from the floor.
			var here := building.floor_at(cell) != null
			var beyond := building.floor_at(BuildingGrid.cells_beside(at)[1]) != null
			if here != beyond:
				return 1 if here == (at.w == 0) else 0
			return 0
		BuildingPart.Layer.DOOR, BuildingPart.Layer.PANE:
			var opening := building.find(BuildingPart.Layer.EDGE, at)
			return opening.turn if opening != null else 0
		BuildingPart.Layer.ROOF, BuildingPart.Layer.STAIRS:
			var best := 0
			var best_score := -INF
			for turn in 4:
				var ahead := BuildingGrid.DIRECTIONS[turn]
				var score := Vector2(way.x, way.z).normalized().dot(Vector2(ahead)) * 0.5
				if part.layer == BuildingPart.Layer.ROOF:
					score += _roof_liking(building, cell, turn)
				elif building.floor_at(BuildingGrid.ahead(cell, turn, 1)) != null:
					score += 2.0
				elif _is_flight(building, BuildingGrid.ahead(cell, turn, 1), turn) or _is_flight(building, BuildingGrid.ahead(cell, turn + 2, -1), turn):
					score += 2.5
				if score > best_score:
					best_score = score
					best = turn
			return best
	return 0


## Walls and gables that still belong under the open sides of a roof, from the lowest up.
func open_gables(building: Building, low: StringName = &"half_wall", top: StringName = &"gable") -> Array[PlacedPart]:
	var found: Array[PlacedPart] = []
	for roof in building.parts():
		if roof.part.layer != BuildingPart.Layer.ROOF:
			continue
		for way in 4:
			var at := BuildingGrid.edge(roof.cell(), way)
			var is_high := RoofForm.edge(roof.form(), way) == RoofForm.Edge.HIGH
			if (_roof_beside(building, at) != roof and not is_high) or (is_high and (building.roof_at(BuildingGrid.ahead(roof.cell(), way)) != null or building.roof_at(BuildingGrid.ahead(roof.cell(), way, roof.part.rise)) != null)):
				continue
			var from := at.y
			while from > 0 and not building.wall_top_at(Vector4i(at.x, from, at.z, at.w)):
				from -= 1
			if from == 0:
				continue
			for y in range(from, at.y + (roof.part.rise if is_high else 0)):
				found.append(_fitted(building, _field.find_part(low), Vector4i(at.x, y, at.z, at.w), Vector3.FORWARD, 0))
			if not is_high:
				found.append(_fitted(building, _field.find_part(top), at, Vector3.FORWARD, 0))
	return found


## The roof whose open side an edge lies under, or null.
func _roof_beside(building: Building, at: Vector4i) -> PlacedPart:
	var beside := BuildingGrid.cells_beside(at)
	for i in 2:
		var roof := building.roof_at(beside[i])
		if roof == null or RoofForm.edge(roof.form(), _way_to(roof, at)) in [RoofForm.Edge.LOW, RoofForm.Edge.HIGH]:
			continue
		# Under a roof that goes on there is nothing to close.
		var other := building.roof_at(beside[1 - i])
		if not roof.meets(_way_to(roof, at), other):
			return roof
	return null


func _way_to(roof: PlacedPart, edge: Vector4i) -> int:
	for way in 4:
		if BuildingGrid.edge(roof.cell(), way) == edge:
			return way
	return 0


## Roofs like a wall under their low edge, none under their high one, and company.
func _roof_liking(building: Building, cell: Vector3i, turn: int) -> float:
	var score := 0.0
	for low: bool in [true, false]:
		var edge := BuildingGrid.edge(cell, turn + (2 if low else 0))
		for high: int in [1, 2]:
			var wall := building.find(BuildingPart.Layer.EDGE, edge - Vector4i(0, high, 0, 0))
			if wall != null and wall.part.steps_high == high:
				score += 2.0 if low else -1.5
	for way: int in [1, 3]:
		var beside := building.roof_at(BuildingGrid.ahead(cell, turn + way))
		if beside != null and beside.turn == turn:
			score += 1.5
	var across := building.roof_at(BuildingGrid.ahead(cell, turn))
	if across != null and across.turn == posmod(turn + 2, 4):
		score += 1.5
	var below := building.roof_at(BuildingGrid.ahead(cell, turn + 2, -1))
	if below != null and below.turn == turn:
		score += 2.0
	return score


## A floor near a house, but not beside it, on the grid of that house. Where none of its
## levels suits the ground, only as straight as the house. Null without a house.
func _in_line(part: BuildingPart, aim: Vector3, view: Vector3) -> BuildPlan:
	var nearest: Building = null
	var least := IN_LINE_WITHIN
	for building in _field.near(aim, IN_LINE_WITHIN):
		for placed in building.parts():
			if placed.part.layer == BuildingPart.Layer.FLOOR:
				var at := building.frame * placed.transform().origin
				var gap := Vector2(at.x - aim.x, at.z - aim.z).length()
				if gap < least:
					least = gap
					nearest = building
	if nearest == null:
		return null
	var inside := nearest.frame.affine_inverse() * aim
	var cell := BuildingGrid.cell_at(inside)
	var here := BuildPlan.new()
	here.building = nearest
	here.placed = PlacedPart.new(part, Vector4i(cell.x, 0, cell.y, 0), _natural_turn(nearest, part, Vector4i(cell.x, 0, cell.y, 0), nearest.frame.basis.inverse() * view))
	var place := here.place()
	var lowest := _lowest_deck(part, place)
	var level := ceili((lowest - nearest.frame.origin.y) / BuildingGrid.STEP - 0.01)
	var deck := nearest.frame.origin.y + level * BuildingGrid.STEP
	here.way = "In line with your house"
	if deck - lowest < MOST_ABOVE or part.on_posts:
		here.placed.at.y = level
		return here
	here.building = null
	here.frame = Transform3D(nearest.frame.basis, nearest.frame * BuildingGrid.corner(Vector3i(cell.x, 0, cell.y)))
	here.frame.origin.y = lowest + 0.05
	here.placed.at = Vector4i.ZERO
	here.way = "In line with your house, at its own height"
	return here


## As low as a floor could lie at a place, whatever its height.
func _lowest_deck(part: BuildingPart, place: Transform3D) -> float:
	if part.over_water:
		return _water_under(place).y + LEAST_OVER_WATER
	var lowest := _ground_under(place).y + CLEARANCE
	return maxf(lowest, _wet_level(place) + OVER_WATER) if part.on_posts else lowest


## The water around a cell that stands above the ground, or -INF on dry land.
func _wet_level(place: Transform3D) -> float:
	var level := -INF
	for corner: Vector3 in [Vector3.ZERO, Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(-0.5, 0, 0.5), Vector3(0.5, 0, 0.5)]:
		var spot := place * (corner * BuildingGrid.CELL)
		var water := _field.world.water_level_at(spot.x, spot.z)
		if water > _field.world.height_at(spot.x, spot.z) - 0.05:
			level = maxf(level, water)
	return level


## The beginning of a new building.
func _free_place(part: BuildingPart, aim: Vector3, view: Vector3, turns: int) -> BuildPlan:
	var fresh := BuildPlan.new()
	fresh.placed = PlacedPart.new(part, Vector4i.ZERO, 0)
	var turn := snappedf(atan2(-view.x, -view.z), FREE_TURN) + turns * FREE_TURN
	fresh.frame = Transform3D(Basis(Vector3.UP, turn), Vector3(aim.x, 0.0, aim.z))
	var middle := fresh.placed.transform().origin
	fresh.frame.origin -= fresh.frame.basis * middle
	if part.over_water:
		fresh.frame.origin -= _way_to_the_shore(fresh.place(), view)
		fresh.frame.origin.y = _water_under(fresh.place()).y + OVER_WATER
	elif part.follows_ground:
		fresh.frame.origin.y = _field.world.height_at(aim.x, aim.z)
		fresh.placed.ends = _ground_at_ends(fresh.frame, Vector4i.ZERO)
	else:
		# On a slope a little higher, so that the next cells uphill fit as well.
		var own := _ground_under(fresh.place()).y
		var around := _ground_under(fresh.place(), 3.0).y
		fresh.frame.origin.y = maxf(own, minf(around, own + MOST_LIFT)) + CLEARANCE + 0.05
		if part.on_posts:
			fresh.frame.origin.y = maxf(fresh.frame.origin.y, _wet_level(fresh.place()) + OVER_WATER)
	return fresh


## How far a jetty that would begin in the water comes back, so that one steps onto it with
## dry feet. Nothing when the shore is too far.
func _way_to_the_shore(place: Transform3D, view: Vector3) -> Vector3:
	var way := (view * Vector3(1, 0, 1)).normalized()
	var near_edge := place.origin - way * BuildingGrid.CELL * 0.5
	var back := 0.0
	while back <= SHORE_WITHIN:
		var spot := near_edge - way * back
		if _field.world.height_at(spot.x, spot.z) > _field.world.water_level_at(spot.x, spot.z) - 0.02:
			return way * back
		back += 0.1
	return Vector3.ZERO


func _ground_at_ends(frame: Transform3D, at: Vector4i) -> Vector2:
	var heights := Vector2.ZERO
	for i in 2:
		var end := frame * BuildingGrid.corner(BuildingGrid.ends(at)[i])
		heights[i] = _field.world.height_at(end.x, end.z) - end.y
	return heights


## Lowest and highest ground under a cell, or under as many as `cells` side by side.
func _ground_under(place: Transform3D, cells: float = 1.0) -> Vector2:
	var range_ := Vector2(INF, -INF)
	# As close together for many cells as for one, or a bump shows up only when the next one is laid.
	var steps := roundi(6.0 * cells)
	for i in steps + 1:
		for j in steps + 1:
			var spot := place * (Vector3(i / float(steps) - 0.5, 0.0, j / float(steps) - 0.5) * BuildingGrid.CELL * cells)
			var height := _field.world.height_at(spot.x, spot.z)
			range_ = Vector2(minf(range_.x, height), maxf(range_.y, height))
	return range_


## Lowest and highest water around a cell. Rivers fall.
func _water_under(place: Transform3D) -> Vector2:
	var range_ := Vector2(INF, -INF)
	for corner: Vector3 in [Vector3.ZERO, Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(-0.5, 0, 0.5), Vector3(0.5, 0, 0.5)]:
		var spot := place * (corner * BuildingGrid.CELL)
		var level := _field.world.water_level_at(spot.x, spot.z)
		range_ = Vector2(minf(range_.x, level), maxf(range_.y, level))
	return range_


## Why a piece of a jetty cannot be here, or nothing.
func _problem_over_water(option: BuildPlan) -> String:
	var place := option.place()
	var deck := place.origin.y
	var ground := _ground_under(place)
	var water := _water_under(place)
	if ground.x > water.y + 0.1:
		return "A jetty begins at the edge of the water"
	if ground.y > deck - 0.03:
		return "The ground is too high here"
	if deck < water.y + LEAST_OVER_WATER or deck > water.x + MOST_OVER_WATER:
		return "The water is at another height here. Look a little further to begin a new one"
	if ground.x < deck - POSTS:
		return "The water is too deep for posts"
	return ""


## Why a platform cannot stand here, or nothing.
func _problem_on_posts(option: BuildPlan, body: Vector3) -> String:
	var place := option.place()
	var deck := place.origin.y
	var ground := _ground_under(place)
	if ground.y > deck - CLEARANCE + 0.02:
		return "The ground is too high here"
	if ground.x < deck - LONG_POSTS:
		return "The ground is too far below for posts"
	var water := _wet_level(place)
	if water > deck - LEAST_OVER_WATER:
		return "The water is too high here"
	if water - ground.x > DEEPEST_WATER:
		return "The water is too deep here. A jetty goes further out"
	# Beside it one is lifted onto the deck, below it there has to be room.
	if deck - body.y > 0.9 and _stands_in(PartShapes.bounds(option.placed.part), place.affine_inverse() * body, 0.24, 1.75):
		return "You are standing in the way"
	return ""


func _problem_in_world(option: BuildPlan, body: Vector3) -> String:
	var part := option.placed.part
	var place := option.place()
	var world := _field.world
	var middle := place.origin
	if world.is_underground(body) or world.is_underground(middle):
		return "Not inside a cave"
	var taken := world.places.taken_by(Vector2(middle.x, middle.z), 1.4)
	if taken != null:
		return "%s is in the way" % taken.definition.display_name
	if part.over_water:
		var problem := _problem_over_water(option)
		if not problem.is_empty():
			return problem
	elif part.on_posts:
		var problem := _problem_on_posts(option, body)
		if not problem.is_empty():
			return problem
	elif part.on_ground:
		if world.water_level_at(middle.x, middle.z) > world.height_at(middle.x, middle.z) - 0.05:
			return "The ground is too wet"
		if part.follows_ground:
			if absf(option.placed.ends.x - option.placed.ends.y) > 1.5:
				return "The ground is too steep"
		else:
			var ground := _ground_under(place)
			if ground.y > place.origin.y - CLEARANCE + 0.02:
				return "The ground is too high here"
			if ground.x < place.origin.y - DEEPEST:
				return "The ground falls away too far"
	elif part.layer == BuildingPart.Layer.STAIRS:
		var is_buried := true
		for along: float in [0.5, 0.0, -0.5]:
			var spot := place * Vector3(0.0, (0.5 - along) * BuildingGrid.STEP, along * BuildingGrid.CELL)
			is_buried = is_buried and world.height_at(spot.x, spot.z) > spot.y
		if is_buried:
			return "The ground is too high here"
	var old := option.building.find(part.layer, option.placed.at) if option.building != null else null
	var light := _stations.standing_on(option.building, old) if old != null and part.layer == BuildingPart.Layer.EDGE else null
	if light != null:
		return "Take the %s off this wall first" % light.definition.display_name.to_lower()
	var space := PartShapes.bounds(part)
	var inside := place.affine_inverse()
	if part.layer not in [BuildingPart.Layer.DOOR, BuildingPart.Layer.PANE, BuildingPart.Layer.HATCH]:
		for resource in world.solid_resources_near(middle, 5.0):
			var definition := resource.definition
			var width := definition.footprint * resource.scale * 0.8 if definition.collides_as_mesh else definition.collider_radius * resource.scale
			var foot := inside * resource.transform.origin
			if _is_over(space, foot, width) and foot.y < space.end.y and foot.y > space.position.y - (0.3 if part.on_ground and not part.on_posts else 7.0):
				return "%s is in the way" % definition.display_name
		if _stands_in(space, inside * (body + Vector3.UP * 0.1), 0.24, 1.7) and part.layer != BuildingPart.Layer.FLOOR:
			return "You are standing in the way"
		for station in _stations.things_near(middle, 3.5):
			if not station.definition.hangs_on_wall and _stands_in(space, inside * (station.global_position + Vector3.UP * 0.05), station.definition.collider_radius * 0.8, station.definition.collider_height):
				return "%s is in the way" % station.definition.display_name
	for other in _field.near(middle, 1.0):
		if other == option.building:
			continue
		for bridge in other.bridges():
			var over := other.frame.affine_inverse() * middle
			if absf(bridge.deck_at(over) - over.y) < BuildingGrid.STEP:
				return "A bridge is in the way"
		for placed in other.parts():
			if placed.part.layer == BuildingPart.Layer.BRIDGE:
				continue
			var gap := inside * (other.frame * placed.transform().origin)
			var limit := BuildingGrid.CELL * (0.98 if not placed.is_on_edge() and not option.placed.is_on_edge() else 0.45)
			if Vector2(gap.x, gap.z).length() < limit and absf(gap.y) < BuildingGrid.STEP:
				return "Another building is in the way"
	return ""


static func _is_over(space: AABB, at: Vector3, width: float) -> bool:
	return at.x > space.position.x - width and at.x < space.end.x + width and at.z > space.position.z - width and at.z < space.end.z + width


static func _stands_in(space: AABB, feet: Vector3, width: float, height: float) -> bool:
	return _is_over(space, feet, width) and feet.y < space.end.y and feet.y + height > space.position.y
