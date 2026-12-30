class_name ResourcePlacer
extends RefCounted
## Decides what grows where. Each spot is drawn from the seed, the definition and
## the spot's own coordinates, so ids stay the same whatever is loaded around it.

const GRID := 4.0

var _sampler: TerrainSampler
var _definitions: Array[ResourceDefinition] = []


func _init(sampler: TerrainSampler, definitions: Array[ResourceDefinition]) -> void:
	_sampler = sampler
	_definitions = definitions.duplicate()
	_definitions.sort_custom(func(a: ResourceDefinition, b: ResourceDefinition) -> bool:
		return a.placement_order < b.placement_order if a.placement_order != b.placement_order \
			else String(a.id) < String(b.id))


## Everything whose base lies inside this area.
func place(area: Rect2) -> Array[PlacedResource]:
	var placed: Array[PlacedResource] = []
	var taken: Dictionary[Vector2i, PackedVector3Array] = {}
	var random := RandomNumberGenerator.new()
	for definition in _definitions:
		var highest := _sampler.highest_chance(definition)
		if highest <= 0.0:
			continue
		var cell := definition.cell_size
		var first := Vector2i((area.position / cell).floor())
		var last := Vector2i((area.end / cell).ceil())
		for cz in range(first.y, last.y):
			for cx in range(first.x, last.x):
				random.seed = hash([_sampler.world_seed, definition.id, cx, cz])
				var x := (cx + random.randf_range(0.08, 0.92)) * cell
				var z := (cz + random.randf_range(0.08, 0.92)) * cell
				if x < area.position.x or x >= area.end.x or z < area.position.y or z >= area.end.y:
					continue
				var chance := random.randf()
				if chance >= highest:
					continue
				var here := _sampler.sample(x, z)
				if chance >= _sampler.resource_chance(definition, x, z, here.x):
					continue
				var spot := _try_spot(definition, x, z, here, random, taken)
				if spot != null:
					spot.id = StringName("%s:%d:%d" % [definition.id, cx, cz])
					placed.append(spot)
	return placed


func _try_spot(definition: ResourceDefinition, x: float, z: float, here: Vector3, random: RandomNumberGenerator, taken: Dictionary[Vector2i, PackedVector3Array]) -> PlacedResource:
	var ground := here.x
	# Beside a river the land counts from its level. What grows below the water needs some there.
	var above_water := ground - (here.y if definition.is_under_water() else here.z)
	if above_water < definition.min_height or above_water > definition.max_above_water \
			or not _sampler.allows_altitude(definition, ground) or not _sampler.is_inside(x, z):
		return null
	if (definition.only_in_the_sea or definition.only_in_fresh_water) and _sampler.is_salt_water(x, z) != definition.only_in_the_sea:
		return null
	var normal := _sampler.normal(x, z)
	if normal.y < definition.min_flatness or (definition.is_tree() and not _stands_firm(x, z, ground)):
		return null
	var spot := PlacedResource.new()
	spot.definition = definition
	spot.scale = random.randf_range(definition.min_scale, definition.max_scale)
	var room := definition.footprint * spot.scale
	if Vector2(x - _sampler.spawn_point.x, z - _sampler.spawn_point.z).length() < room + 2.0 or _is_crowded(x, z, room, taken):
		return null
	var key := Vector2i(floori(x / GRID), floori(z / GRID))
	if not taken.has(key):
		taken[key] = PackedVector3Array()
	taken[key].append(Vector3(x, z, room))
	spot.variant = random.randi_range(0, definition.variants.size() - 1)
	var basis := Basis(Vector3.UP, random.randf_range(0.0, TAU))
	if definition.follows_slope:
		basis = Basis(Quaternion(Vector3.UP, normal)) * basis
	spot.snow = _sampler.cover(x, z, ground).g
	spot.dryness = _sampler.dryness(x, z)
	spot.transform = Transform3D(basis.scaled(Vector3.ONE * spot.scale), Vector3(x, ground, z))
	return spot


## A mountain top is level at its very tip, but no place for a tree.
func _stands_firm(x: float, z: float, ground: float) -> bool:
	const REACH := 4.0
	if _sampler.version == ValleySampler.VERSION:
		return true
	for way: Vector2 in [Vector2(REACH, 0), Vector2(-REACH, 0), Vector2(0, REACH), Vector2(0, -REACH)]:
		if absf(_sampler.height(x + way.x, z + way.y) - ground) > REACH * 0.85:
			return false
	return true


func _is_crowded(x: float, z: float, room: float, taken: Dictionary[Vector2i, PackedVector3Array]) -> bool:
	var key := Vector2i(floori(x / GRID), floori(z / GRID))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for other in taken.get(key + Vector2i(dx, dz), PackedVector3Array()) as PackedVector3Array:
				var reach := room + other.z
				if (other.x - x) * (other.x - x) + (other.y - z) * (other.y - z) < reach * reach:
					return true
	return false
