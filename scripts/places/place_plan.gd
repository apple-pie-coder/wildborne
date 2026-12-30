class_name PlacePlan
extends RefCounted
## Where every place of an island lies. Like the land it follows from the seed alone, so it is
## never saved, and it changes nothing about the land. Safe to make on a worker thread.

## One spot is tried in every square this wide.
const SQUARE := 76.0
## Two places are at least this far apart, whatever they are.
const APART := 150.0
const START_FREE := 45.0
const REACH := 5.0
## Hillsides a cave can open in.
const STEEPNESS := Vector2(0.24, 0.56)
## Ground over the roof of a cave.
const OVER_ROOF := 0.8
## Caves stay this much above any water around.
const DRY := 0.8
const LOOK_UP := 64.0
## How deep a ship lies: under every raft, and in reach of one breath.
const SUNK := Vector2(6.4, 8.8)
## Spots tried for one that lies at the bottom of the sea or on another island.
const TRIES := 1400

class Spot:
	extends RefCounted
	var at: Vector2
	var height: float
	var above: float
	## Points uphill, as steep as the ground.
	var slope: Vector2

var definitions: Array[PlaceDefinition] = []
var places: Array[Place] = []

var _sampler: TerrainSampler
var _seed: int
var _by_square: Dictionary[Vector2i, Array] = {}
var _ways: WayFinder


static func load_definitions() -> Array[PlaceDefinition]:
	var found: Array[PlaceDefinition] = []
	for file in ResourceLoader.list_directory(PlaceDefinition.FOLDER):
		if file.ends_with(".tres"):
			found.append(load(PlaceDefinition.FOLDER.path_join(file)) as PlaceDefinition)
	found.sort_custom(func(a: PlaceDefinition, b: PlaceDefinition) -> bool: return a.order < b.order or (a.order == b.order and String(a.id) < String(b.id)))
	return found


## The old valley is too small and too full for places.
func _init(sampler: TerrainSampler, p_definitions: Array[PlaceDefinition]) -> void:
	definitions = p_definitions
	_sampler = sampler
	_seed = sampler.world_seed
	if not sampler is IslandSampler or definitions.is_empty():
		return
	_ways = WayFinder.new(sampler)
	var spots := _find_spots()
	for definition in definitions:
		match definition.siting:
			PlaceDefinition.Siting.SEA_BED:
				_sink(definition)
			PlaceDefinition.Siting.ISLET:
				_strand(definition)
			_:
				_spread(definition, spots)
	_ways = null
	for place in places:
		_remember(place)


## Leaves out places that would be in the way of something. They stay left out.
func close(ids: Array) -> void:
	places = places.filter(func(place: Place) -> bool: return not ids.has(String(place.id)))
	_by_square.clear()
	for place in places:
		_remember(place)


func find(id: StringName) -> Place:
	for place in places:
		if place.id == id:
			return place
	return null


func near(at: Vector2, reach: float) -> Array[Place]:
	return places.filter(func(place: Place) -> bool: return place.at().distance_squared_to(at) < reach * reach)


## The cave a point is in, or null.
func cave_at(point: Vector3) -> Place:
	for place: Place in _by_square.get(Vector2i(floori(point.x / LOOK_UP), floori(point.z / LOOK_UP)), []):
		if place.holds(point):
			return place
	return null


## The place that stands on this spot, or null. Of a cave only the rocks around its mouth
## count and what lies under the open sky; one can walk and build over the rest of it.
func taken_by(at: Vector2, spare: float = 0.0) -> Place:
	for place in near(at, 16.0):
		if place.definition.cave == null:
			if place.at().distance_to(at) < place.definition.clearing + spare:
				return place
			continue
		var local := place.to_local * Vector3(at.x, place.frame.origin.y, at.y)
		if absf(local.x) < 5.0 + spare and local.z < 4.0 + spare and local.z > -9.0 - spare:
			return place
	return null


## A cave whose mouth opens in this area, or null.
func mouth_in(area: Rect2) -> Place:
	for place in near(area.get_center(), area.size.length()):
		if place.definition.cave != null:
			for ahead: float in [2.0, -3.0, -CaveShape.OUTCROP]:
				var point := place.frame * Vector3(0.0, 0.0, ahead)
				if area.grow(3.0).has_point(Vector2(point.x, point.z)):
					return place
	return null


func _remember(place: Place) -> void:
	if place.definition.cave == null:
		return
	var middle := place.at()
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var square := Vector2i(floori(middle.x / LOOK_UP) + dx, floori(middle.y / LOOK_UP) + dz)
			_by_square.get_or_add(square, []).append(place)


## Dry spots all over the main island, with their slope.
func _find_spots() -> Array[Spot]:
	var found: Array[Spot] = []
	var random := RandomNumberGenerator.new()
	random.seed = hash([_seed, "places"])
	var island := (_sampler as IslandSampler).plan.mainland(Vector2(_sampler.spawn_point.x, _sampler.spawn_point.z))
	var side := int(_sampler.half_size * 2.0 / SQUARE)
	for row in side:
		for column in side:
			var at := Vector2(column + random.randf_range(0.1, 0.9), row + random.randf_range(0.1, 0.9)) * SQUARE - Vector2.ONE * _sampler.half_size
			var node := IslandPlan.nearest_node(at)
			if node < 0 or island[node] == 0 or not _sampler.is_inside(at.x, at.y):
				continue
			var here := _sampler.sample(at.x, at.y)
			if here.x < here.y + 0.35:
				continue
			var spot := Spot.new()
			spot.at = at
			spot.height = here.x
			spot.above = here.x - here.y
			spot.slope = Vector2(
				_sampler.height(at.x + REACH, at.y) - _sampler.height(at.x - REACH, at.y),
				_sampler.height(at.x, at.y + REACH) - _sampler.height(at.x, at.y - REACH)) / (REACH * 2.0)
			found.append(spot)
	return found


func _spread(definition: PlaceDefinition, spots: Array[Spot]) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash([_seed, definition.id])
	var chosen: Array[Spot] = spots.filter(_may_suit.bind(definition))
	for i in range(chosen.size() - 1, 0, -1):
		var other := random.randi_range(0, i)
		var kept := chosen[i]
		chosen[i] = chosen[other]
		chosen[other] = kept
	var start := Vector2(_sampler.spawn_point.x, _sampler.spawn_point.z)
	var own: Array[Vector2] = []
	if definition.first_within.y > 0.0:
		# The nearest that fits, if there is none in the ring.
		var ring := chosen.filter(func(spot: Spot) -> bool: return spot.at.distance_to(start) > definition.first_within.x)
		var beyond := func(spot: Spot) -> float: return maxf(spot.at.distance_to(start) - definition.first_within.y, 0.0)
		ring.sort_custom(func(a: Spot, b: Spot) -> bool: return beyond.call(a) < beyond.call(b))
		for spot: Spot in ring:
			if _try(definition, spot, own, random):
				break
	for spot in chosen:
		if own.size() >= definition.count:
			break
		_try(definition, spot, own, random)


## Down in the sea around the island. Nobody has to walk there.
func _sink(definition: PlaceDefinition) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash([_seed, definition.id])
	var start := Vector2(_sampler.spawn_point.x, _sampler.spawn_point.z)
	var own: Array[Vector2] = []
	for i in TRIES:
		if own.size() >= definition.count:
			return
		# From far out towards the shore, until the ground is as deep as it should be. The first
		# one lies off the coast that is closest to where a new game starts.
		var way := Vector2.from_angle(random.randf() * TAU)
		if own.is_empty() and i < 200:
			way = start.normalized().rotated((random.randf() - 0.5) * (0.3 + i * 0.015))
		var out := _sampler.half_size * 1.3
		var at := Vector2.INF
		while out > 600.0:
			out -= 12.0
			var there := way * out
			if maxf(absf(there.x), absf(there.y)) > _sampler.half_size - 160.0:
				continue
			var here := _sampler.sample(there.x, there.y)
			if here.y - here.x < SUNK.x:
				break
			if here.y - here.x < SUNK.y:
				at = there
				break
		if at == Vector2.INF or not _has_room(definition, at, own):
			continue
		var frame: Variant = _on_sea_bed(definition, at, random)
		if frame is Transform3D:
			places.append(Place.new(StringName("%s:%d" % [definition.id, own.size()]), definition, frame))
			own.append(at)


func _on_sea_bed(definition: PlaceDefinition, at: Vector2, random: RandomNumberGenerator) -> Variant:
	var middle := _sampler.sample(at.x, at.y)
	if not _sampler.is_salt_water(at.x, at.y):
		return null
	for i in 12:
		var out := Vector2.from_angle(i * TAU / 6.0 + (0.5 if i >= 6 else 0.0)) * definition.radius * (1.0 if i < 6 else 0.55)
		var here := _sampler.sample(at.x + out.x, at.y + out.y)
		if absf(here.x - middle.x) > definition.max_fall or here.y - here.x < SUNK.x - 0.7:
			return null
	return Transform3D(Basis(Vector3.UP, random.randf() * TAU), Vector3(at.x, middle.x, at.y))


## On the largest island off the coast, low enough to be found from its beach.
func _strand(definition: PlaceDefinition) -> void:
	var islets := (_sampler as IslandSampler).plan.islets
	if islets.is_empty():
		return
	var random := RandomNumberGenerator.new()
	random.seed = hash([_seed, definition.id])
	var own: Array[Vector2] = []
	for i in TRIES:
		if own.size() >= definition.count:
			return
		var at := Vector2(islets[0].x, islets[0].y) + Vector2.from_angle(random.randf() * TAU) * sqrt(random.randf()) * islets[0].z
		var here := _sampler.sample(at.x, at.y)
		if here.x - here.y < 1.6 or here.x - here.y > 14.0 or not _has_room(definition, at, own):
			continue
		var frame: Variant = _on_level(definition, at, random)
		if frame is Transform3D:
			places.append(Place.new(StringName("%s:%d" % [definition.id, own.size()]), definition, frame))
			own.append(at)


func _may_suit(spot: Spot, definition: PlaceDefinition) -> bool:
	var steep := spot.slope.length()
	match definition.siting:
		PlaceDefinition.Siting.HILLSIDE:
			return steep > STEEPNESS.x and steep < STEEPNESS.y and spot.above > 1.5 - definition.cave.lowest()
		PlaceDefinition.Siting.COAST:
			return spot.height < 9.0 and spot.height > 0.6 and steep > 0.02
		PlaceDefinition.Siting.SUMMIT:
			return steep < 0.35 and spot.above > 14.0
	return steep < definition.max_fall / definition.radius and spot.above > 1.2


func _try(definition: PlaceDefinition, spot: Spot, own: Array[Vector2], random: RandomNumberGenerator) -> bool:
	if not _has_room(definition, spot.at, own):
		return false
	var frame: Variant = null
	match definition.siting:
		PlaceDefinition.Siting.HILLSIDE:
			frame = _into_hill(definition, spot)
		PlaceDefinition.Siting.COAST:
			frame = _on_shore(definition, spot)
		PlaceDefinition.Siting.SUMMIT:
			frame = _on_top(definition, spot, random)
		_:
			frame = _on_level(definition, spot.at, random)
	if not frame is Transform3D:
		return false
	# Summits and beaches lie a little away from the spot that led there.
	var at := Vector2((frame as Transform3D).origin.x, (frame as Transform3D).origin.z)
	if not _has_room(definition, at, own):
		return false
	if not definition.biomes.is_empty():
		var biome := _sampler.biome_at(at.x, at.y)
		if biome == null or not definition.biomes.has(biome.id):
			return false
	var before := (frame as Transform3D) * Vector3(0.0, 0.0, 5.0 if definition.cave != null else 0.0)
	if not _ways.leads_to(Vector2(before.x, before.z)):
		return false
	places.append(Place.new(StringName("%s:%d" % [definition.id, own.size()]), definition, frame))
	own.append(at)
	return true


func _has_room(definition: PlaceDefinition, at: Vector2, own: Array[Vector2]) -> bool:
	if own.any(func(other: Vector2) -> bool: return other.distance_to(at) < definition.spacing):
		return false
	if at.distance_to(Vector2(_sampler.spawn_point.x, _sampler.spawn_point.z)) < START_FREE + definition.radius:
		return false
	return not places.any(func(place: Place) -> bool: return place.at().distance_to(at) < APART)


func _on_level(definition: PlaceDefinition, at: Vector2, random: RandomNumberGenerator) -> Variant:
	var middle := _sampler.sample(at.x, at.y)
	for i in 12:
		var out := Vector2.from_angle(i * TAU / 6.0 + (0.5 if i >= 6 else 0.0)) * definition.radius * (1.0 if i < 6 else 0.55)
		var here := _sampler.sample(at.x + out.x, at.y + out.y)
		if absf(here.x - middle.x) > definition.max_fall * (1.0 if i < 6 else 0.7) or here.x < here.y + 0.4:
			return null
	return Transform3D(Basis(Vector3.UP, random.randf() * TAU), Vector3(at.x, middle.x, at.y))


## The highest point around, if one looks far from there.
func _on_top(definition: PlaceDefinition, spot: Spot, random: RandomNumberGenerator) -> Variant:
	var at := spot.at
	var height := spot.height
	for step in 14:
		var best := at
		for i in 8:
			var there := at + Vector2.from_angle(i * TAU / 8.0) * 7.0
			var up := _sampler.height(there.x, there.y)
			if up > height:
				height = up
				best = there
		if best == at:
			break
		at = best
	var lower := 0
	for i in 8:
		var there := at + Vector2.from_angle(i * TAU / 8.0) * 70.0
		if _sampler.height(there.x, there.y) < height - 5.0:
			lower += 1
	return _on_level(definition, at, random) if lower >= 5 else null


## Down to the beach, looking out to sea.
func _on_shore(definition: PlaceDefinition, spot: Spot) -> Variant:
	var down := -spot.slope.normalized()
	var at := spot.at
	for step in 30:
		var here := _sampler.sample(at.x, at.y)
		if here.x < 0.75:
			break
		at += down * 4.0
	var beach := _sampler.sample(at.x, at.y)
	var out := at + down * 40.0
	if beach.x < 0.15 or beach.x > 1.0 or not _sampler.is_salt_water(at.x, at.y) or _sampler.height(out.x, out.y) > -0.8 or not _sampler.is_inside(out.x, out.y):
		return null
	var across := Vector2(-down.y, down.x) * definition.radius
	for side: float in [-1.0, 1.0]:
		var end := _sampler.sample(at.x + across.x * side, at.y + across.y * side)
		if end.x > beach.x + definition.max_fall or end.x < beach.x - definition.max_fall:
			return null
	return Transform3D(Basis(Vector3.UP, atan2(-down.x, -down.y)), Vector3(at.x, beach.x, at.y))


## Into the slope, with firm ground before the mouth and enough of it over the roof.
func _into_hill(definition: PlaceDefinition, spot: Spot) -> Variant:
	var cave := definition.cave
	var uphill := spot.slope.normalized()
	var frame := Transform3D(Basis(Vector3.UP, atan2(-uphill.x, -uphill.y)), Vector3(spot.at.x, 0.0, spot.at.y))
	var threshold := frame * Vector3(0.0, 0.0, CaveShape.THRESHOLD)
	frame.origin.y = _sampler.height(threshold.x, threshold.z)
	# The rocks around the mouth have to sit in the slope, and one has to get there.
	for check: Vector4 in [Vector4(-4.0, -3.0, -0.6, 4.2), Vector4(4.0, -3.0, -0.6, 4.2), Vector4(-2.2, 1.7, -0.7, 1.0), Vector4(2.2, 1.7, -0.7, 1.0), Vector4(0.0, 5.0, -2.4, 0.5), Vector4(0.0, 10.0, -6.0, 0.8), Vector4(0.0, -3.5, 0.6, 3.4)]:
		var at := frame * Vector3(check.x, 0.0, check.y)
		var rise := _sampler.height(at.x, at.z) - frame.origin.y
		if rise < check.z or rise > check.w:
			return null
	for ahead: float in [2.0, 5.0, 10.0]:
		var at := frame * Vector3(0.0, 0.0, ahead)
		var here := _sampler.sample(at.x, at.z)
		if here.x < here.y + 0.15:
			return null
	var driest := frame.origin.y + cave.lowest() - DRY
	@warning_ignore("integer_division")
	var rows := cave.floors.size() / cave.columns
	for row in range(0, rows, 4):
		for column in range(0, cave.columns, 4):
			var i := row * cave.columns + column
			var local := Vector2(cave.corner.x + column * cave.step, cave.corner.y + row * cave.step)
			var is_deep := local.y < -CaveShape.OUTCROP
			if cave.floors[i] >= cave.roofs[i] or not is_deep:
				continue
			var at := frame * Vector3(local.x, 0.0, local.y)
			var here := _sampler.sample(at.x, at.z)
			if here.x < frame.origin.y + cave.roofs[i] + OVER_ROOF or here.y > driest:
				return null
	return frame
