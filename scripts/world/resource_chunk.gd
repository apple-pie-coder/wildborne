class_name ResourceChunk
extends Node3D
## Draws and collides the resources of one terrain chunk. Each kind and look is
## one batch, so thousands of trees cost only a few draw calls.

## Batches added per step, so that a chunk full of life arrives over several frames.
const BATCHES_PER_STEP := 8

var resources: Array[PlacedResource] = []

var _batches: Dictionary[String, ResourceBatch] = {}
var _near: Dictionary[String, MultiMeshInstance3D] = {}
var _far: Dictionary[String, MultiMeshInstance3D] = {}
var _remains: Dictionary[StringName, MeshInstance3D] = {}
var _depleted: Dictionary[StringName, bool] = {}
var _body: StaticBody3D
var _shapes: ColliderShapes


func setup(placed: Array[PlacedResource], batches: Dictionary[String, ResourceBatch], shapes: ColliderShapes) -> void:
	resources = placed
	_batches = batches
	_shapes = shapes


## Puts the next few batches on screen, starting with this one. Whatever is depleted by
## then is left out from the start.
func draw_from(first: int) -> void:
	_draw_batches(_batches.keys().slice(first, first + BATCHES_PER_STEP))


func depleted_resources() -> Array[PlacedResource]:
	return resources.filter(func(resource: PlacedResource) -> bool: return _depleted.has(resource.id))


func is_depleted(resource: PlacedResource) -> bool:
	return _depleted.has(resource.id)


func set_depleted(resource: PlacedResource, depleted: bool) -> void:
	if is_depleted(resource) == depleted:
		return
	var key := ResourceBatch.key_of(resource)
	var batch := _batches[key]
	var variant := resource.definition.variants[resource.variant]
	ResourceBatch.hide(batch.near, resource, variant.near, global_position, depleted)
	if variant.far != null:
		ResourceBatch.hide(batch.far, resource, variant.far, global_position, depleted)
	if _near.has(key):
		_near[key].multimesh.buffer = batch.near
	if _far.has(key):
		_far[key].multimesh.buffer = batch.far
	if depleted:
		_depleted[resource.id] = true
		if variant.depleted != null:
			var remains := MeshInstance3D.new()
			remains.mesh = variant.depleted.get_mesh()
			remains.visibility_range_end = 140.0
			add_child(remains)
			remains.global_transform = resource.transform * variant.depleted.local_transform()
			_remains[resource.id] = remains
	else:
		_depleted.erase(resource.id)
		if _remains.has(resource.id):
			_remains[resource.id].queue_free()
			_remains.erase(resource.id)
	if _body != null:
		_update_collider(resource)


func is_solid() -> bool:
	return _body != null


## Colliders exist only around the player.
func set_solid(solid: bool) -> void:
	if solid == (_body != null):
		return
	if not solid:
		_body.queue_free()
		_body = null
		for resource in resources:
			resource.shape_owner = -1
		return
	_body = StaticBody3D.new()
	_body.collision_layer = GameLayers.SCENERY
	_body.collision_mask = 0
	# Filled before it joins the world, so physics builds the whole body once.
	for resource in resources:
		_update_collider(resource)
	add_child(_body)


func _draw_batches(keys: Array) -> void:
	for key: String in keys:
		var batch := _batches[key]
		var definition := batch.definition
		var variant := definition.variants[batch.variant]
		_near[key] = ResourceBatch.instance(batch.near, variant.near.get_mesh())
		_near[key].visibility_range_end = definition.near_distance
		_near[key].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if definition.casts_shadow \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_near[key])
		if variant.far != null:
			_far[key] = ResourceBatch.instance(batch.far, variant.far.get_mesh())
			_far[key].visibility_range_begin = definition.near_distance
			_far[key].visibility_range_end = definition.far_distance
			add_child(_far[key])


func _update_collider(resource: PlacedResource) -> void:
	if not resource.definition.has_collider():
		return
	var wanted := not is_depleted(resource)
	if wanted and resource.shape_owner < 0:
		resource.shape_owner = _body.create_shape_owner(_body)
		var turned := Transform3D(resource.transform.basis.orthonormalized(), resource.transform.origin - global_position)
		turned.origin += _shapes.offset_for(resource)
		_body.shape_owner_set_transform(resource.shape_owner, turned)
		_body.shape_owner_add_shape(resource.shape_owner, _shapes.shape_for(resource))
	elif not wanted and resource.shape_owner >= 0:
		_body.remove_shape_owner(resource.shape_owner)
		resource.shape_owner = -1
