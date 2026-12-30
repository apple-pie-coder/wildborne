class_name BridgePlanner
extends RefCounted
## Lays a bridge from the edge of the floor one stands on to what one looks at: the edge of
## another floor, however that is turned, or the ground on the other side.

const SHORTEST := 1.4
const LONGEST := 9.6
## Rise for each metre along the ground.
const STEEPEST := 0.5
## How far it may turn away from straight ahead of an edge.
const MOST_SKEW := deg_to_rad(38.0)
## How far the player may be from the edge it begins at.
const START_WITHIN := 3.4
## An edge that is no further from the look than this is what is meant.
const SNAP := 1.4
const DEEPEST_END := 0.25
## Room for whoever walks on it.
const HEADROOM := 1.75

var _field: BuildingField


func _init(field: BuildingField) -> void:
	_field = field


## Whether a span could ever have been built.
static func is_possible(span: Vector3) -> bool:
	var long := Vector2(span.x, span.z).length()
	return span.is_finite() and long > SHORTEST * 0.9 and long < LONGEST * 1.05 and absf(span.y) < long * STEEPEST * 1.1


func plan(part: BuildingPart, eye: Vector3, view: Vector3, body: Vector3) -> BuildPlan:
	var option := BuildPlan.new()
	var start := _start(view, body)
	if start.is_empty():
		var ahead := (view * Vector3(1, 0, 1)).normalized()
		option.placed = PlacedPart.new(part, Vector4i.ZERO)
		option.placed.span = Vector3(0.0, 0.0, -3.6)
		option.frame = Transform3D(Basis(Vector3.UP, atan2(-ahead.x, -ahead.z)), body + ahead * 0.8 + Vector3.UP * 0.1)
		option.frame.origin -= option.frame.basis * BuildingGrid.edge_centre(Vector4i.ZERO)
		option.problem = "Stand on a floor, a platform or a jetty and look across"
		return option
	var building: Building = start["building"]
	var from: Vector3 = start["at"]
	var out: Vector3 = start["out"]
	option.building = building
	option.placed = PlacedPart.new(part, start["edge"], start["turn"])
	var end := _end(eye, view, from, out)
	var far: Vector3 = end["at"]
	var way := (far - from) * Vector3(1, 0, 1)
	var long := way.length()
	if long < 0.05:
		way = out
	way = way.normalized()
	# A preview that is too long or too steep still shows where it would go.
	var shown := clampf(long, SHORTEST, LONGEST)
	var rise := clampf(far.y - from.y, -shown * STEEPEST, shown * STEEPEST)
	var to := from + way * shown + Vector3.UP * rise
	option.placed.span = building.frame.basis.inverse() * (to - from)
	option.placed.ends = Vector2(_lap(out.angle_to(way), rise / shown), _lap((end["out"] as Vector3).angle_to(-way), rise / shown) if end.has("out") else 0.2)
	option.problem = _problem(option, end, out, way, long, far.y - from.y)
	return option


## Boards reach so far over an edge that no gap stays open at a slant.
static func _lap(skew: float, slope: float) -> float:
	return 0.1 + PlacedPart.BRIDGE_WIDTH * 0.5 * sin(minf(skew, MOST_SKEW)) * (1.0 - absf(slope))


## Free edges of floors, in the world: the middle, the way out, the edge and its side.
func _edges(building: Building) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for placed in building.parts():
		if placed.part.layer != BuildingPart.Layer.FLOOR:
			continue
		for way in 4:
			if building.floor_at(BuildingGrid.ahead(placed.cell(), way)) != null:
				continue
			var edge := BuildingGrid.edge(placed.cell(), way)
			var out := BuildingGrid.DIRECTIONS[way]
			found.append({"building": building, "edge": edge, "turn": 0 if way in [0, 1] else 1,
				"at": building.frame * BuildingGrid.edge_centre(edge), "out": building.frame.basis * Vector3(out.x, 0.0, out.y)})
	return found


## The edge right in front of the player.
func _start(view: Vector3, body: Vector3) -> Dictionary:
	var ahead := (view * Vector3(1, 0, 1)).normalized()
	var best := {}
	var best_score := INF
	for building in _field.near(body, START_WITHIN):
		for edge in _edges(building):
			var at: Vector3 = edge["at"]
			var gap := Vector2(at.x - body.x, at.z - body.z).length()
			var facing := (edge["out"] as Vector3).dot(ahead)
			if gap > START_WITHIN or facing < 0.4 or absf(at.y - body.y) > 0.9:
				continue
			var score := gap + (1.0 - facing) * 4.0
			if score < best_score:
				best_score = score
				best = edge
	return best


## Where it leads: "at", with "out" when that is the edge of a floor, or a "problem".
func _end(eye: Vector3, view: Vector3, from: Vector3, out: Vector3) -> Dictionary:
	var to := eye + view * 18.0
	var hit := _field.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, to, GameLayers.SOLID))
	var seen: Vector3 = hit["position"] if not hit.is_empty() else to
	var best := {}
	var best_gap := SNAP
	for building in _field.near(from, LONGEST + 1.0):
		for edge in _edges(building):
			var at: Vector3 = edge["at"]
			var way := (at - from) * Vector3(1, 0, 1)
			if way.length() < SHORTEST or way.length() > LONGEST or out.angle_to(way) > MOST_SKEW or (edge["out"] as Vector3).angle_to(-way) > MOST_SKEW:
				continue
			var near := Geometry3D.get_closest_point_to_segment(at, eye, seen)
			var gap := near.distance_to(at)
			if gap < best_gap:
				best_gap = gap
				best = edge
	if not best.is_empty():
		return best
	if hit.is_empty():
		return {"at": from + (view * Vector3(1, 0, 1)).normalized() * LONGEST, "problem": "Look at the ground or a floor on the other side"}
	var ground := _field.world.height_at(seen.x, seen.z)
	var end := {"at": Vector3(seen.x, ground + 0.02, seen.z)}
	if _field.world.water_depth(seen.x, seen.z) > DEEPEST_END:
		end["problem"] = "Look at dry ground or a floor on the other side"
	return end


func _problem(option: BuildPlan, end: Dictionary, out: Vector3, way: Vector3, long: float, rise: float) -> String:
	var inside := option.building.problem_with(option.placed)
	if not inside.is_empty():
		return inside
	if end.has("problem"):
		return end["problem"]
	if long > LONGEST:
		return "That is too far. A bridge reaches %d m" % roundi(LONGEST)
	if long < SHORTEST:
		return "That is too close for a bridge"
	if out.angle_to(way) > MOST_SKEW:
		return "Look more straight ahead from this edge"
	if absf(rise) > long * STEEPEST:
		return "That is too steep for a bridge"
	return _in_the_way(option, end.has("out"))


## What stands between the two ends.
func _in_the_way(option: BuildPlan, to_floor: bool) -> String:
	var world := _field.world
	var place := option.place()
	var long := place.basis.z.length()
	for i in ceili(long / 0.6) + 1:
		var along := minf(i * 0.6 / long, 1.0)
		var left := (1.0 - along) * long
		for side: float in [-0.5, 0.0, 0.5]:
			var spot := place * Vector3(side * PlacedPart.BRIDGE_WIDTH * 0.9, 0.0, 0.5 - along)
			if world.is_underground(spot):
				return "Not inside a cave"
			var over := world.height_at(spot.x, spot.z) - spot.y
			# It may run out on the ground, but not go through a hill.
			if over > (0.0 if to_floor or left > 1.6 else 0.3) and along * long > option.placed.ends.x + 0.2:
				return "The ground is too high in between"
	for at: Vector3 in [place.origin, place * Vector3(0.0, 0.0, -0.5)]:
		var taken := world.places.taken_by(Vector2(at.x, at.z), 1.4)
		if taken != null:
			return "%s is in the way" % taken.definition.display_name
	var room := BoxShape3D.new()
	room.size = Vector3(PlacedPart.BRIDGE_WIDTH * 0.8, HEADROOM - 0.3, maxf(long - option.placed.ends.x - option.placed.ends.y - 0.3, 0.4))
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = room
	query.collision_mask = GameLayers.SCENERY
	query.transform = Transform3D(Basis.looking_at(-place.basis.z.normalized()), place.origin + Vector3.UP * (0.3 + room.size.y * 0.5))
	for hit in _field.get_world_3d().direct_space_state.intersect_shape(query, 4):
		var station := hit["collider"] as Station
		if station != null:
			return "%s is in the way" % station.state.definition.display_name
		return "Something solid is in the way"
	return ""
