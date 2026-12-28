class_name GameWorld
extends Node3D
## The wilderness: builds it from a seed, lays the player's changes over it and
## answers questions about what is where. It knows nothing about the player.

signal build_progressed(fraction: float)
signal resource_changed(resource: PlacedResource)

const CHUNKS_PER_SIDE := int(TerrainSampler.HALF_SIZE * 2.0) / TerrainChunk.SIZE
const SOLID_DISTANCE := 60.0
const RESOURCE_FOLDER := "res://data/resources"
## Main-thread time spent on building per frame while loading.
const BUILD_BUDGET_MSEC := 24

@export var terrain_material: Material
@export var water_material: Material

var sampler: TerrainSampler
var clock := WorldClock.new()
var changes := WorldChanges.new()

var _definitions: Array[ResourceDefinition] = []
var _terrain: Dictionary[Vector2i, TerrainChunk] = {}
var _chunks: Dictionary[Vector2i, ResourceChunk] = {}
var _results: Array[Dictionary] = []
var _shapes := ColliderShapes.new()


static func load_definitions() -> Array[ResourceDefinition]:
	var found: Array[ResourceDefinition] = []
	for file in ResourceLoader.list_directory(RESOURCE_FOLDER):
		if file.ends_with(".tres"):
			found.append(load(RESOURCE_FOLDER.path_join(file)) as ResourceDefinition)
	return found


func _ready() -> void:
	# Nothing here moves between physics steps, so there is nothing to interpolate.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	clock.hour_passed.connect(func(_day: int, _hour: int) -> void: regrow())


## Await this. Terrain and placement are computed on worker threads.
func build(world_seed: int) -> void:
	_definitions = load_definitions()
	for definition in _definitions:
		for problem in definition.validation_errors():
			push_error("World data: " + problem)
		_shapes.prepare(definition)
	sampler = TerrainSampler.new(world_seed)
	# Drawing a half-finished world would only slow the loading down.
	visible = false
	var total := CHUNKS_PER_SIDE * CHUNKS_PER_SIDE
	_results.clear()
	_results.resize(total)
	var task := WorkerThreadPool.add_group_task(_compute_chunk, total, -1, false, "Build wilderness")
	while not WorkerThreadPool.is_group_task_completed(task):
		build_progressed.emit(0.7 * WorkerThreadPool.get_group_processed_element_count(task) / total)
		await get_tree().process_frame
	WorkerThreadPool.wait_for_group_task_completion(task)
	var started := Time.get_ticks_msec()
	for i in total:
		_add_chunk(_coordinates(i), _results[i])
		if Time.get_ticks_msec() - started > BUILD_BUDGET_MSEC:
			build_progressed.emit(0.7 + 0.3 * i / total)
			await get_tree().process_frame
			started = Time.get_ticks_msec()
	_results.clear()
	_add_water()
	visible = true
	build_progressed.emit(1.0)


## Shows everything the player harvested earlier. Call after build().
func apply_changes() -> void:
	for chunk: ResourceChunk in _chunks.values():
		for resource in chunk.resources:
			chunk.set_depleted(resource, changes.harvested.has(resource.id))


func mark_harvested(resource: PlacedResource) -> void:
	changes.progress.erase(resource.id)
	changes.harvested[resource.id] = clock.total_minutes
	_chunk_of(resource).set_depleted(resource, true)
	resource_changed.emit(resource)


func is_harvested(resource: PlacedResource) -> bool:
	return changes.harvested.has(resource.id)


## Brings back whatever has had enough time to grow again.
func regrow() -> void:
	if changes.harvested.is_empty():
		return
	for chunk: ResourceChunk in _chunks.values():
		for resource in chunk.resources:
			var days := resource.definition.regrow_days
			if days > 0.0 and changes.harvested.has(resource.id) \
					and clock.total_minutes - changes.harvested[resource.id] >= days * WorldClock.MINUTES_PER_DAY:
				changes.harvested.erase(resource.id)
				chunk.set_depleted(resource, false)
				resource_changed.emit(resource)


func height_at(x: float, z: float) -> float:
	var chunk: TerrainChunk = _terrain.get(_chunk_coordinates(x, z))
	if chunk == null:
		return sampler.height(x, z)
	return chunk.height_at(x - chunk.position.x, z - chunk.position.z)


func water_depth(x: float, z: float) -> float:
	return maxf(TerrainSampler.WATER_LEVEL - height_at(x, z), 0.0)


## Harvestable things that are still there, within reach of a position.
func harvestable_near(at: Vector3, reach: float) -> Array[PlacedResource]:
	var found: Array[PlacedResource] = []
	var low := _chunk_coordinates(at.x - reach, at.z - reach)
	var high := _chunk_coordinates(at.x + reach, at.z + reach)
	for cz in range(low.y, high.y + 1):
		for cx in range(low.x, high.x + 1):
			var chunk: ResourceChunk = _chunks.get(Vector2i(cx, cz))
			if chunk == null:
				continue
			for resource in chunk.resources:
				if resource.definition.is_harvestable() and not is_harvested(resource) \
						and resource.transform.origin.distance_squared_to(at) < reach * reach:
					found.append(resource)
	return found


func all_resources() -> Array[PlacedResource]:
	var all: Array[PlacedResource] = []
	for chunk: ResourceChunk in _chunks.values():
		all.append_array(chunk.resources)
	return all


## Keeps collision only where someone can touch it. While walking, gradually adds
## one chunk per call, the nearest first, so no single frame pays for several.
func focus_on(at: Vector3, gradually: bool = false) -> void:
	var half := TerrainChunk.SIZE * 0.5
	var next: ResourceChunk
	var next_gap := SOLID_DISTANCE
	for coordinates in _chunks:
		var centre := Vector2(coordinates * TerrainChunk.SIZE) + Vector2(half, half)
		var gap := (Vector2(at.x, at.z) - centre).abs() - Vector2(half, half)
		var distance := maxf(gap.x, gap.y)
		var chunk := _chunks[coordinates]
		if distance >= SOLID_DISTANCE or not gradually:
			chunk.set_solid(distance < SOLID_DISTANCE)
		elif not chunk.is_solid() and distance < next_gap:
			next = chunk
			next_gap = distance
	if next != null:
		next.set_solid(true)


func _compute_chunk(index: int) -> void:
	var at := _coordinates(index)
	var result := TerrainChunk.compute(sampler, at)
	var area := Rect2(Vector2(at * TerrainChunk.SIZE), Vector2.ONE * TerrainChunk.SIZE)
	result["resources"] = ResourcePlacer.new(sampler, _definitions).place(area)
	_results[index] = result


func _add_chunk(at: Vector2i, data: Dictionary) -> void:
	var ground := TerrainChunk.new()
	add_child(ground)
	ground.setup(at, data, terrain_material)
	_terrain[at] = ground
	var chunk := ResourceChunk.new()
	chunk.name = "Resources_%d_%d" % [at.x, at.y]
	add_child(chunk)
	chunk.global_position = ground.global_position
	chunk.setup(data["resources"], _shapes)
	_chunks[at] = chunk


func _add_water() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * TerrainSampler.HALF_SIZE * 2.0
	plane.material = water_material
	var water := MeshInstance3D.new()
	water.name = "Water"
	water.mesh = plane
	water.position.y = TerrainSampler.WATER_LEVEL
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


func _chunk_of(resource: PlacedResource) -> ResourceChunk:
	return _chunks[_chunk_coordinates(resource.transform.origin.x, resource.transform.origin.z)]


static func _coordinates(index: int) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(index % CHUNKS_PER_SIDE, index / CHUNKS_PER_SIDE) - Vector2i.ONE * (CHUNKS_PER_SIDE / 2)


static func _chunk_coordinates(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / TerrainChunk.SIZE), floori(z / TerrainChunk.SIZE))
