class_name Levelling
extends RefCounted
## What a stroke of the spade does: which points around a spot move, how far, and what they
## will come to in the end. Knows what has to stay where it is.

## Points this close to the middle of a stroke move.
const REACH := 2.3
## The most one stroke does.
const PER_STROKE := 0.35
## Nobody can walk up a bank that is steeper: rise for every metre.
const STEEPEST := 0.85
## Dug ground stays this far above the water, and this far below a platform.
const OVER_WATER := 0.3
const UNDER_DECK := 0.1
## How far the ground may lie below the foot of stairs that reach it.
const LAST_STEP := 0.35
## Points further than this do not hold a bank back.
const HELD_WITHIN := 3
const DONE := 0.015

## Heights after this stroke, and after enough of them.
var points: Dictionary[Vector2i, float] = {}
var goals: Dictionary[Vector2i, float] = {}
## How it is now, for the same points.
var now: Dictionary[Vector2i, float] = {}
var centre := Vector2i.ZERO
var level: float = 0.0
## Why nothing can be done here, or nothing.
var problem: String = ""

var _world: GameWorld
var _buildings: BuildingField
## Circles that must not move: a middle, a radius and what is there.
var _kept: Array[Array] = []
var _heights: Dictionary[Vector2i, float] = {}
## The lowest and highest that what stands there allows, for every point that may move.
var _limits: Dictionary[Vector2i, Vector2] = {}


static func plan(world: GameWorld, buildings: BuildingField, stations: StationField, at: Vector3, to_level: float) -> Levelling:
	var plan_ := Levelling.new()
	plan_._world = world
	plan_._buildings = buildings
	plan_.centre = Vector2i(roundi(at.x), roundi(at.z))
	plan_.level = to_level
	plan_._gather(at, stations)
	plan_._work_out()
	return plan_


## The furthest any point still has to go.
func left() -> float:
	var most := 0.0
	for point in goals:
		most = maxf(most, absf(goals[point] - now[point]))
	return most


## Cubic metres that are cut away (x) and filled up (y) by one stroke.
func moved() -> Vector2:
	var sum := Vector2.ZERO
	for point in points:
		var change := points[point] - now[point]
		if change < 0.0:
			sum.x -= change
		else:
			sum.y += change
	return sum


func _gather(at: Vector3, stations: StationField) -> void:
	for thing in _world.solid_resources_near(at, REACH + 4.0):
		var definition := thing.definition
		var wide := definition.footprint * thing.scale * 0.7 if definition.collides_as_mesh else definition.collider_radius * thing.scale + 0.45
		_kept.append([Vector2(thing.transform.origin.x, thing.transform.origin.z), wide, definition.display_name])
	for station in stations.things_near(at, REACH + 3.0):
		var definition := station.definition
		if not definition.hangs_on_wall:
			_kept.append([Vector2(station.global_position.x, station.global_position.z), definition.collider_radius + 0.7, definition.display_name])
	for building in _buildings.near(at, REACH + 1.5):
		for bridge in building.bridges():
			var far := building.frame * (BuildingGrid.edge_centre(bridge.at) + bridge.span)
			if absf(far.y - _world.height_at(far.x, far.z)) < 0.5:
				_kept.append([Vector2(far.x, far.z), 1.2, bridge.part.display_name])


func _work_out() -> void:
	var reasons: Dictionary[Vector2i, String] = {}
	var wide := ceili(REACH)
	for dz in range(-wide, wide + 1):
		for dx in range(-wide, wide + 1):
			if Vector2(dx, dz).length() > REACH:
				continue
			var point := centre + Vector2i(dx, dz)
			var bounds := Vector2(-INF, INF)
			var reason := _reason_to_keep(point)
			if reason.is_empty():
				bounds = _bounds(point)
				if bounds.x > bounds.y:
					reason = "Something built is in the way"
			if reason.is_empty():
				_limits[point] = bounds
				goals[point] = clampf(level, bounds.x, bounds.y)
				now[point] = _height(point)
			else:
				reasons[point] = reason
	var wished := goals.duplicate()
	for point: Vector2i in wished:
		goals[point] = _held_back(point, wished)
		if absf(goals[point] - now[point]) < DONE:
			goals[point] = now[point]
		else:
			points[point] = now[point] + clampf(goals[point] - now[point], -PER_STROKE, PER_STROKE)
	if points.is_empty():
		problem = reasons.get(centre, "This ground is level already" if absf(_height(centre) - level) < 0.1 else (reasons.values()[0] if not reasons.is_empty() else "The banks would be too steep. Work from further out"))


## Ground around that stays where it is, or may not go all the way, keeps a bank from getting
## too steep. What stands on the point itself comes first.
func _held_back(point: Vector2i, wished: Dictionary[Vector2i, float]) -> float:
	var here := now[point]
	var low := _limits[point].x
	var high := _limits[point].y
	for dz in range(-HELD_WITHIN, HELD_WITHIN + 1):
		for dx in range(-HELD_WITHIN, HELD_WITHIN + 1):
			var other := point + Vector2i(dx, dz)
			if wished.has(other) and is_equal_approx(wished[other], level):
				continue
			var gap := Vector2(dx, dz).length() * STEEPEST
			var there: float = wished[other] if wished.has(other) else _height(other)
			low = maxf(low, there - gap)
			high = minf(high, there + gap)
	if low > high:
		return here
	var goal := clampf(goals[point], low, high)
	# Never away from where it should go.
	return goal if (goal - here) * (level - here) > 0.0 else here


func _height(point: Vector2i) -> float:
	if not _heights.has(point):
		var dug := _world.earth.height_of(point)
		_heights[point] = dug if not is_nan(dug) else _world.height_at(point.x, point.y)
	return _heights[point]


## Why a point may not move at all, or nothing.
func _reason_to_keep(point: Vector2i) -> String:
	var at := Vector2(point)
	var here := _height(point)
	if not _world.sampler.is_inside(at.x, at.y):
		return "Nothing can be dug here"
	if _world.water_level_at(at.x, at.y) > here - OVER_WATER:
		return "The ground is too wet"
	for circle in _kept:
		if (circle[0] as Vector2).distance_to(at) < circle[1]:
			return "%s is in the way" % circle[2]
	var taken := _world.places.taken_by(at, 1.0)
	if taken != null:
		return "%s is in the way" % taken.definition.display_name
	for deep: float in [0.5, 2.0, 4.0, 6.0, 9.0, 12.0]:
		if _world.places.cave_at(Vector3(at.x, here - deep, at.y)) != null:
			return "There is a cave below"
	return ""


## The lowest and highest a point may get.
func _bounds(point: Vector2i) -> Vector2:
	var at := Vector3(point.x, 0.0, point.y)
	var natural := _world.sampler.height(at.x, at.z)
	var bounds := Vector2(maxf(natural - Earthwork.MOST, _world.water_level_at(at.x, at.z) + OVER_WATER), natural + Earthwork.MOST)
	for building in _buildings.near(at, 1.0):
		var local := building.frame.affine_inverse() * at
		for placed in building.parts():
			var part := placed.part
			if part.follows_ground:
				var ends := BuildingGrid.ends(placed.at)
				var from := BuildingGrid.corner(ends[0])
				var to := BuildingGrid.corner(ends[1])
				if Geometry2D.get_closest_point_to_segment(Vector2(local.x, local.z), Vector2(from.x, from.z), Vector2(to.x, to.z)).distance_to(Vector2(local.x, local.z)) < 0.8:
					return Vector2(1.0, -1.0)
			elif part.layer == BuildingPart.Layer.FLOOR and part.on_ground and not part.over_water:
				var middle := BuildingGrid.cell_centre(placed.cell())
				if maxf(absf(local.x - middle.x), absf(local.z - middle.z)) > BuildingGrid.CELL * 0.5 + 0.2:
					continue
				var deck := building.frame.origin.y + middle.y
				if not part.on_posts:
					return Vector2(1.0, -1.0)
				bounds = Vector2(maxf(bounds.x, deck - BuildPlanner.LONG_POSTS), minf(bounds.y, deck - UNDER_DECK))
			elif part.layer == BuildingPart.Layer.STAIRS:
				var middle := BuildingGrid.cell_centre(placed.cell())
				if maxf(absf(local.x - middle.x), absf(local.z - middle.z)) > BuildingGrid.CELL * 0.5 + 0.2:
					continue
				# The lowest step stays one step above the ground, and is never covered.
				var foot := building.frame.origin.y + middle.y
				var here := _height(point)
				if here > foot - LAST_STEP:
					bounds.x = maxf(bounds.x, minf(foot - LAST_STEP, here))
				bounds.y = minf(bounds.y, maxf(foot + UNDER_DECK, here))
	return bounds
