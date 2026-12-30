class_name GameWorld
extends Node3D
## The wilderness: streams it around a point of attention, lays the player's changes
## over it and answers questions about what is where. It knows nothing about the player.

signal build_progressed(fraction: float)
signal resource_changed(resource: PlacedResource)
## Ground was dug, and is there in its new shape.
signal ground_changed(area: Rect2)

## Collision reaches this far. Everything that moves must stay inside it.
const KEPT_FREE_M := 8.0
const SOLID_DISTANCE := 60.0
const RESOURCE_FOLDER := "res://data/resources"
## Main-thread time for adding tiles, per frame, while loading and while playing.
const LOADING_BUDGET_USEC := 24000
const PLAYING_BUDGET_USEC := 1500
## Everything this close is ready before the game starts.
const READY_DISTANCE := 150.0

@export var terrain_material: Material
@export var water_material: Material
@export var inland_water_material: Material
@export var opening_shader: Shader
@export var distant: DistantLand

var sampler: TerrainSampler
var clock := WorldClock.new()
var changes := WorldChanges.new()
## Where the player moved the ground.
var earth := Earthwork.new()
var cover := GroundCover.new()
## Where grass was cut. Only the grass goes by it.
var mown := GroundCover.new()
var meadow := Meadow.new()
## There once the world was built.
var weather: Weather
var ice: Ice
## Where the places of this island are. There once the world was built.
var places: PlacePlan
## Spots where nothing new may lie, because something was built there in an older version.
var kept_free := PackedVector2Array()
## How far full detail reaches, in metres.
var view_distance: float = 256.0:
	set(value):
		view_distance = value
		if _tiles != null:
			_tiles.radius = _detail_radius()

var _definitions: Array[ResourceDefinition] = []
var _kinds: Dictionary[StringName, ResourceDefinition] = {}
var _terrain: Dictionary[Vector2i, TerrainChunk] = {}
var _chunks: Dictionary[Vector2i, ResourceChunk] = {}
var _tiles: TileStreamer
var _shaper: LandShaper
var _shapes := ColliderShapes.new()
## Resources that belong to places instead of growing wild. Places draw them.
var _extras: Array[PlacedResource] = []
## How far the close models of trees reached when they were last chosen.
var _close_reach: float = -1.0
var _attention := Vector3.ZERO
var _is_built: bool = false
var _sea: MeshInstance3D
var _season := Calendar.Season.SPRING


static func load_definitions() -> Array[ResourceDefinition]:
	var found: Array[ResourceDefinition] = []
	for file in ResourceLoader.list_directory(RESOURCE_FOLDER):
		if file.ends_with(".tres"):
			found.append(load(RESOURCE_FOLDER.path_join(file)) as ResourceDefinition)
	return found


func _ready() -> void:
	cover.changed.connect(_on_cover_changed)
	# Nothing here moves between physics steps, so there is nothing to interpolate.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	clock.hour_lived.connect(func(_day: int, _hour: int, clock_hour: int) -> void:
		regrow()
		if clock_hour % 12 == 0:
			_grow_over())
	clock.hour_passed.connect(func(_day: int, _hour: int) -> void: show_season())


func _process(_delta: float) -> void:
	if not _is_built:
		return
	_tiles.advance(PLAYING_BUDGET_USEC)
	_shaper.advance()
	if _shows_distance():
		distant.advance(PLAYING_BUDGET_USEC)
		_tell_shaders()
	look_around()


## Trees show the model that fits how far they are from the eyes.
func look_around() -> void:
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_position if camera != null else _attention
	if DisplayServer.get_name() != "headless":
		RenderingServer.global_shader_parameter_set(&"viewer", Vector4(eye.x, eye.y, eye.z, TreeSteps.close_reach))
	var is_other_quality := _close_reach != TreeSteps.close_reach
	_close_reach = TreeSteps.close_reach
	for chunk: ResourceChunk in _chunks.values():
		if is_other_quality:
			chunk.forget_view()
		chunk.look_from(eye)


func _exit_tree() -> void:
	# Worker threads use this world. They have to be done before it goes away.
	if _tiles != null:
		_tiles.stop()
	if _shaper != null:
		_shaper.stop()
	distant.stop()


## Await this. Loads the surroundings of `centre`, or of the starting point. `before_land` is
## called with this world once it is known what lies where.
func build(world_seed: int, generator: int = LandGenerators.CURRENT, centre: Variant = null, before_land := Callable()) -> void:
	_definitions = load_definitions()
	for definition in _definitions:
		for problem in definition.validation_errors():
			push_error("World data: " + problem)
		_shapes.prepare(definition)
		_kinds[definition.id] = definition
	LandMesh.prepare(TerrainChunk.SIZE)
	# Drawing a half-finished world would only slow the loading down.
	visible = false
	var made: Array[TerrainSampler] = [null]
	var planned: Array[PlacePlan] = [null]
	var kinds := PlacePlan.load_definitions()
	var task := WorkerThreadPool.add_task(func() -> void:
		made[0] = LandGenerators.create(generator, world_seed)
		planned[0] = PlacePlan.new(made[0], kinds), true, "Plan world")
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	sampler = made[0]
	places = planned[0]
	if before_land.is_valid():
		before_land.call(self)
	_shaper = LandShaper.new(self)
	weather = Weather.new(clock, sampler)
	ice = Ice.new(self)
	_season = clock.season()
	build_progressed.emit(0.1)
	_tiles = TileStreamer.new(TerrainChunk.SIZE, _detail_radius(), _compute_chunk, _add_chunk, _remove_chunk, _has_chunk)
	_attention = centre if centre is Vector3 else sampler.spawn_point
	var at := Vector2(_attention.x, _attention.z)
	_tiles.focus(at)
	if _shows_distance():
		distant.setup(sampler, _definitions, changes)
		distant.focus(at)
	while true:
		_tiles.advance(LOADING_BUDGET_USEC)
		var done := _tiles.progress(READY_DISTANCE)
		if _shows_distance():
			distant.advance(LOADING_BUDGET_USEC)
			done = done * 0.4 + distant.progress() * 0.6
		build_progressed.emit(0.1 + 0.9 * done)
		if done >= 1.0:
			break
		await get_tree().process_frame
	_add_sea()
	_tell_shaders()
	visible = true
	_is_built = true


## Shows everything the player harvested earlier. Call after changes were loaded.
func apply_changes() -> void:
	for chunk: ResourceChunk in _chunks.values():
		_apply_changes_to(chunk)


func add_extra(resource: PlacedResource) -> void:
	_extras.append(resource)


func mark_harvested(resource: PlacedResource) -> void:
	changes.mark(resource.id, clock.lived_minutes())
	var chunk := _chunk_of(resource) if not _extras.has(resource) else null
	if chunk != null:
		chunk.set_depleted(resource, true)
	if _shows_distance() and resource.definition.variants[resource.variant].far != null:
		distant.forget_forest(resource.transform.origin)
	resource_changed.emit(resource)


func is_harvested(resource: PlacedResource) -> bool:
	return changes.harvested.has(resource.id)


## Bushes that bear nothing at this time of the year stand bare.
func show_season() -> void:
	if clock.season() == _season:
		return
	_season = clock.season()
	for chunk: ResourceChunk in _chunks.values():
		chunk.season = _season


## Brings back whatever has had enough time to grow again, near or far.
func regrow() -> void:
	var grown: Array[StringName] = []
	for id in changes.harvested:
		var definition: ResourceDefinition = _kinds.get(StringName(String(id).get_slice(":", 0)))
		if definition != null and definition.regrow_days > 0.0 \
				and clock.lived_minutes() - changes.harvested[id] >= definition.regrow_days * WorldClock.MINUTES_PER_DAY:
			grown.append(id)
	if grown.is_empty():
		return
	changes.restore(grown)
	for resource in _extras:
		if grown.has(resource.id):
			resource_changed.emit(resource)
	for chunk: ResourceChunk in _chunks.values():
		for resource in chunk.depleted_resources():
			if not changes.harvested.has(resource.id):
				chunk.set_depleted(resource, false)
				resource_changed.emit(resource)


func height_at(x: float, z: float) -> float:
	var chunk: TerrainChunk = _terrain.get(_chunk_coordinates(x, z))
	if chunk == null:
		return sampler.height(x, z)
	return chunk.height_at(x - chunk.position.x, z - chunk.position.z)


## How thick grass stands, 0 to 1, the way it is drawn; see GrassField. Not whether it was cut.
func grass_at(x: float, z: float) -> float:
	var chunk := terrain_chunk_at(x, z)
	if chunk == null:
		return 0.0
	var local := Vector2(x - chunk.position.x, z - chunk.position.z)
	return chunk.cover_at(local.x, local.y).a * (1.0 - chunk.bare_at(local.x, local.y)) * smoothstep(0.45, 1.5, chunk.above_water_at(local.x, local.y))


## See TerrainSampler.normal(), but of the ground as it is now.
func normal_at(x: float, z: float, step: float = 0.6) -> Vector3:
	var chunk: TerrainChunk = _terrain.get(_chunk_coordinates(x, z))
	if chunk == null or not chunk.is_worked():
		return sampler.normal(x, z, step)
	return Vector3(height_at(x - step, z) - height_at(x + step, z), 2.0 * step, height_at(x, z - step) - height_at(x, z + step)).normalized()


## See TerrainSampler.sample(), but of the ground as it is now.
func sample_at(x: float, z: float) -> Vector3:
	var here := sampler.sample(x, z)
	var chunk: TerrainChunk = _terrain.get(_chunk_coordinates(x, z))
	if chunk != null:
		here.x += chunk.rise_at(x - chunk.position.x, z - chunk.position.z)
	return here


## See TerrainSampler.surface(). Freshly dug ground is soil.
func surface_at(x: float, z: float) -> TerrainSampler.Surface:
	var chunk: TerrainChunk = _terrain.get(_chunk_coordinates(x, z))
	if chunk != null and chunk.bare_at(x - chunk.position.x, z - chunk.position.z) > 0.5:
		return TerrainSampler.Surface.FOREST
	return sampler.surface(x, z)


func terrain_at(tile: Vector2i) -> TerrainChunk:
	return _terrain.get(tile)


## Gives points of the one-metre grid new heights. They are seen and felt a few frames later.
func dig(heights: Dictionary[Vector2i, float]) -> void:
	if heights.is_empty():
		return
	earth.now = clock.lived_minutes()
	var area := Rect2(Vector2(heights.keys()[0]), Vector2.ZERO)
	for point in heights:
		area = area.expand(Vector2(point))
	_shaper.touch(earth.work(heights, earth.now), area.grow(1.0))


## Makes the first stroke of a spade as quick as the others.
func prepare_to_dig(at: Vector3) -> void:
	for tile in Earthwork.tiles_showing([Vector2i(roundi(at.x), roundi(at.z))]):
		_shaper.prepare(tile)


## Waits until everything that was dug is there.
func finish_digging() -> void:
	_shaper.finish()


## Called by the shaper.
func reshape_tile(tile: Vector2i, data: Dictionary) -> void:
	_terrain[tile].reshape(data)
	if _chunks.has(tile):
		_chunks[tile].reshape(_terrain[tile])


## Grass comes back over bare soil bit by bit.
func _grow_over() -> void:
	earth.now = clock.lived_minutes()
	for tile in earth.bare_tiles():
		if _terrain.has(tile):
			_shaper.touch([tile], Rect2(Vector2(tile * TerrainChunk.SIZE), Vector2.ONE * TerrainChunk.SIZE))


## What one stands on or falls to from here: the floor of a cave, or the ground.
func ground_under(at: Vector3) -> float:
	var cave := places.cave_at(at)
	if cave != null:
		var floor_ := cave.floor_at(at)
		if is_finite(floor_):
			return floor_
	return height_at(at.x, at.z)


func is_underground(at: Vector3) -> bool:
	var cave := places.cave_at(at)
	return cave != null and (cave.to_local * at).z < -1.0


## The level of water around a point, which may be a pool in a cave.
func water_level_around(at: Vector3) -> float:
	var cave := places.cave_at(at)
	if cave == null:
		return water_level_at(at.x, at.z)
	var local := cave.to_local * at
	return cave.frame.origin.y + cave.definition.cave.pool_level(local.x, local.z)


func water_depth_around(at: Vector3) -> float:
	return maxf(water_level_around(at) - ground_under(at), 0.0)


## The level water has at this spot. There is only water if the ground lies below it.
func water_level_at(x: float, z: float) -> float:
	return sampler.sample(x, z).y


func water_depth(x: float, z: float) -> float:
	return maxf(water_level_at(x, z) - height_at(x, z), 0.0)


## The ground, or the ice where it carries this weight.
func footing_at(x: float, z: float, kilograms: float) -> float:
	var ground := height_at(x, z)
	if not ice.is_about():
		return ground
	var level := water_level_at(x, z)
	return level + Ice.TOP if ground < level and ice.carries(x, z, kilograms) else ground


## The ground or the water above it, whichever is higher.
func surface_height_at(x: float, z: float) -> float:
	return maxf(height_at(x, z), water_level_at(x, z))


func terrain_chunk_at(x: float, z: float) -> TerrainChunk:
	return _terrain.get(_chunk_coordinates(x, z))


## Whether there is ground to stand on.
func is_solid_at(x: float, z: float) -> bool:
	var chunk: TerrainChunk = _terrain.get(_chunk_coordinates(x, z))
	return chunk != null and chunk.is_solid()


## Harvestable things that are still there, within reach of a position.
func harvestable_near(at: Vector3, reach: float) -> Array[PlacedResource]:
	return _resources_near(at, reach, func(kind: ResourceDefinition) -> bool: return kind.is_harvestable())


func _resources_near(at: Vector3, reach: float, wanted: Callable) -> Array[PlacedResource]:
	var found: Array[PlacedResource] = []
	for resource in _extras:
		if resource.transform.origin.distance_squared_to(at) < reach * reach and wanted.call(resource.definition) and not is_harvested(resource):
			found.append(resource)
	var low := _chunk_coordinates(at.x - reach, at.z - reach)
	var high := _chunk_coordinates(at.x + reach, at.z + reach)
	for cz in range(low.y, high.y + 1):
		for cx in range(low.x, high.x + 1):
			var chunk: ResourceChunk = _chunks.get(Vector2i(cx, cz))
			if chunk == null:
				continue
			for resource in chunk.resources:
				var gap := reach + resource.bulk()
				if resource.transform.origin.distance_squared_to(at) < gap * gap \
						and wanted.call(resource.definition) and not is_harvested(resource) \
						and not cover.covers(Vector2(resource.transform.origin.x, resource.transform.origin.z)):
					found.append(resource)
	return found


## Trees and rocks that still stand and get in the way.
func solid_resources_near(at: Vector3, reach: float) -> Array[PlacedResource]:
	return _resources_near(at, reach, func(kind: ResourceDefinition) -> bool: return kind.has_collider())


## Everything in the chunks that are loaded right now.
func all_resources() -> Array[PlacedResource]:
	var all: Array[PlacedResource] = []
	for chunk: ResourceChunk in _chunks.values():
		all.append_array(chunk.resources)
	return all


## Whether everything that should be visible from here is there.
func is_settled() -> bool:
	return _tiles.progress(INF) >= 1.0 and (not _shows_distance() or distant.progress() >= 1.0)


func loaded_chunks() -> Array[Vector2i]:
	return _chunks.keys()


## Moves the attention. Gradually, while walking, loads in the background and makes one
## chunk solid per call, the nearest first. Otherwise the place is ready on return.
func focus_on(at: Vector3, gradually: bool = false) -> void:
	_attention = at
	_tiles.focus(Vector2(at.x, at.z))
	if not gradually:
		_tiles.finish(SOLID_DISTANCE)
	if _shows_distance():
		distant.focus(Vector2(at.x, at.z))
	var next := Vector2i.MAX
	var next_gap := SOLID_DISTANCE
	for tile: Vector2i in _chunks:
		var distance := _tiles.distance_to(tile)
		if distance >= SOLID_DISTANCE:
			_set_solid(tile, false)
		elif not gradually or distance <= 0.0:
			_set_solid(tile, true)
		elif distance < next_gap and not _chunks[tile].is_solid():
			next = tile
			next_gap = distance
	if next != Vector2i.MAX:
		_set_solid(next, true)


func _set_solid(tile: Vector2i, solid: bool) -> void:
	_terrain[tile].set_solid(solid)
	_chunks[tile].set_solid(solid)


func _compute_chunk(at: Vector2i) -> Dictionary:
	var result := TerrainChunk.compute(sampler, at, earth)
	var area := Rect2(Vector2(at * TerrainChunk.SIZE), Vector2.ONE * TerrainChunk.SIZE)
	var placed := ResourcePlacer.new(sampler, _definitions).place(area)
	if not kept_free.is_empty():
		placed = placed.filter(_may_lie)
	var rises: PackedFloat32Array = result["rises"]
	if not rises.is_empty():
		for resource in placed:
			resource.rise = TerrainChunk._between(rises, TerrainChunk.POINTS, resource.transform.origin.x - area.position.x, resource.transform.origin.z - area.position.y)
			resource.transform.origin.y += resource.rise
	result["resources"] = placed
	result["batches"] = ResourceBatch.sort(placed, Vector3(area.position.x, 0.0, area.position.y), true)
	return result


func _may_lie(resource: PlacedResource) -> bool:
	if resource.definition.placement_order < ResourceDefinition.LATE:
		return true
	for spot in kept_free:
		if Vector2(resource.transform.origin.x, resource.transform.origin.z).distance_to(spot) < KEPT_FREE_M:
			return false
	return true


func _add_chunk(at: Vector2i, data: Dictionary) -> Array[Callable]:
	var chunk := ResourceChunk.new()
	var steps: Array[Callable] = [
		func() -> void:
			var ground := TerrainChunk.new()
			var mouth := places.mouth_in(Rect2(Vector2(at * TerrainChunk.SIZE), Vector2.ONE * TerrainChunk.SIZE))
			ground.setup(at, data, terrain_material if mouth == null else _with_opening(mouth), inland_water_material, mouth)
			add_child(ground)
			_terrain[at] = ground,
		func() -> void:
			chunk.name = "Resources_%d_%d" % [at.x, at.y]
			add_child(chunk)
			chunk.global_position = _terrain[at].global_position
			var batches: Dictionary[String, ResourceBatch] = data["batches"]
			var placed: Array[PlacedResource] = data["resources"]
			chunk.cover = cover
			chunk.season = _season
			chunk.setup(placed, batches, _shapes)
			_apply_changes_to(chunk)
			_chunks[at] = chunk
			# Somebody dug here while this was still being worked out.
			if earth.has_changed(at, data["revision"]):
				_shaper.touch([at], Rect2(Vector2(at * TerrainChunk.SIZE), Vector2.ONE * TerrainChunk.SIZE)),
	]
	for first in range(0, (data["batches"] as Dictionary).size(), ResourceChunk.BATCHES_PER_STEP):
		steps.append(func() -> void: chunk.draw_from(first))
	return steps


## The ground, but without what lies in the mouth of a cave.
func _with_opening(mouth: Place) -> ShaderMaterial:
	var look := terrain_material.duplicate() as ShaderMaterial
	look.shader = opening_shader
	var way := mouth.definition.cave.way
	look.set_shader_parameter(&"to_cave", Projection(mouth.to_local))
	var heights := PackedFloat32Array()
	for i in 3:
		var at := i * 5
		var tall := way[at + 4]
		look.set_shader_parameter([&"way_a", &"way_b", &"way_c"][i], Vector4(way[at], way[at + 1] + tall * 0.48, way[at + 2], way[at + 3]))
		heights.append(tall * 0.5 / way[at + 3])
	look.set_shader_parameter(&"way_height", Vector3(heights[0], heights[1], heights[2]))
	return look


func _remove_chunk(at: Vector2i) -> void:
	_terrain[at].queue_free()
	_terrain.erase(at)
	_shaper.forget(at)
	_chunks[at].queue_free()
	_chunks.erase(at)


func _has_chunk(at: Vector2i) -> bool:
	var reach := int(sampler.half_size) / TerrainChunk.SIZE
	return at.x >= -reach and at.y >= -reach and at.x < reach and at.y < reach


func _apply_changes_to(chunk: ResourceChunk) -> void:
	if not changes.harvested.is_empty():
		for resource in chunk.resources:
			if changes.harvested.has(resource.id):
				chunk.set_depleted(resource, true)
	var middle := chunk.global_position + Vector3(0.5, 0.0, 0.5) * TerrainChunk.SIZE
	if not cover.near(Vector2(middle.x, middle.z), TerrainChunk.SIZE).is_empty():
		chunk.refresh_cover(Rect2(chunk.global_position.x, chunk.global_position.z, TerrainChunk.SIZE, TerrainChunk.SIZE))


func _on_cover_changed(area: Rect2) -> void:
	var low := _chunk_coordinates(area.position.x, area.position.y)
	var high := _chunk_coordinates(area.end.x, area.end.y)
	for cz in range(low.y, high.y + 1):
		for cx in range(low.x, high.x + 1):
			if _chunks.has(Vector2i(cx, cz)):
				_chunks[Vector2i(cx, cz)].refresh_cover(area)


func _add_sea() -> void:
	var plane := PlaneMesh.new()
	# Much wider than the island, so the horizon is water. The old valley has no sea.
	plane.size = Vector2.ONE * sampler.half_size * (6.0 if _shows_distance() else 2.0)
	plane.material = water_material
	_sea = MeshInstance3D.new()
	_sea.name = "Sea"
	_sea.mesh = plane
	_sea.position.y = TerrainSampler.SEA_LEVEL
	_sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sea)


## The old valley is small enough to be loaded as a whole and ends at its mountains.
func _detail_radius() -> float:
	return sampler.half_size * 4.0 if sampler is ValleySampler else view_distance


func _shows_distance() -> bool:
	return not sampler is ValleySampler and DisplayServer.get_name() != "headless"


func _tell_shaders() -> void:
	if DisplayServer.get_name() != "headless":
		RenderingServer.global_shader_parameter_set(&"near_ground", Vector3(_attention.x, _attention.z, _tiles.covered_radius() - 6.0))


func _chunk_of(resource: PlacedResource) -> ResourceChunk:
	return _chunks.get(_chunk_coordinates(resource.transform.origin.x, resource.transform.origin.z))


static func _chunk_coordinates(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / TerrainChunk.SIZE), floori(z / TerrainChunk.SIZE))
