extends TestCase
## Compares what is seen with what is solid, for everything that stands in the world.
## Somebody walks around each thing and into every gap that lets a body through. Nowhere may
## something that is seen go through the middle of that body.

## Leaves and branches give way, as they do outside.
const GIVES_WAY: Array[String] = ["alder", "berry_bush", "fern", "fir", "nettles", "reeds", "shrub", "dead_tree", "fallen_branch", "loose_stone", "mussel_bed", "seaweed", "kelp", "pondweed"]
## Flat things that one walks over, and stairs, which one walks up.
const WALKED_ON: Array[String] = ["stairs", "garden_bed", "bedroll", "reed_mat", "cold_fire"]
const SEEN := 1 << 20
const STEP := 0.1
## Square metres that may be wrong: the edge of a round thing with a square outline.
const ROUGHLY := 0.06

var _root: Node3D
var _spots: Array[Array] = []


func test_nobody_can_stand_inside_furniture_and_building_parts() -> void:
	for part in BuildingField.load_parts():
		_add(part.id, [[part.visual.get_mesh(), part.visual.local_transform()]], PartShapes.of(part))
	for definition in StationField.load_definitions():
		var station := Station.new()
		_put(station)
		station.setup(StationState.new(definition, Session.recipes))
		_spots.append([definition.id, station.position, _show(definition.visual.get_mesh(), definition.visual.local_transform(), station.position)])
	await _walk_around_all()


func test_nobody_can_stand_inside_trees_and_rocks() -> void:
	var shapes := ColliderShapes.new()
	for definition in GameWorld.load_definitions():
		for i in definition.variants.size():
			var one := PlacedResource.new()
			one.definition = definition
			one.variant = i
			one.scale = 1.0
			var look := definition.variants[i].near
			_add("%s" % definition.id, [[look.get_mesh(), look.local_transform()]],
				[[shapes.shape_for(one), Transform3D(Basis.IDENTITY, shapes.offset_for(one))]] if definition.has_collider() else [])
	await _walk_around_all()


func test_nobody_can_stand_inside_what_others_left_behind() -> void:
	var seen: Dictionary[String, bool] = {}
	for file in ResourceLoader.list_directory("res://data/places"):
		if not file.ends_with(".tres"):
			continue
		for piece in (load("res://data/places/" + file) as PlaceDefinition).pieces:
			if not seen.has(piece.model):
				seen[piece.model] = true
				_add(piece.model, [[PlaceView.model_in(PlaceView.PLACES, piece.model), Transform3D.IDENTITY]], [[PlaceView.solid_in(PlaceView.PLACES, piece.model), Transform3D.IDENTITY]])
	check(seen.size() > 15, "%d kinds of things" % seen.size())
	await _walk_around_all()


func after_each() -> void:
	if is_instance_valid(_root):
		_root.queue_free()
		await tree.process_frame


func _put(node: Node3D) -> void:
	if _root == null:
		_root = Node3D.new()
		tree.root.add_child(_root)
	node.position = Vector3(_spots.size() * 40.0, 900.0, 0.0)
	_root.add_child(node)


func _add(title: String, looks: Array, shapes: Array) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = GameLayers.SCENERY
	for shape: Array in shapes:
		var outline := CollisionShape3D.new()
		outline.shape = shape[0]
		outline.transform = shape[1]
		body.add_child(outline)
	_put(body)
	_spots.append([title, body.position, _show(looks[0][0], looks[0][1], body.position)])


## Makes a model felt by rays of a layer of its own. Returns the space it takes up.
func _show(mesh: Mesh, at: Transform3D, where: Vector3) -> AABB:
	var faces := mesh.get_faces()
	for i in faces.size():
		faces[i] = at * faces[i]
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	var body := StaticBody3D.new()
	body.collision_layer = SEEN
	var outline := CollisionShape3D.new()
	outline.shape = shape
	body.add_child(outline)
	body.position = where
	_root.add_child(body)
	return at * mesh.get_aabb()


func _walk_around_all() -> void:
	for i in 3:
		await tree.physics_frame
	for spot in _spots:
		var title: String = spot[0]
		var box: AABB = spot[2]
		if title in WALKED_ON:
			continue
		var wrong := _room_inside(spot[1], box)
		if title in GIVES_WAY:
			continue
		check(wrong <= ROUGHLY, "%s lets one stand inside it over %.2f square metres" % [title, wrong])


## Square metres where a body fits and yet something is seen inside it.
func _room_inside(at: Vector3, box: AABB) -> float:
	var space := _root.get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.26
	body.height = 1.28
	var core := CapsuleShape3D.new()
	core.radius = 0.1
	core.height = 1.0
	var fits := PhysicsShapeQueryParameters3D.new()
	fits.shape = body
	fits.collision_mask = GameLayers.SOLID | GameLayers.BARRIER
	var sees := PhysicsShapeQueryParameters3D.new()
	sees.shape = core
	sees.collision_mask = SEEN
	var low := Vector2(box.position.x, box.position.z) - Vector2.ONE * 0.5
	var many := Vector2i(((Vector2(box.size.x, box.size.z) + Vector2.ONE) / STEP).ceil())
	var been: Dictionary[Vector2i, bool] = {Vector2i.ZERO: true}
	var open: Array[Vector2i] = [Vector2i.ZERO]
	var wrong := 0
	while not open.is_empty():
		var here: Vector2i = open.pop_back()
		sees.transform = Transform3D(Basis.IDENTITY, at + Vector3(low.x + here.x * STEP, 1.05, low.y + here.y * STEP))
		wrong += int(not space.intersect_shape(sees, 1).is_empty())
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := here + way
			if been.has(next) or next.x < 0 or next.y < 0 or next.x > many.x or next.y > many.y:
				continue
			fits.transform = Transform3D(Basis.IDENTITY, at + Vector3(low.x + next.x * STEP, 1.09, low.y + next.y * STEP))
			if space.intersect_shape(fits, 1).is_empty():
				been[next] = true
				open.append(next)
	return wrong * STEP * STEP
