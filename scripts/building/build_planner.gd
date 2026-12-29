class_name BuildPlanner
extends RefCounted
## Turns a look and a chosen part into a place on a grid. Prefers places where the part
## can really stand, the nearest to the line of sight first.

## From the player.
const REACH := 6.0
const SNAP_CELL := 1.9
const SNAP_EDGE := 1.5
const MOST_TRIES := 60
const LEVEL_BONUS := 0.9
## A foundation goes this far into a slope, and stands this far out of it.
const DEEPEST := 1.8
const CLEARANCE := 0.06
const MOST_LIFT := 0.45
## Turning a new building, in steps of this.
const FREE_TURN := PI / 12.0

var _field: BuildingField
var _stations: StationField
## Whether the look ended on something solid within reach.
var _met: bool = false


func _init(field: BuildingField, stations: StationField) -> void:
	_field = field
	_stations = stations


## `turns` counts how often the player pressed the turn button.
func plan(part: BuildingPart, eye: Vector3, view: Vector3, body: Vector3, turns: int) -> BuildPlan:
	var aim := _aim_point(eye, view, body)
	var best: BuildPlan
	var tries: Array[Dictionary] = []
	for building in _field.near(aim, 3.0):
		tries.append_array(_places_on(building, part, eye, view, aim))
	tries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] < b["score"])
	for i in mini(tries.size(), MOST_TRIES):
		var option := BuildPlan.new()
		option.building = tries[i]["building"]
		option.placed = _fitted(option.building, part, tries[i]["at"], view, turns)
		option.problem = option.building.problem_with(option.placed)
		if option.problem.is_empty():
			option.problem = _problem_in_world(option, body)
		if option.problem.is_empty():
			return option
		if best == null:
			best = option
	if part.on_ground:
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
		best.problem = "It needs a doorway" if part.layer == BuildingPart.Layer.DOOR else "It needs something to rest on"
	return best


## Where the look meets something, or the end of what can be reached. `_met` tells which.
func _aim_point(eye: Vector3, view: Vector3, body: Vector3) -> Vector3:
	var to := eye + view * 14.0
	var hit := _field.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, to, GameLayers.SOLID))
	var at: Vector3 = hit["position"] if not hit.is_empty() else to
	var flat := Vector2(at.x - body.x, at.z - body.z)
	_met = not hit.is_empty() and flat.length() <= REACH
	if flat.length() > REACH:
		at = eye.lerp(at, REACH / flat.length())
	return at


## Every place along the look where the part could go, with how well each one is meant.
func _places_on(building: Building, part: BuildingPart, eye: Vector3, view: Vector3, aim: Vector3) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var inside := building.frame.affine_inverse()
	var from := inside * eye
	var way := inside.basis * view
	var point := inside * aim
	var limit := from.distance_to(point) + 0.9
	var on_edge := part.layer == BuildingPart.Layer.EDGE or part.layer == BuildingPart.Layer.DOOR
	var high := maxf(part.steps_high, 1.0 if part.is_slope else 0.0) * BuildingGrid.STEP * 0.5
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
						var along := clampf((centre - from).dot(way), 0.0, limit)
						var gap := centre.distance_to(from + way * along)
						if gap > (SNAP_EDGE if on_edge else SNAP_CELL):
							continue
						var score := gap + (centre.distance_to(point) * 0.25 if _met else along * 0.05)
						if part.layer == BuildingPart.Layer.FLOOR and _continues_floor(building, Vector3i(x, y, z)):
							score -= LEVEL_BONUS
						found.append({"building": building, "at": at, "score": score})
	return found


## Floors mostly go on at the height of the one beside them.
func _continues_floor(building: Building, cell: Vector3i) -> bool:
	for way in 4:
		if building.floor_at(BuildingGrid.ahead(cell, way)) != null:
			return true
	return false


## A part turned the way that suits its neighbours, and then as often as asked.
func _fitted(building: Building, part: BuildingPart, at: Vector4i, view: Vector3, turns: int) -> PlacedPart:
	var way := building.frame.basis.inverse() * view
	var placed := PlacedPart.new(part, at, _natural_turn(building, part, at, way) + turns)
	if part.follows_ground:
		placed.ends = _ground_at_ends(building.frame, at)
	return placed


func _natural_turn(building: Building, part: BuildingPart, at: Vector4i, way: Vector3) -> int:
	var cell := Vector3i(at.x, at.y, at.z)
	match part.layer:
		BuildingPart.Layer.EDGE:
			if part.is_gable:
				for beside in BuildingGrid.cells_beside(at):
					var roof := building.roof_at(beside)
					if roof != null and posmod(roof.turn, 2) == (1 if at.w == 0 else 0):
						return 0 if roof.turn in [2, 3] else 1
				return 0
			# The boards go outside: away from the floor.
			var here := building.floor_at(cell) != null
			var beyond := building.floor_at(BuildingGrid.cells_beside(at)[1]) != null
			if here != beyond:
				return 1 if here == (at.w == 0) else 0
			return 0
		BuildingPart.Layer.DOOR:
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
				if score > best_score:
					best_score = score
					best = turn
			return best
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


## The beginning of a new building.
func _free_place(part: BuildingPart, aim: Vector3, view: Vector3, turns: int) -> BuildPlan:
	var fresh := BuildPlan.new()
	fresh.placed = PlacedPart.new(part, Vector4i.ZERO, 0)
	var turn := snappedf(atan2(-view.x, -view.z), FREE_TURN) + turns * FREE_TURN
	fresh.frame = Transform3D(Basis(Vector3.UP, turn), Vector3(aim.x, 0.0, aim.z))
	var middle := fresh.placed.transform().origin
	fresh.frame.origin -= fresh.frame.basis * middle
	if part.follows_ground:
		fresh.frame.origin.y = _field.world.height_at(aim.x, aim.z)
		fresh.placed.ends = _ground_at_ends(fresh.frame, Vector4i.ZERO)
	else:
		# On a slope a little higher, so that the next cells uphill fit as well.
		var own := _ground_under(fresh.place()).y
		var around := _ground_under(fresh.place(), 3.0).y
		fresh.frame.origin.y = maxf(own, minf(around, own + MOST_LIFT)) + CLEARANCE + 0.05
	return fresh


func _ground_at_ends(frame: Transform3D, at: Vector4i) -> Vector2:
	var heights := Vector2.ZERO
	for i in 2:
		var end := frame * BuildingGrid.corner(BuildingGrid.ends(at)[i])
		heights[i] = _field.world.height_at(end.x, end.z) - end.y
	return heights


## Lowest and highest ground under a cell, or under as many as `cells` side by side.
func _ground_under(place: Transform3D, cells: float = 1.0) -> Vector2:
	var range_ := Vector2(INF, -INF)
	for i in 7:
		for j in 7:
			var spot := place * (Vector3(i / 6.0 - 0.5, 0.0, j / 6.0 - 0.5) * BuildingGrid.CELL * cells)
			var height := _field.world.height_at(spot.x, spot.z)
			range_ = Vector2(minf(range_.x, height), maxf(range_.y, height))
	return range_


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
	if part.on_ground:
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
	var space := PartShapes.bounds(part)
	var inside := place.affine_inverse()
	if part.layer != BuildingPart.Layer.DOOR:
		for resource in world.solid_resources_near(middle, 5.0):
			var definition := resource.definition
			var width := definition.footprint * resource.scale * 0.8 if definition.collides_as_mesh else definition.collider_radius * resource.scale
			var foot := inside * resource.transform.origin
			if _is_over(space, foot, width) and foot.y < space.end.y and foot.y > space.position.y - (0.3 if part.on_ground else 7.0):
				return "%s is in the way" % definition.display_name
		if _stands_in(space, inside * (body + Vector3.UP * 0.1), 0.24, 1.7) and part.layer != BuildingPart.Layer.FLOOR:
			return "You are standing in the way"
		for station in _stations.near(middle, 3.5):
			if _stands_in(space, inside * (station.global_position + Vector3.UP * 0.05), station.state.definition.collider_radius * 0.8, station.state.definition.collider_height):
				return "%s is in the way" % station.state.definition.display_name
	for other in _field.near(middle, 1.0):
		if other == option.building:
			continue
		for placed in other.parts():
			var gap := inside * (other.frame * placed.transform().origin)
			var limit := BuildingGrid.CELL * (0.98 if not placed.is_on_edge() and not option.placed.is_on_edge() else 0.45)
			if Vector2(gap.x, gap.z).length() < limit and absf(gap.y) < BuildingGrid.STEP:
				return "Another building is in the way"
	return ""


static func _is_over(space: AABB, at: Vector3, width: float) -> bool:
	return at.x > space.position.x - width and at.x < space.end.x + width and at.z > space.position.z - width and at.z < space.end.z + width


static func _stands_in(space: AABB, feet: Vector3, width: float, height: float) -> bool:
	return _is_over(space, feet, width) and feet.y < space.end.y and feet.y + height > space.position.y
