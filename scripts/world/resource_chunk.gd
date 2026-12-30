class_name ResourceChunk
extends Node3D
## Draws and collides the resources of one terrain chunk. Each kind and look is
## one batch, so thousands of trees cost only a few draw calls.

## Batches added per step, so that a chunk full of life arrives over several frames.
const BATCHES_PER_STEP := 8

var resources: Array[PlacedResource] = []
## Where something was built.
var cover: GroundCover
var season := Calendar.Season.SPRING:
	set(value):
		var before := season
		season = value
		for resource in resources:
			if resource.definition.is_bare_in(before) != resource.definition.is_bare_in(value):
				_show(resource)

var _batches: Dictionary[String, ResourceBatch] = {}
var _near: Dictionary[String, MultiMeshInstance3D] = {}
var _far: Dictionary[String, MultiMeshInstance3D] = {}
## Only in chunks right around the eyes.
var _close: Dictionary[String, MultiMeshInstance3D] = {}
## Where the eyes were, inside this chunk, when the models were last chosen.
var _seen_from := Vector2.INF
var _remains: Dictionary[StringName, MeshInstance3D] = {}
var _depleted: Dictionary[StringName, bool] = {}
## Depleted or built over.
var _hidden: Dictionary[StringName, bool] = {}
var _body: StaticBody3D
var _shapes: ColliderShapes


func setup(placed: Array[PlacedResource], batches: Dictionary[String, ResourceBatch], shapes: ColliderShapes) -> void:
	resources = placed
	_batches = batches
	_shapes = shapes
	for resource in resources:
		if resource.definition.is_bare_in(season):
			_show(resource)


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
	if depleted:
		_depleted[resource.id] = true
	else:
		_depleted.erase(resource.id)
	_show(resource)


## Looks again at what is hidden under something that was built.
func refresh_cover(area: Rect2) -> void:
	for resource in resources:
		if area.has_point(Vector2(resource.transform.origin.x, resource.transform.origin.z)):
			_show(resource)


## Everything goes up and down with the ground it stands on.
func reshape(ground: TerrainChunk) -> void:
	var touched: Dictionary[String, bool] = {}
	for resource in resources:
		var spot := resource.transform.origin - global_position
		var rise := ground.rise_at(spot.x, spot.z)
		if is_equal_approx(rise, resource.rise):
			continue
		resource.transform.origin.y += rise - resource.rise
		resource.rise = rise
		var key := ResourceBatch.key_of(resource)
		var variant := resource.definition.variants[resource.variant]
		var is_hidden := _hidden.has(resource.id)
		ResourceBatch.hide(_batches[key].near, resource, variant.near, global_position, is_hidden)
		if variant.far != null:
			ResourceBatch.hide(_batches[key].far, resource, variant.far, global_position, is_hidden)
		touched[key] = true
		if _remains.has(resource.id):
			_remains[resource.id].global_transform = resource.transform * variant.depleted.local_transform()
		if resource.shape_owner >= 0:
			_body.shape_owner_set_transform(resource.shape_owner, _collider_place(resource))
	for key in touched:
		_refill(key)


func _show(resource: PlacedResource) -> void:
	var covered := cover != null and cover.covers(Vector2(resource.transform.origin.x, resource.transform.origin.z))
	var variant := resource.definition.variants[resource.variant]
	var is_bare := is_depleted(resource) or (variant.depleted != null and resource.definition.is_bare_in(season))
	var hidden := covered or is_bare
	if hidden != _hidden.has(resource.id):
		var key := ResourceBatch.key_of(resource)
		var batch := _batches[key]
		ResourceBatch.hide(batch.near, resource, variant.near, global_position, hidden)
		if variant.far != null:
			ResourceBatch.hide(batch.far, resource, variant.far, global_position, hidden)
		_refill(key)
		if hidden:
			_hidden[resource.id] = true
		else:
			_hidden.erase(resource.id)
	var leaves_remains := is_bare and not covered and variant.depleted != null
	if leaves_remains and not _remains.has(resource.id):
		var remains := MeshInstance3D.new()
		remains.mesh = _outdoors(resource.definition, variant.depleted.get_mesh())
		remains.visibility_range_end = 140.0
		add_child(remains)
		remains.global_transform = resource.transform * variant.depleted.local_transform()
		_remains[resource.id] = remains
	elif not leaves_remains and _remains.has(resource.id):
		_remains[resource.id].queue_free()
		_remains.erase(resource.id)
	if _body != null:
		_update_collider(resource)


## Chooses the models of the trees anew when the eyes have moved.
func look_from(eye: Vector3) -> void:
	var here := Vector2(eye.x - global_position.x, eye.z - global_position.z)
	if _seen_from.is_finite() and here.distance_to(_seen_from) < TreeSteps.SLACK * 0.75:
		return
	_seen_from = here
	for key in _far:
		_refill(key)


## Chooses again even where nobody moved, because the quality is another one.
func forget_view() -> void:
	_seen_from = Vector2.INF


## How many trees of each model are drawn: close, near, far.
func shown() -> Vector3i:
	var count := Vector3i.ZERO
	for key in _far:
		count += Vector3i(_drawn(_close.get(key)), _drawn(_near[key]), _drawn(_far[key]))
	return count


func _drawn(trees: MultiMeshInstance3D) -> int:
	return trees.multimesh.instance_count if trees != null and trees.visible and trees.multimesh != null else 0


func _refill(key: String) -> void:
	if not _near.has(key):
		return
	var batch := _batches[key]
	if not _far.has(key):
		_near[key].multimesh.buffer = batch.near
		return
	var reach := batch.definition.near_distance
	_fill(_near[key], batch.near, TreeSteps.Level.NEAR, reach)
	_fill(_far[key], batch.far, TreeSteps.Level.FAR, reach)
	var close := batch.definition.variants[batch.variant].close
	if close == null:
		return
	var is_close := TreeSteps.close_reach > 0.0 and TreeSteps.span(_seen_from, _square()).x < TreeSteps.close_reach + TreeSteps.SLACK
	if is_close and not _close.has(key):
		_close[key] = MultiMeshInstance3D.new()
		_close[key].multimesh = ResourceBatch.empty(Weathered.of(close.get_mesh(), true))
		_close[key].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_close[key])
	if _close.has(key):
		_fill(_close[key], batch.near, TreeSteps.Level.CLOSE, reach)


func _fill(trees: MultiMeshInstance3D, rows: PackedFloat32Array, level: TreeSteps.Level, reach: float) -> void:
	var span := TreeSteps.span(_seen_from, _square()) if _seen_from.is_finite() else Vector2(INF, INF)
	var chosen := rows
	if level == TreeSteps.Level.CLOSE:
		chosen = TreeSteps.pick(rows, ResourceBatch.STRIDE, _seen_from, level, reach)
		# The rows are those of the near model.
		for at in range(14, chosen.size(), ResourceBatch.STRIDE):
			chosen[at] = level
	elif not TreeSteps.needs(level, span.x, reach) and not TreeSteps.needs(level, span.y, reach):
		chosen = PackedFloat32Array()
	elif not (TreeSteps.needs(level, span.x, reach) and TreeSteps.needs(level, span.y, reach)):
		chosen = TreeSteps.pick(rows, ResourceBatch.STRIDE, _seen_from, level, reach)
	ResourceBatch.fill(trees.multimesh, chosen)
	trees.visible = not chosen.is_empty()


## The ground of this chunk, and a little more, because crowns reach over its edge.
func _square() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2.ONE * TerrainChunk.SIZE)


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
		var is_tree := variant.far != null
		_near[key] = ResourceBatch.instance(batch.near, _outdoors(definition, variant.near.get_mesh(), is_tree))
		if not is_tree:
			_near[key].visibility_range_end = definition.near_distance
		_near[key].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if definition.casts_shadow \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_near[key])
		if is_tree:
			_far[key] = ResourceBatch.instance(batch.far, Weathered.of(variant.far.get_mesh(), true))
			_far[key].visibility_range_end = definition.far_distance
			add_child(_far[key])
			_refill(key)


## Rain and snow do not reach what grows under water.
static func _outdoors(definition: ResourceDefinition, mesh: Mesh, dissolves: bool = false) -> Mesh:
	return mesh if definition.is_under_water() else Weathered.of(mesh, dissolves)


func _update_collider(resource: PlacedResource) -> void:
	if not resource.definition.has_collider():
		return
	var wanted := not _hidden.has(resource.id)
	if wanted and resource.shape_owner < 0:
		resource.shape_owner = _body.create_shape_owner(_body)
		_body.shape_owner_set_transform(resource.shape_owner, _collider_place(resource))
		_body.shape_owner_add_shape(resource.shape_owner, _shapes.shape_for(resource))
	elif not wanted and resource.shape_owner >= 0:
		_body.remove_shape_owner(resource.shape_owner)
		resource.shape_owner = -1


func _collider_place(resource: PlacedResource) -> Transform3D:
	return Transform3D(resource.transform.basis.orthonormalized(), resource.transform.origin - global_position + _shapes.offset_for(resource))
