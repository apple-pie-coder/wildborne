class_name DistantLand
extends Node3D
## The land beyond the loaded chunks: coarse ground, lakes and the simple tree models.
## The shaders leave out whatever lies inside the circle of real chunks around the
## player (the global shader value `near_ground`), so nothing is drawn twice.

const LAND_TILE := 512
const LAND_SPACING := 16.0
const LAND_SQUARES := 32
const FOREST_TILE := 256
## Chunks along one side of a forest tile.
const FOREST_CHUNKS := FOREST_TILE / TerrainChunk.SIZE

@export var ground_material: Material
@export var water_material: Material
@export var bark_material: Material

var forest_radius: float = 900.0:
	set(value):
		forest_radius = value
		if _forest != null:
			_forest.radius = value
		_end_forest()

var _sampler: TerrainSampler
var _trees: Array[ResourceDefinition] = []
var _changes: WorldChanges
var _land: TileStreamer
var _forest: TileStreamer
var _land_tiles: Dictionary[Vector2i, Node3D] = {}
var _forest_tiles: Dictionary[Vector2i, Node3D] = {}
var _far_meshes: Dictionary[Mesh, Mesh] = {}


func setup(sampler: TerrainSampler, definitions: Array[ResourceDefinition], changes: WorldChanges) -> void:
	_sampler = sampler
	_changes = changes
	LandMesh.prepare(LAND_SQUARES)
	for definition in definitions:
		if definition.is_tree():
			_trees.append(definition)
			for look in definition.variants:
				_far_mesh(look.far)
	_land = TileStreamer.new(LAND_TILE, sampler.half_size * 3.0, _compute_land, _add_land,
		func(tile: Vector2i) -> void: _drop(_land_tiles, tile), _inside.bind(LAND_TILE))
	_forest = TileStreamer.new(FOREST_TILE, forest_radius, _compute_forest, _add_forest,
		func(tile: Vector2i) -> void: _drop(_forest_tiles, tile), _inside.bind(FOREST_TILE))


func focus(at: Vector2) -> void:
	_land.focus(at)
	_forest.focus(at)


func advance(budget_usec: int) -> void:
	_land.advance(budget_usec)
	_forest.advance(budget_usec)


func progress() -> float:
	return _land.progress(INF) * 0.5 + _forest.progress(forest_radius) * 0.5


## Trees that were felled since a tile was made must not stand there from afar.
func forget_forest(at: Vector3) -> void:
	_forest.refresh(Vector2i(floori(at.x / FOREST_TILE), floori(at.z / FOREST_TILE)))


func stop() -> void:
	if _land != null:
		_land.stop()
		_forest.stop()


static func compute_land(sampler: TerrainSampler, tile: Vector2i) -> Dictionary:
	var origin := Vector2(tile * LAND_TILE)
	var data := LandMesh.compute(sampler, origin, LAND_SQUARES, LAND_SPACING, 24.0)
	var samples := LandMesh.thin_out(data, LAND_SQUARES, 1)
	for i in samples.size():
		# Rivers are narrower than this grid. Drawing pieces of them would look torn.
		@warning_ignore("integer_division")
		var at := origin + Vector2(i % (LAND_SQUARES + 1), i / (LAND_SQUARES + 1)) * LAND_SPACING
		samples[i].y = sampler.lake_level(at.x, at.y)
	data["water"] = WaterBuilder.compute(samples, LAND_SQUARES + 1, LAND_SPACING, origin, sampler, false)
	data.erase("samples")
	return data


func _compute_land(tile: Vector2i) -> Dictionary:
	return compute_land(_sampler, tile)


func _add_land(tile: Vector2i, data: Dictionary) -> Array[Callable]:
	return [func() -> void:
		var holder := Node3D.new()
		holder.position = Vector3(tile.x * LAND_TILE, 0.0, tile.y * LAND_TILE)
		var ground := LandMesh.make(data, ground_material)
		ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(ground)
		if not (data["water"] as Array).is_empty():
			holder.add_child(WaterBuilder.make(data["water"], water_material))
		add_child(holder)
		_land_tiles[tile] = holder]


func _compute_forest(tile: Vector2i) -> Dictionary[String, ResourceBatch]:
	# Placed chunk by chunk, exactly as the chunks themselves will do it later.
	var placer := ResourcePlacer.new(_sampler, _trees)
	var standing: Array[PlacedResource] = []
	var felled := _changes.harvested_copy()
	for z in FOREST_CHUNKS:
		for x in FOREST_CHUNKS:
			var area := Rect2(Vector2(tile * FOREST_TILE + Vector2i(x, z) * TerrainChunk.SIZE), Vector2.ONE * TerrainChunk.SIZE)
			for tree in placer.place(area):
				if not felled.has(tree.id):
					standing.append(tree)
	return ResourceBatch.sort(standing, Vector3(tile.x * FOREST_TILE, 0.0, tile.y * FOREST_TILE), false)


func _add_forest(tile: Vector2i, batches: Dictionary[String, ResourceBatch]) -> Array[Callable]:
	var holder := Node3D.new()
	holder.position = Vector3(tile.x * FOREST_TILE, 0.0, tile.y * FOREST_TILE)
	var steps: Array[Callable] = [func() -> void:
		add_child(holder)
		_forest_tiles[tile] = holder]
	for key in batches:
		steps.append(func() -> void:
			var batch := batches[key]
			var look := batch.definition.variants[batch.variant]
			var trees := ResourceBatch.instance(batch.far, _far_mesh(look.far))
			trees.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(trees))
	return steps


## The far model with materials that stay out of the near circle.
func _far_mesh(source: VisualSource) -> Mesh:
	var original := source.get_mesh()
	if _far_meshes.has(original):
		return _far_meshes[original]
	var mesh := original.duplicate() as Mesh
	for i in mesh.get_surface_count():
		var leaves := mesh.surface_get_material(i) as ShaderMaterial
		if leaves == null:
			mesh.surface_set_material(i, bark_material)
		else:
			var distant := leaves.duplicate() as ShaderMaterial
			distant.set_shader_parameter(&"distant", true)
			mesh.surface_set_material(i, distant)
	_far_meshes[original] = mesh
	_end_forest()
	return mesh


## The last trees fade out one by one, before the tiles they stand on end.
func _end_forest() -> void:
	for mesh: Mesh in _far_meshes.values():
		for i in mesh.get_surface_count():
			(mesh.surface_get_material(i) as ShaderMaterial).set_shader_parameter(&"ends_at", forest_radius)


func _drop(from: Dictionary[Vector2i, Node3D], tile: Vector2i) -> void:
	if from.has(tile):
		from[tile].queue_free()
		from.erase(tile)


func _inside(tile: Vector2i, size: int) -> bool:
	var half := _sampler.half_size
	var corner := Vector2(tile * size)
	return corner.x >= -half and corner.y >= -half and corner.x + size <= half and corner.y + size <= half
