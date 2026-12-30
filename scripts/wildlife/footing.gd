class_name Footing
extends RefCounted
## Where an animal can set its feet. Animals have no colliders of their own: trees and
## rocks are circles to them, walls are lines, and water and cliffs are edges.

const KEPT_WITHIN := 9.0
const TURNS: PackedFloat32Array = [0.0, 0.4, 0.85, 1.35, 1.9, 2.5]

var world: GameWorld
var buildings: BuildingField
var stations: StationField
## The player as a circle: x and z of the middle, and the radius. Zero while nobody is there.
var person := Vector3.ZERO


## What stands around one animal, looked up now and then instead of at every step.
class Around:
	var centre := Vector3(INF, 0, INF)
	## x and z of the middle, and the radius.
	var rounds: PackedVector3Array = []
	var walls: Array[Building] = []
	var has_water: bool = true
	var water_level: float = 0.0
	## The side it went round the last obstacle, so that it does not dither.
	var side: float = 1.0


func _init(p_world: GameWorld, p_buildings: BuildingField, p_stations: StationField) -> void:
	world = p_world
	buildings = p_buildings
	stations = p_stations


func is_stale(around: Around, at: Vector3) -> bool:
	return Vector2(around.centre.x - at.x, around.centre.z - at.z).length_squared() > (KEPT_WITHIN * 0.45) ** 2


func look_around(around: Around, at: Vector3, kind: SpeciesDefinition) -> void:
	around.centre = at
	around.rounds.clear()
	around.walls = buildings.near(at, KEPT_WITHIN)
	around.has_water = false
	for i in 9:
		var spot := Vector2(at.x, at.z) + (Vector2.from_angle(i * TAU / 8.0) * KEPT_WITHIN * 0.8 if i < 8 else Vector2.ZERO)
		var here := world.sample_at(spot.x, spot.y)
		if here.y > here.x:
			around.has_water = true
			around.water_level = here.y
	if kind.lives_in_water():
		return
	for resource in world.solid_resources_near(at, KEPT_WITHIN):
		var life := resource.definition
		var wide := life.footprint * resource.scale * 0.8 if life.collides_as_mesh else life.collider_radius * resource.scale
		around.rounds.append(Vector3(resource.transform.origin.x, resource.transform.origin.z, wide))
	for station in stations.things_near(at, KEPT_WITHIN):
		if station.definition.stands_in_the_way() and station.definition.catches.is_empty():
			around.rounds.append_array(station.rounds())
	for place in world.places.near(Vector2(at.x, at.z), KEPT_WITHIN + 12.0):
		for round_ in place.rounds():
			if Vector2(round_.x - at.x, round_.y - at.z).length() < KEPT_WITHIN + round_.z:
				around.rounds.append(round_)


## The way closest to the wanted one that leads somewhere, or zero.
func find_way(around: Around, at: Vector3, wanted: Vector2, reach: float, kind: SpeciesDefinition, may_wade: bool = false) -> Vector2:
	for i in TURNS.size():
		for side: float in ([around.side, -around.side] if i > 0 else [1.0]):
			var way := wanted.rotated(TURNS[i] * side)
			if is_free(around, at, way, reach if i < 4 else reach * 0.6, kind, may_wade):
				if i > 0:
					around.side = side
				return way
	return Vector2.ZERO


func is_free(around: Around, at: Vector3, way: Vector2, reach: float, kind: SpeciesDefinition, may_wade: bool = false) -> bool:
	var here := Vector2(at.x, at.z)
	var end := here + way * reach
	for round_ in around.rounds:
		var to := Vector2(round_.x, round_.y) - here
		var along := clampf(to.dot(way), 0.0, reach)
		var gap := round_.z + kind.radius_m + 0.08
		if (to - way * along).length_squared() < gap * gap and to.dot(way) > 0.0:
			return false
	if not around.walls.is_empty() and is_walled(around, at, Vector3(end.x, at.y, end.y), kind):
		return false
	if not world.sampler.is_inside(end.x, end.y):
		return false
	return can_stand(around, end, at.y, reach, kind, may_wade)


func is_walled(around: Around, from: Vector3, to: Vector3, kind: SpeciesDefinition) -> bool:
	for building in around.walls:
		var inside := building.frame.affine_inverse()
		if building.stops(inside * from, inside * to, kind.radius_m, kind.height_m):
			return true
	return false


## Depth and slope at the end of a step.
func can_stand(around: Around, spot: Vector2, from_height: float, reach: float, kind: SpeciesDefinition, may_wade: bool) -> bool:
	var ground := world.height_at(spot.x, spot.y)
	if kind.lives_in_water():
		var needed := 0.55 if kind.medium == SpeciesDefinition.Medium.UNDERWATER else 0.18
		return world.water_level_at(spot.x, spot.y) - ground > needed
	if around.has_water and ground < around.water_level + 1.0:
		var depth := world.water_level_at(spot.x, spot.y) - ground
		if depth > 0.0 and world.ice.carries(spot.x, spot.y, kind.weight_kg()):
			ground = around.water_level + Ice.TOP
		elif depth > kind.height_m * (0.62 if may_wade else 0.22):
			return false
	return absf(ground - from_height) < reach * 0.95 + 0.25


## Pushes a body out of whatever it has come to stand in.
func push_out(around: Around, at: Vector3, kind: SpeciesDefinition) -> Vector3:
	for round_ in around.rounds:
		at = _pushed(at, round_, kind.radius_m)
	return _pushed(at, person, maxf(kind.radius_m, kind.length_m * 0.4)) if person.z > 0.0 and not kind.lives_in_water() else at


static func _pushed(at: Vector3, round_: Vector3, radius: float) -> Vector3:
	var away := Vector2(at.x - round_.x, at.z - round_.y)
	var gap := round_.z + radius
	if away.length_squared() < gap * gap:
		away = (away.normalized() if away.length() > 0.001 else Vector2.RIGHT) * gap
		at.x = round_.x + away.x
		at.z = round_.y + away.y
	return at
