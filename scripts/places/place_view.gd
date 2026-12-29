class_name PlaceView
extends Node3D
## Draws one place with what can be found there.

## Middle of the pictures over the floor of a cave.
const PAINTED_AT := 1.45
const CAVES := "res://assets/places/caves.glb"
const PLACES := "res://assets/places/places.glb"
const SEEN_TO := 320.0
const CAVE_ROCK := preload("res://materials/cave_rock.tres")
const PAINTINGS: Array[Texture2D] = [preload("res://assets/places/painting_herd.png"), preload("res://assets/places/painting_hands.png"), preload("res://assets/places/painting_hands.png")]
## Pictures lie on walls only and not on people in front of them.
const WALLS := 1 << 11

var place: Place

var _field: PlaceField
var _body: StaticBody3D
var _barrier: StaticBody3D
var _finds: Dictionary[PlacedFind, MeshInstance3D] = {}
static var _shapes: Dictionary[String, Shape3D] = {}
static var _models: Dictionary[String, Mesh] = {}


func setup(p_place: Place, field: PlaceField) -> void:
	place = p_place
	_field = field
	name = String(place.id).replace(":", "_")
	var cave := place.definition.cave
	if cave != null:
		var rock := _draw(model_in(CAVES, cave.id), place.frame)
		# Sunlight must not come through walls that are only seen from inside.
		rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		for prop in cave.props:
			_draw(model_in(PLACES, "mine_frame"), _prop_at(prop))
		if not cave.pools.is_empty():
			_add_pools(cave)
		rock.layers |= WALLS
		for spot: Vector4 in cave.spots.get(&"painting", PackedVector4Array()):
			_paint_walls(cave, spot)
	for piece in place.definition.pieces:
		_draw(model_in(PLACES, piece.model), _piece_at(piece))
	show_finds()


## Returns whether anything had to be done.
func set_solid(solid: bool) -> bool:
	if solid == (_body != null):
		return false
	if not solid:
		_body.queue_free()
		_body = null
		_barrier.queue_free()
		_barrier = null
		return true
	_body = StaticBody3D.new()
	_body.collision_layer = GameLayers.SCENERY
	_body.collision_mask = 0
	_barrier = Barrier.body()
	var cave := place.definition.cave
	if cave != null:
		_add_shape(solid_in(CAVES, cave.id), place.frame)
		for prop in cave.props:
			_add_shape(solid_in(PLACES, "mine_frame"), _prop_at(prop))
	for piece in place.definition.pieces:
		_add_shape(solid_in(PLACES, piece.model), _piece_at(piece))
	for placed in _field.finds_at(place):
		if placed.find.kind == PlaceFind.Kind.CONTAINER and placed.find.is_solid:
			var around := model_in(PLACES, placed.find.closed.mesh_name).get_aabb()
			var middle := placed.transform * Transform3D(Basis.IDENTITY, Vector3(around.get_center().x, 0.0, around.get_center().z))
			var box := BoxShape3D.new()
			box.size = around.size
			_add_shape(box, middle.translated_local(Vector3.UP * around.get_center().y))
			var outline := CollisionShape3D.new()
			outline.shape = Barrier.over_box(Vector2(around.size.x, around.size.z))
			outline.transform = middle
			_barrier.add_child(outline)
		elif placed.resource != null:
			_add_shape(solid_in(PLACES, placed.find.resource.variants[0].near.mesh_name), placed.transform)
	add_child(_body)
	add_child(_barrier)
	return true


## Closed or open, there or taken, full of ore or empty.
func show_finds() -> void:
	for placed in _field.finds_at(place):
		var look: VisualSource
		if placed.resource != null:
			var variant := placed.resource.definition.variants[0]
			look = variant.depleted if _field.world.is_harvested(placed.resource) else variant.near
		elif _field.is_there(placed):
			look = placed.find.closed
		else:
			look = placed.find.opened
		var mesh := look.get_mesh() if look != null else null
		if not _finds.has(placed):
			_finds[placed] = _draw(mesh, placed.transform)
		elif _finds[placed].mesh != _worn(mesh):
			_dress(_finds[placed], mesh)


func _piece_at(piece: PlacePiece) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, place.yaw() + piece.turn).scaled(Vector3.ONE * piece.scale), place.on_ground(piece.at, _field.world, piece.is_level))


func _prop_at(prop: Vector4) -> Transform3D:
	return place.frame * Transform3D(Basis(Vector3.UP, prop.w), Vector3(prop.x, prop.y, prop.z))


func _draw(mesh: Mesh, at: Transform3D) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.transform = at
	instance.visibility_range_end = SEEN_TO
	_dress(instance, mesh)
	add_child(instance)
	return instance


## Rain and snow fall on what stands outside. Rock has a shader of its own.
func _dress(instance: MeshInstance3D, mesh: Mesh) -> void:
	instance.mesh = _worn(mesh)
	if mesh == null:
		return
	for i in mesh.get_surface_count():
		var look := mesh.surface_get_material(i)
		if look != null and look.resource_name == "cave_rock":
			instance.set_surface_override_material(i, CAVE_ROCK)


func _worn(mesh: Mesh) -> Mesh:
	return mesh if mesh == null or place.definition.cave != null else Weathered.of(mesh)


func _add_shape(shape: Shape3D, at: Transform3D) -> void:
	var owner_ := CollisionShape3D.new()
	owner_.shape = shape
	owner_.transform = at
	_body.add_child(owner_)


## Three pictures on the walls around a spot: ahead and on both sides.
func _paint_walls(cave: CaveShape, spot: Vector4) -> void:
	for i in PAINTINGS.size():
		var way := Vector3(0.0, 0.0, -1.0).rotated(Vector3.UP, spot.w + [0.0, 1.35, -1.35][i])
		var eye := Vector3(spot.x, spot.y + PAINTED_AT, spot.z)
		var far := 0.5
		while far < 9.0 and cave.holds(eye + way * far, 0.0):
			far += 0.1
		var picture := Decal.new()
		picture.texture_albedo = PAINTINGS[i]
		picture.size = Vector3(3.6, 2.4, 2.25)
		picture.cull_mask = WALLS
		picture.normal_fade = 0.25
		picture.distance_fade_enabled = true
		picture.distance_fade_begin = 30.0
		picture.distance_fade_length = 6.0
		# A picture is thrown along its Y axis, away from who looks at it.
		picture.transform = place.frame * Transform3D(Basis(way.cross(Vector3.UP), -way, Vector3.DOWN), eye + way * far)
		add_child(picture)


func _add_pools(cave: CaveShape) -> void:
	for pool in cave.pools:
		var water := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = pool.w
		disc.bottom_radius = pool.w
		disc.height = 0.01
		disc.cap_bottom = false
		disc.radial_segments = 28
		water.mesh = disc
		water.material_override = preload("res://materials/cave_pool.tres")
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		water.transform = place.frame * Transform3D(Basis.IDENTITY, Vector3(pool.x, pool.y, pool.z))
		add_child(water)


## Reads the models and works out the solid shapes while the game is loading. Later, near a
## cave, that would be a hitch.
static func prepare(definitions: Array[PlaceDefinition]) -> void:
	for definition in definitions:
		if definition.cave != null:
			solid_in(CAVES, definition.cave.id)
			if not definition.cave.props.is_empty():
				solid_in(PLACES, "mine_frame")
		for piece in definition.pieces:
			solid_in(PLACES, piece.model)
			Weathered.of(model_in(PLACES, piece.model))
		for find in definition.finds:
			if find.resource != null:
				solid_in(PLACES, find.resource.variants[0].near.mesh_name)


## One mesh of a file with many. Kept, because places share them.
static func model_in(file: String, model: String) -> Mesh:
	var key := file + "/" + model
	if not _models.has(key):
		var root := (load(file) as PackedScene).instantiate()
		for child in root.find_children("*", "MeshInstance3D", true, false):
			_models[file + "/" + String(child.name)] = (child as MeshInstance3D).mesh
		root.free()
	return _models.get(key)


## What the feet touch: a simpler model made for it, or the model itself.
static func solid_in(file: String, model: String) -> Shape3D:
	var key := file + "/" + model
	if not _shapes.has(key):
		var simple := model_in(file, model + "_solid")
		_shapes[key] = (simple if simple != null else model_in(file, model)).create_trimesh_shape()
	return _shapes[key]
