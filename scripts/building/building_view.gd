class_name BuildingView
extends Node3D
## Draws one building and makes it solid. Equal parts are drawn together, and only the
## kinds that changed are drawn anew.

const SEEN_TO := 300.0
const WAY_RIGHT := 1
const WAY_LEFT := 2
const WAY_FRONT := 4
const WAY_BACK := 8
const HINGE := Vector3(-0.5, 0.0, 0.0)
## Half the length of the hole for a window in a roof, along its slope.
const HATCH_LONG := 0.435
## Wear is shown in steps, so that nobody draws a house anew every hour.
const WEAR_STEP := 0.04
## So far a wall may stand up into the boards of the roof on it.
const UNDER_ROOF := 0.02

var building: Building

var room_light := RoomLight.new()

var _batches: Dictionary[VisualSource, MultiMeshInstance3D] = {}
var _drawn: Dictionary[VisualSource, Array] = {}
var _filling := WallFilling.new()
var _doors: Dictionary[PlacedPart, DoorLeaf] = {}
var _body: StaticBody3D
var _owners: Dictionary[PlacedPart, PackedInt32Array] = {}
var _parts_by_owner: Dictionary[int, PlacedPart] = {}
## Parts whose logs and boards are still flying in.
var _rising: Dictionary[PlacedPart, Array] = {}
## Posts that go down into the ground, with what each of them carries.
var _legs: Dictionary[Transform3D, PlacedPart] = {}
var _leg_owners: Dictionary[Transform3D, PackedInt32Array] = {}


func setup(p_building: Building) -> void:
	building = p_building
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	transform = building.frame
	building.changed.connect(refresh)
	building.worn.connect(func(_matters: bool) -> void: refresh())
	room_light.setup(building)
	add_child(room_light)
	add_child(_filling)
	refresh()


func is_solid() -> bool:
	return _body != null


## Colliders exist only around the player.
func set_solid(solid: bool) -> void:
	if solid == is_solid():
		return
	if solid:
		_body = new_body()
		# Filled before it joins the world, so physics builds the whole body once.
		_match_solids()
		add_child(_body)
	else:
		_body.queue_free()
		_body = null
		_owners.clear()
		_leg_owners.clear()
		_parts_by_owner.clear()
	for door in _doors:
		_doors[door].set_solid(solid)


## The part that a physics query found, from its body and shape.
func part_of(body: Object, shape: int) -> PlacedPart:
	if body == _body:
		return _parts_by_owner.get(_body.shape_find_owner(shape))
	for door in _doors:
		if _doors[door].is_ancestor_of(body as Node):
			return door
	return null


func leaf_of(door: PlacedPart) -> DoorLeaf:
	return _doors.get(door)


## Shows a new part being put together. It is solid from the start.
func assemble(placed: PlacedPart) -> void:
	if DisplayServer.get_name() == "headless" or placed.part.visual == null or placed.part.swings():
		return
	_rising[placed] = []
	for place in placed.models():
		var rising := Assembling.create(placed.visual().get_matt_mesh(), place * placed.visual().local_transform())
		_rising[placed].append(rising)
		add_child(rising)
	(_rising[placed][0] as Assembling).done.connect(func() -> void:
		_rising.erase(placed)
		refresh())
	refresh()


func refresh() -> void:
	if not _rising.is_empty():
		var standing := building.parts()
		for placed: PlacedPart in _rising.keys():
			if placed not in standing:
				for rising: Assembling in _rising[placed]:
					rising.queue_free()
				_rising.erase(placed)
	_legs = _find_legs()
	if DisplayServer.get_name() != "headless":
		var wanted := _wanted_models()
		var roofing: Dictionary[VisualSource, bool] = {}
		for placed in building.parts():
			if placed.part.layer in [BuildingPart.Layer.ROOF, BuildingPart.Layer.HATCH]:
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
		_filling.fill(building, _rising)
	_match_doors()
	if _body != null:
		_match_solids()


## What the shader is told about a part: how worn it is, half the length of the hole that a
## window in it takes, and a number of its own.
func _look_of(placed: PlacedPart) -> Color:
	var hole := 0.0
	if placed.part.layer == BuildingPart.Layer.ROOF and building.find(BuildingPart.Layer.HATCH, placed.at) != null:
		hole = HATCH_LONG / Vector2(BuildingGrid.CELL, BuildingGrid.STEP * placed.part.rise).length() * BuildingGrid.CELL
	return Color(1.0 - snappedf(placed.sound, WEAR_STEP), hole, float(hash(placed.at) & 0xff) / 255.0, 0.0)


## Every model with the places it stands at, and how it looks there.
func _wanted_models() -> Dictionary[VisualSource, Array]:
	var wanted: Dictionary[VisualSource, Array] = {}
	var posts: Dictionary[Vector3, bool] = {}
	var ways := _wall_ways()
	var eaves := _eaves()
	for placed in building.parts():
		var part := placed.part
		if part.layer == BuildingPart.Layer.DOOR:
			continue
		if not _rising.has(placed) and not part.is_gate:
			var look := _look_of(placed)
			var under := _half_cells(BuildingGrid.edge_centre(placed.at))
			if part.layer == BuildingPart.Layer.EDGE and eaves.has(under):
				look.a = part.steps_high * BuildingGrid.STEP - _reach_of(part.visual) * eaves[under] + UNDER_ROOF
			for place in placed.models():
				_want(wanted, placed.visual(), place, look)
			if part.end != null:
				_want(wanted, part.end, placed.end_place(), look)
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
						var look := _look_of(placed)
						var over := _half_cells(spot + Vector3.UP * BuildingGrid.STEP)
						if eaves.has(over):
							look.a = BuildingGrid.STEP - _reach_of(part.post) * eaves[over] + UNDER_ROOF
						_want(wanted, part.post, Transform3D(Basis.IDENTITY, spot), look)
		if part.layer == BuildingPart.Layer.ROOF:
			_want_trims(wanted, placed)
	for at in _legs:
		if not _rising.has(_legs[at]):
			_want(wanted, _legs[at].part.leg, at, _look_of(_legs[at]))
	return wanted


## Where the lower edge of a roof lies on a wall: the middle of the wall, both upper corners of it,
## and how steeply the roof comes down there.
func _eaves() -> Dictionary[Vector3i, float]:
	var found: Dictionary[Vector3i, float] = {}
	for roof in building.parts():
		if roof.part.layer != BuildingPart.Layer.ROOF:
			continue
		var steep := roof.part.rise * BuildingGrid.STEP / BuildingGrid.CELL
		for way in 4:
			if RoofForm.edge(roof.form(), way) != RoofForm.Edge.LOW:
				continue
			var above := BuildingGrid.edge(roof.cell(), way)
			for high in [1, 2]:
				var wall := building.find(BuildingPart.Layer.EDGE, above - Vector4i(0, high, 0, 0))
				if wall != null and wall.part.steps_high == high and not wall.part.is_gable:
					found[_half_cells(BuildingGrid.edge_centre(wall.at))] = steep
					for end in BuildingGrid.ends(above):
						found[_half_cells(BuildingGrid.corner(end))] = steep
	return found


## Corners and middles of walls as whole numbers, which can be compared.
static func _half_cells(at: Vector3) -> Vector3i:
	return Vector3i((at / Vector3(BuildingGrid.CELL * 0.5, BuildingGrid.STEP, BuildingGrid.CELL * 0.5)).round())


## How far a model reaches out from its middle.
static func _reach_of(source: VisualSource) -> float:
	var box := source.get_mesh().get_aabb()
	return maxf(-box.position.z, box.end.z)


## Where posts go down to the ground: once for corners that floors share, from the highest of
## them, and not from stairs that stand on a floor.
func _find_legs() -> Dictionary[Transform3D, PlacedPart]:
	var found: Dictionary[Transform3D, PlacedPart] = {}
	var tops: Dictionary[Vector2i, Transform3D] = {}
	for placed in building.parts():
		if placed.part.leg == null:
			continue
		if placed.part.layer == BuildingPart.Layer.STAIRS and building.floor_below(placed.transform().origin) != null:
			continue
		for at in placed.legs():
			if placed.part.layer == BuildingPart.Layer.FLOOR:
				var corner := Vector2i(roundi(at.origin.x / BuildingGrid.CELL), roundi(at.origin.z / BuildingGrid.CELL))
				if tops.has(corner):
					if tops[corner].origin.y >= at.origin.y:
						continue
					found.erase(tops[corner])
				tops[corner] = at
			found[at] = placed
	return found


## Finishes a roof wherever no other one goes on: at its sides and along its top.
func _want_trims(wanted: Dictionary[VisualSource, Array], placed: PlacedPart) -> void:
	var part := placed.part
	var form := placed.form()
	var middle := BuildingGrid.cell_centre(placed.cell())
	var worn := _look_of(placed)
	worn.g = 0.0
	for way in 4:
		var look := RoofForm.edge(form, way)
		if look == RoofForm.Edge.LOW:
			continue
		if look == RoofForm.Edge.HIGH:
			var above := building.roof_at(BuildingGrid.ahead(placed.cell(), way, part.rise))
			if part.top_trim != null and (above == null or RoofForm.edge(above.form(), way + 2) != RoofForm.Edge.LOW):
				var turn := Basis(Vector3.UP, way * PI * 0.5)
				_want(wanted, part.top_trim, Transform3D(turn, middle), worn)
				for side: int in [way + 1, way + 3]:
					var next := building.roof_at(BuildingGrid.ahead(placed.cell(), side % 4))
					if part.top_end != null and RoofForm.edge(form, side) != RoofForm.Edge.LOW and not _goes_on(placed, side % 4, next):
						var past := BuildingGrid.DIRECTIONS[side % 4]
						_want(wanted, part.top_end, Transform3D(turn, middle + Vector3(past.x, 0.0, past.y) * (BuildingGrid.CELL * 0.5 + 0.11)), worn)
			continue
		var beside := building.roof_at(BuildingGrid.ahead(placed.cell(), way))
		if _goes_on(placed, way, beside):
			continue
		var out := BuildingGrid.DIRECTIONS[way]
		var at := middle + Vector3(out.x, 0.0, out.y) * (BuildingGrid.CELL * 0.5 + 0.11)
		if look == RoofForm.Edge.PEAK:
			if part.peak_trim != null:
				_want(wanted, part.peak_trim, Transform3D(Basis(Vector3.UP, (way + 1) * PI * 0.5), at), worn)
		elif part.side_trim != null:
			_want(wanted, part.side_trim, Transform3D(Basis(Vector3.UP, (way + (1 if look == RoofForm.Edge.RISING else 3)) * PI * 0.5), at), worn)


## Whether the same kind of roof goes on over a side. Straw ends where slabs begin.
static func _goes_on(placed: PlacedPart, way: int, other: PlacedPart) -> bool:
	return placed.meets(way, other) and other.part == placed.part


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


func _want(wanted: Dictionary[VisualSource, Array], source: VisualSource, at: Transform3D, look: Color) -> void:
	if not wanted.has(source):
		wanted[source] = []
	wanted[source].append([at * source.local_transform(), look])


func _draw(source: VisualSource, places: Array, is_roof: bool) -> void:
	if not _batches.has(source):
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = MultiMesh.new()
		batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		batch.multimesh.use_custom_data = true
		batch.multimesh.mesh = Weathered.of_part(source.get_matt_mesh(), is_roof)
		batch.visibility_range_end = SEEN_TO
		add_child(batch)
		_batches[source] = batch
	var all := _batches[source].multimesh
	all.instance_count = places.size()
	for i in places.size():
		all.set_instance_transform(i, places[i][0])
		all.set_instance_custom_data(i, places[i][1])


func _match_solids() -> void:
	var standing: Dictionary[PlacedPart, bool] = {}
	for placed in building.parts():
		standing[placed] = true
		if not _owners.has(placed) and not placed.part.swings():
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
	for at in _legs:
		if not _leg_owners.has(at):
			var ids := PackedInt32Array()
			for shape: Array in PartShapes.of_leg(_legs[at].part):
				var id := _body.create_shape_owner(_body)
				_body.shape_owner_set_transform(id, at * (shape[1] as Transform3D))
				_body.shape_owner_add_shape(id, shape[0])
				ids.append(id)
			_leg_owners[at] = ids
		for id in _leg_owners[at]:
			_parts_by_owner[id] = _legs[at]
	for at: Transform3D in _leg_owners.keys():
		if not _legs.has(at):
			for id in _leg_owners[at]:
				_body.remove_shape_owner(id)
				_parts_by_owner.erase(id)
			_leg_owners.erase(at)


func _match_doors() -> void:
	var standing: Dictionary[PlacedPart, bool] = {}
	for placed in building.parts():
		if not placed.part.swings():
			continue
		standing[placed] = true
		var size := building.find(BuildingPart.Layer.EDGE, placed.at) if placed.part.is_shutter else null
		if _doors.has(placed) and _doors[placed].fits(size):
			_doors[placed].refresh()
			continue
		if _doors.has(placed):
			_doors[placed].queue_free()
		var leaf := _new_leaf(placed.part)
		var hinge := HINGE
		if placed.part.is_shutter:
			hinge = Vector3(0.0, 0.0, ShutterLeaves.BEFORE_WALL + ShutterLeaves.depth_of(building, placed.at))
		elif placed.part.is_gate:
			hinge = placed.part.visual.offset
		leaf.transform = placed.transform() * Transform3D(Basis.IDENTITY, hinge)
		if size != null:
			(leaf as ShutterLeaves).cover(size)
		leaf.setup(placed, SEEN_TO * 0.6)
		add_child(leaf)
		leaf.set_solid(is_solid())
		_doors[placed] = leaf
	for placed: PlacedPart in _doors.keys():
		if not standing.has(placed):
			_doors[placed].queue_free()
			_doors.erase(placed)


static func _new_leaf(part: BuildingPart) -> DoorLeaf:
	if part.is_gate:
		return GateLeaf.new()
	return ShutterLeaves.new() if part.is_shutter else DoorLeaf.new()


static func new_body() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = GameLayers.SCENERY
	body.collision_mask = 0
	return body
