class_name ResourceChunk
extends Node3D
## Draws and collides the resources of one terrain chunk. Each kind and look is
## one batch, so thousands of trees cost only a few draw calls.

var resources: Array[PlacedResource] = []

var _near: Dictionary[String, MultiMeshInstance3D] = {}
var _far: Dictionary[String, MultiMeshInstance3D] = {}
var _remains: Dictionary[StringName, MeshInstance3D] = {}
var _depleted: Dictionary[StringName, bool] = {}
var _body: StaticBody3D
var _shapes: ColliderShapes


func setup(placed: Array[PlacedResource], shapes: ColliderShapes) -> void:
	resources = placed
	_shapes = shapes
	var groups: Dictionary[String, Array] = {}
	for resource in resources:
		var key := _key(resource)
		if not groups.has(key):
			groups[key] = []
		resource.batch_index = groups[key].size()
		groups[key].append(resource)
	for key in groups:
		var first: PlacedResource = groups[key][0]
		var definition := first.definition
		var variant := definition.variants[first.variant]
		_near[key] = _make_batch(groups[key], variant.near)
		_near[key].visibility_range_end = definition.near_distance
		_near[key].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if definition.casts_shadow \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if variant.far != null:
			_far[key] = _make_batch(groups[key], variant.far)
			_far[key].visibility_range_begin = definition.near_distance
			_far[key].visibility_range_end = definition.far_distance


func is_depleted(resource: PlacedResource) -> bool:
	return _depleted.has(resource.id)


func set_depleted(resource: PlacedResource, depleted: bool) -> void:
	if is_depleted(resource) == depleted:
		return
	var key := _key(resource)
	var variant := resource.definition.variants[resource.variant]
	var shown := Vector3.ZERO if depleted else Vector3.ONE
	_place(_near[key], resource, variant.near, shown)
	if _far.has(key):
		_place(_far[key], resource, variant.far, shown)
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


func set_shadows(enabled: bool) -> void:
	for key in _near:
		if enabled == (_near[key].cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF):
			_near[key].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if enabled \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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


func _make_batch(group: Array, source: VisualSource) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = source.get_mesh()
	batch.instance_count = group.size()
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = batch
	add_child(instance)
	for resource: PlacedResource in group:
		_place(instance, resource, source, Vector3.ONE)
	return instance


func _place(instance: MultiMeshInstance3D, resource: PlacedResource, source: VisualSource, shown: Vector3) -> void:
	var placement := resource.transform * source.local_transform()
	placement.origin -= global_position
	placement.basis = placement.basis.scaled(shown)
	instance.multimesh.set_instance_transform(resource.batch_index, placement)


static func _key(resource: PlacedResource) -> String:
	return "%s/%d" % [resource.definition.id, resource.variant]
