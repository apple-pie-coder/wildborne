class_name ResourceBatch
extends RefCounted
## All resources of one kind and look inside a tile, as the numbers a MultiMesh wants.
## Each has a transform (12 numbers) and four of its own: snow, dryness, which of several
## models this is (TreeSteps.Level), and how far the near one reaches.

const STRIDE := 16

var definition: ResourceDefinition
var variant: int
var near: PackedFloat32Array = []
var far: PackedFloat32Array = []


static func key_of(resource: PlacedResource) -> String:
	return "%s/%d" % [resource.definition.id, resource.variant]


## Sorts resources into batches. Safe on a worker thread once the models are loaded.
static func sort(resources: Array[PlacedResource], origin: Vector3, wants_near: bool) -> Dictionary[String, ResourceBatch]:
	var batches: Dictionary[String, ResourceBatch] = {}
	for resource in resources:
		var key := key_of(resource)
		var batch: ResourceBatch = batches.get(key)
		if batch == null:
			batch = ResourceBatch.new()
			batch.definition = resource.definition
			batch.variant = resource.variant
			batches[key] = batch
		var look := resource.definition.variants[resource.variant]
		@warning_ignore("integer_division")
		resource.batch_index = maxi(batch.near.size(), batch.far.size()) / STRIDE
		if wants_near:
			_append(batch.near, resource, look.near, origin, _near_level(look))
		if look.far != null:
			_append(batch.far, resource, look.far, origin, TreeSteps.Level.FAR)
	return batches


static func _near_level(look: ResourceVariant) -> TreeSteps.Level:
	if look.far == null:
		return TreeSteps.Level.SINGLE
	return TreeSteps.Level.NEAR if look.close != null else TreeSteps.Level.NEAREST


## Hidden ones shrink to nothing, which keeps every index the same.
static func hide(buffer: PackedFloat32Array, resource: PlacedResource, source: VisualSource, origin: Vector3, hidden: bool) -> void:
	var at := resource.batch_index * STRIDE
	_write(buffer, at, resource, source, origin, hidden, int(buffer[at + 14]))


static func instance(buffer: PackedFloat32Array, mesh: Mesh) -> MultiMeshInstance3D:
	var result := MultiMeshInstance3D.new()
	result.multimesh = empty(mesh)
	fill(result.multimesh, buffer)
	return result


## Nothing yet, but ready to be filled with trees of this model.
static func empty(mesh: Mesh) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = mesh
	return batch


static func fill(batch: MultiMesh, rows: PackedFloat32Array) -> void:
	@warning_ignore("integer_division")
	var count := rows.size() / STRIDE
	if batch.instance_count != count:
		batch.instance_count = count
	if count > 0:
		batch.buffer = rows


static func _append(buffer: PackedFloat32Array, resource: PlacedResource, source: VisualSource, origin: Vector3, level: int) -> void:
	var at := buffer.size()
	buffer.resize(at + STRIDE)
	_write(buffer, at, resource, source, origin, false, level)


static func _write(buffer: PackedFloat32Array, at: int, resource: PlacedResource, source: VisualSource, origin: Vector3, hidden: bool, level: int) -> void:
	var placement := resource.transform * source.local_transform()
	var basis := placement.basis.scaled(Vector3.ZERO) if hidden else placement.basis
	var spot := placement.origin - origin
	for row in 3:
		buffer[at + row * 4] = basis.x[row]
		buffer[at + row * 4 + 1] = basis.y[row]
		buffer[at + row * 4 + 2] = basis.z[row]
		buffer[at + row * 4 + 3] = spot[row]
	buffer[at + 12] = resource.snow
	buffer[at + 13] = resource.dryness
	buffer[at + 14] = level
	buffer[at + 15] = resource.definition.near_distance
