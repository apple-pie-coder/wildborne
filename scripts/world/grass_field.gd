class_name GrassField
extends Node3D
## Grass around the camera only. A fixed pool of tiles is moved along and
## replanted, always the same way for the same place.

const TILE := 12.0
const TILES_PER_FRAME := 1
const TUFTS_PER_TILE := 300.0
const FLOATS_PER_TUFT := 12

@export var tufts: Array[VisualSource] = []

var world: GameWorld
var density: float = 1.0
var tile_radius: int = 4

var _tiles: Dictionary[Vector2i, MultiMeshInstance3D] = {}
var _pool: Array[MultiMeshInstance3D] = []
var _planted_around := Vector2i.MAX


func configure(p_density: float, p_radius: int) -> void:
	density = p_density
	tile_radius = p_radius
	for tile: MultiMeshInstance3D in _tiles.values() + _pool:
		tile.queue_free()
	_tiles.clear()
	_pool.clear()
	_planted_around = Vector2i.MAX


func update_around(at: Vector3, everything: bool = false) -> void:
	if world == null or density <= 0.0:
		return
	var centre := Vector2i(floori(at.x / TILE), floori(at.z / TILE))
	if centre == _planted_around:
		return
	for coordinates: Vector2i in _tiles.keys():
		if (coordinates - centre).length() > tile_radius + 0.9:
			_release(_tiles[coordinates])
			_tiles.erase(coordinates)
	var planted := 0
	for ring in tile_radius + 1:
		for dz in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dz)) != ring or Vector2(dx, dz).length() > tile_radius + 0.4:
					continue
				var coordinates := centre + Vector2i(dx, dz)
				if _tiles.has(coordinates):
					continue
				_tiles[coordinates] = _plant(coordinates)
				planted += 1
				if planted >= TILES_PER_FRAME and not everything:
					return
	_planted_around = centre


func _plant(coordinates: Vector2i) -> MultiMeshInstance3D:
	var tile: MultiMeshInstance3D = _pool.pop_back() if not _pool.is_empty() else _new_tile()
	var random := RandomNumberGenerator.new()
	random.seed = hash([world.sampler.world_seed, "grass", coordinates])
	var source := tufts[random.randi_range(0, tufts.size() - 1)]
	var origin := Vector3(coordinates.x * TILE, 0.0, coordinates.y * TILE)
	var buffer := PackedFloat32Array()
	buffer.resize(tile.multimesh.instance_count * FLOATS_PER_TUFT)
	var count := 0
	var lowest := INF
	var highest := -INF
	for i in tile.multimesh.instance_count:
		var x := origin.x + random.randf() * TILE
		var z := origin.z + random.randf() * TILE
		var ground := world.height_at(x, z)
		var luck := random.randf()
		var turn := random.randf_range(0.0, TAU)
		var size := random.randf_range(0.65, 1.35)
		if ground < 0.85 or not world.sampler.is_inside(x, z):
			continue
		var forest := world.sampler.forest_density(x, z)
		if luck > lerpf(1.0, 0.10, smoothstep(0.25, 0.8, forest)) * smoothstep(0.85, 1.7, ground):
			continue
		var slope := Vector3(world.height_at(x - 0.5, z) - world.height_at(x + 0.5, z), 1.0, world.height_at(x, z - 0.5) - world.height_at(x, z + 0.5)).normalized()
		if slope.y < 0.8:
			continue
		var basis := Basis(Quaternion(Vector3.UP, slope)) * Basis(Vector3.UP, turn)
		basis = basis.scaled(Vector3(size, size * random.randf_range(0.8, 1.2), size))
		var at := count * FLOATS_PER_TUFT
		for row in 3:
			buffer[at + row * 4] = basis.x[row]
			buffer[at + row * 4 + 1] = basis.y[row]
			buffer[at + row * 4 + 2] = basis.z[row]
		buffer[at + 3] = x - origin.x
		buffer[at + 7] = ground
		buffer[at + 11] = z - origin.z
		lowest = minf(lowest, ground)
		highest = maxf(highest, ground)
		count += 1
	tile.position = origin
	tile.visible = count > 0
	if count > 0:
		tile.multimesh.mesh = source.get_mesh()
		tile.multimesh.buffer = buffer
		tile.multimesh.visible_instance_count = count
		tile.multimesh.custom_aabb = AABB(Vector3(-1.0, lowest - 0.5, -1.0), Vector3(TILE + 2.0, highest - lowest + 2.5, TILE + 2.0))
	return tile


func _new_tile() -> MultiMeshInstance3D:
	var tile := MultiMeshInstance3D.new()
	tile.multimesh = MultiMesh.new()
	tile.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	# The buffer keeps its size for good. Making new ones while walking causes stutter.
	tile.multimesh.instance_count = int(TUFTS_PER_TILE * density)
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tile)
	return tile


func _release(tile: MultiMeshInstance3D) -> void:
	tile.visible = false
	_pool.append(tile)
