class_name BuildingView
extends Node3D
## Draws one building and makes it solid. Equal parts are drawn together, and only the
## kinds that changed are drawn anew.

const SEEN_TO := 300.0
const DOOR_ANGLE := deg_to_rad(104.0)
const DOOR_SECONDS := 0.35
const WAY_RIGHT := 1
const WAY_LEFT := 2
const WAY_FRONT := 4
const WAY_BACK := 8
const HINGE := Vector3(-0.5, 0.0, 0.0)

var building: Building

var _batches: Dictionary[VisualSource, MultiMeshInstance3D] = {}
var _drawn: Dictionary[VisualSource, Array] = {}
var _doors: Dictionary[PlacedPart, Node3D] = {}
var _body: StaticBody3D
var _owners: Dictionary[PlacedPart, PackedInt32Array] = {}
var _parts_by_owner: Dictionary[int, PlacedPart] = {}
## Parts whose logs and boards are still flying in.
var _rising: Dictionary[PlacedPart, Assembling] = {}


func setup(p_building: Building) -> void:
	building = p_building
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	transform = building.frame
	building.changed.connect(refresh)
	refresh()


func is_solid() -> bool:
	return _body != null


## Colliders exist only around the player.
func set_solid(solid: bool) -> void:
	if solid == is_solid():
		return
	if solid:
		_body = _new_body()
		# Filled before it joins the world, so physics builds the whole body once.
		_match_solids()
		add_child(_body)
	else:
		_body.queue_free()
		_body = null
		_owners.clear()
		_parts_by_owner.clear()
	for door in _doors:
		_set_door_solid(_doors[door], door, solid)


## The part that a physics query found, from its body and shape.
func part_of(body: Object, shape: int) -> PlacedPart:
	if body == _body:
		return _parts_by_owner.get(_body.shape_find_owner(shape))
	for door in _doors:
		if _doors[door].is_ancestor_of(body as Node):
			return door
	return null


## Shows a new part being put together. It is solid from the start.
func assemble(placed: PlacedPart) -> void:
	if DisplayServer.get_name() == "headless" or placed.part.visual == null or placed.part.layer == BuildingPart.Layer.DOOR:
		return
	var rising := Assembling.create(placed.visual().get_matt_mesh(), placed.transform() * placed.visual().local_transform())
	_rising[placed] = rising
	add_child(rising)
	rising.done.connect(func() -> void:
		_rising.erase(placed)
		refresh())
	refresh()


func refresh() -> void:
	if not _rising.is_empty():
		var standing := building.parts()
		for placed: PlacedPart in _rising.keys():
			if placed not in standing:
				_rising[placed].queue_free()
				_rising.erase(placed)
	if DisplayServer.get_name() != "headless":
		var wanted := _wanted_models()
		var roofing: Dictionary[VisualSource, bool] = {}
		for placed in building.parts():
			if placed.part.layer == BuildingPart.Layer.ROOF:
				for source: VisualSource in [placed.visual(), placed.part.side_trim, placed.part.top_trim, placed.part.top_end, placed.part.peak_trim]:
					roofing[source] = true
		for source: VisualSource in _batches.keys():
			if not wanted.has(source):
				_batches[source].queue_free()
				_batches.erase(source)
				_drawn.erase(source)
		for source: VisualSource in wanted:
			if _drawn.get(source) != wanted[source]:
				_draw(source, wanted[source], roofing.has(source))
				_drawn[source] = wanted[source]
	_match_doors()
	if _body != null:
		_match_solids()


## Every model with the places it stands at.
func _wanted_models() -> Dictionary[VisualSource, Array]:
	var wanted: Dictionary[VisualSource, Array] = {}
	var posts: Dictionary[Vector3, bool] = {}
	var ways := _wall_ways()
	for placed in building.parts():
		var part := placed.part
		if part.layer == BuildingPart.Layer.DOOR:
			continue
		var at := placed.transform()
		if not _rising.has(placed):
			_want(wanted, placed.visual(), at)
		if part.post != null:
			for i in 2:
				var end := BuildingGrid.corner(BuildingGrid.ends(placed.at)[i]) + Vector3.UP * (placed.ends[i] if part.follows_ground else 0.0)
				for step in maxi(part.steps_high, 1):
					var spot := end + Vector3.UP * step * BuildingGrid.STEP
					# Exactly two walls in one line.
					if part.post_ends_only and ways[spot] in [WAY_RIGHT | WAY_LEFT, WAY_FRONT | WAY_BACK]:
						continue
					if not posts.has(spot):
						posts[spot] = true
						_want(wanted, part.post, Transform3D(Basis.IDENTITY, spot))
		if part.layer == BuildingPart.Layer.ROOF:
			_want_trims(wanted, placed)
	return wanted


## Finishes a roof wherever no other one goes on: at its sides and along its top.
func _want_trims(wanted: Dictionary[VisualSource, Array], placed: PlacedPart) -> void:
	var part := placed.part
	var form := placed.form()
	var middle := BuildingGrid.cell_centre(placed.cell())
	for way in 4:
		var look := RoofForm.edge(form, way)
		if look == RoofForm.Edge.LOW:
			continue
		if look == RoofForm.Edge.HIGH:
			var above := building.roof_at(BuildingGrid.ahead(placed.cell(), way, 1))
			if part.top_trim != null and (above == null or RoofForm.edge(above.form(), way + 2) != RoofForm.Edge.LOW):
				var turn := Basis(Vector3.UP, way * PI * 0.5)
				_want(wanted, part.top_trim, Transform3D(turn, middle))
				for side: int in [way + 1, way + 3]:
					var next := building.roof_at(BuildingGrid.ahead(placed.cell(), side % 4))
					if part.top_end != null and RoofForm.edge(form, side) != RoofForm.Edge.LOW and (next == null or not RoofForm.meets(form, side % 4, next.form())):
						var past := BuildingGrid.DIRECTIONS[side % 4]
						_want(wanted, part.top_end, Transform3D(turn, middle + Vector3(past.x, 0.0, past.y) * (BuildingGrid.CELL * 0.5 + 0.11)))
			continue
		var beside := building.roof_at(BuildingGrid.ahead(placed.cell(), way))
		if beside != null and RoofForm.meets(form, way, beside.form()):
			continue
		var out := BuildingGrid.DIRECTIONS[way]
		var at := middle + Vector3(out.x, 0.0, out.y) * (BuildingGrid.CELL * 0.5 + 0.11)
		if look == RoofForm.Edge.PEAK:
			if part.peak_trim != null:
				_want(wanted, part.peak_trim, Transform3D(Basis(Vector3.UP, (way + 1) * PI * 0.5), at))
		elif part.side_trim != null:
			_want(wanted, part.side_trim, Transform3D(Basis(Vector3.UP, (way + (1 if look == RoofForm.Edge.RISING else 3)) * PI * 0.5), at))


## The directions in which walls lead away from every spot a post could stand at.
func _wall_ways() -> Dictionary[Vector3, int]:
	var ways: Dictionary[Vector3, int] = {}
	for placed in building.parts():
		if placed.part.post == null:
			continue
		for i in 2:
			var way := (WAY_RIGHT if i == 0 else WAY_LEFT) if placed.at.w == 0 else (WAY_FRONT if i == 0 else WAY_BACK)
			var end := BuildingGrid.corner(BuildingGrid.ends(placed.at)[i]) + Vector3.UP * (placed.ends[i] if placed.part.follows_ground else 0.0)
			for step in maxi(placed.part.steps_high, 1):
				var spot := end + Vector3.UP * step * BuildingGrid.STEP
				ways[spot] = ways.get(spot, 0) | way
	return ways


func _want(wanted: Dictionary[VisualSource, Array], source: VisualSource, at: Transform3D) -> void:
	if not wanted.has(source):
		wanted[source] = []
	wanted[source].append(at * source.local_transform())


func _draw(source: VisualSource, places: Array, is_outside: bool) -> void:
	if not _batches.has(source):
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = MultiMesh.new()
		batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		batch.multimesh.mesh = Weathered.of(source.get_matt_mesh()) if is_outside else source.get_matt_mesh()
		batch.visibility_range_end = SEEN_TO
		add_child(batch)
		_batches[source] = batch
	var all := _batches[source].multimesh
	all.instance_count = places.size()
	for i in places.size():
		all.set_instance_transform(i, places[i])


func _match_solids() -> void:
	var standing: Dictionary[PlacedPart, bool] = {}
	for placed in building.parts():
		standing[placed] = true
		if not _owners.has(placed) and placed.part.layer != BuildingPart.Layer.DOOR:
			var ids := PackedInt32Array()
			# Each box has its own place, so each gets its own owner.
			for shape: Array in PartShapes.at_place(placed):
				var id := _body.create_shape_owner(_body)
				_body.shape_owner_set_transform(id, shape[1])
				_body.shape_owner_add_shape(id, shape[0])
				_parts_by_owner[id] = placed
				ids.append(id)
			_owners[placed] = ids
	for placed: PlacedPart in _owners.keys():
		if not standing.has(placed):
			for id in _owners[placed]:
				_body.remove_shape_owner(id)
				_parts_by_owner.erase(id)
			_owners.erase(placed)


func _match_doors() -> void:
	var standing: Dictionary[PlacedPart, bool] = {}
	for placed in building.parts():
		if placed.part.layer != BuildingPart.Layer.DOOR:
			continue
		standing[placed] = true
		var angle := DOOR_ANGLE * placed.swing
		if not _doors.has(placed):
			_doors[placed] = _new_door(placed)
			(_doors[placed].get_child(0) as Node3D).rotation.y = angle
		else:
			var leaf := _doors[placed].get_child(0) as Node3D
			if not is_equal_approx(leaf.get_meta(&"angle", 0.0), angle):
				create_tween().tween_property(leaf, "rotation:y", angle, DOOR_SECONDS).set_trans(Tween.TRANS_SINE)
			_place_door_shape(_doors[placed], angle)
		(_doors[placed].get_child(0) as Node3D).set_meta(&"angle", angle)
	for placed: PlacedPart in _doors.keys():
		if not standing.has(placed):
			_doors[placed].queue_free()
			_doors.erase(placed)


func _new_door(placed: PlacedPart) -> Node3D:
	var hinge := Node3D.new()
	add_child(hinge)
	hinge.transform = placed.transform() * Transform3D(Basis.IDENTITY, HINGE)
	var leaf := MeshInstance3D.new()
	leaf.mesh = placed.part.visual.get_matt_mesh()
	leaf.visibility_range_end = SEEN_TO * 0.6
	hinge.add_child(leaf)
	_set_door_solid(hinge, placed, is_solid())
	return hinge


func _set_door_solid(hinge: Node3D, placed: PlacedPart, solid: bool) -> void:
	if hinge.get_child_count() > 1:
		hinge.get_child(1).queue_free()
		hinge.remove_child(hinge.get_child(1))
	if not solid:
		return
	var body := _new_body()
	for shape: Array in PartShapes.of(placed.part):
		var outline := CollisionShape3D.new()
		outline.shape = shape[0]
		outline.transform = shape[1]
		body.add_child(outline)
	hinge.add_child(body)
	_place_door_shape(hinge, DOOR_ANGLE * placed.swing)


func _place_door_shape(hinge: Node3D, angle: float) -> void:
	if hinge.get_child_count() > 1:
		(hinge.get_child(1) as Node3D).rotation.y = angle


func _new_body() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = GameLayers.SCENERY
	body.collision_mask = 0
	return body
