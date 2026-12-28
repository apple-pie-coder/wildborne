class_name ResourceBatch
extends RefCounted
## All resources of one kind and look inside a tile, as the numbers a MultiMesh wants.
## Each has a transform (12 numbers) and four of its own: snow, dryness and two unused.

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
			_append(batch.near, resource, look.near, origin)
		if look.far != null:
			_append(batch.far, resource, look.far, origin)
	return batches


## Hidden ones shrink to nothing, which keeps every index the same.
static func hide(buffer: PackedFloat32Array, resource: PlacedResource, source: VisualSource, origin: Vector3, hidden: bool) -> void:
	_write(buffer, resource.batch_index * STRIDE, resource, source, origin, hidden)


static func instance(buffer: PackedFloat32Array, mesh: Mesh) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = mesh
	@warning_ignore("integer_division")
	batch.instance_count = buffer.size() / STRIDE
	batch.buffer = buffer
	var result := MultiMeshInstance3D.new()
	result.multimesh = batch
	return result


static func _append(buffer: PackedFloat32Array, resource: PlacedResource, source: VisualSource, origin: Vector3) -> void:
	var at := buffer.size()
	buffer.resize(at + STRIDE)
	_write(buffer, at, resource, source, origin, false)


static func _write(buffer: PackedFloat32Array, at: int, resource: PlacedResource, source: VisualSource, origin: Vector3, hidden: bool) -> void:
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
