class_name PartShapes
extends RefCounted
## Collision outlines of building parts, made once and shared.

## The boards of the stairs, from tools/assets/build_building.py.
const TREADS := 6

static var _made: Dictionary[StringName, Array] = {}


## Pairs of a shape and its place inside the part.
static func of(part: BuildingPart, form: int = -1) -> Array:
	var key := StringName("%s/%d" % [part.id, form]) if part.looks.has(form) else part.id
	if _made.has(key):
		return _made[key]
	var shapes := []
	if part.looks.has(form) and part.layer in [BuildingPart.Layer.ROOF, BuildingPart.Layer.EDGE]:
		shapes = _roof(part, form) if part.layer == BuildingPart.Layer.ROOF else _gable(part, form)
		_made[key] = shapes
		return shapes
	for i in range(0, part.solids.size(), 2):
		var box := BoxShape3D.new()
		box.size = part.solids[i + 1]
		shapes.append([box, Transform3D(Basis.IDENTITY, part.solids[i])])
	if part.is_slope:
		shapes.append([_slope(part), Transform3D.IDENTITY])
	_made[part.id] = shapes
	return shapes


## The same for a part in its place, with the places inside the building. What follows the
## ground or leads across it is skewed, which boxes cannot be, so it gets an outline of its own.
static func at_place(placed: PlacedPart) -> Array:
	var where := placed.models()[0] if placed.part.layer == BuildingPart.Layer.HATCH else placed.transform()
	if not placed.part.follows_ground and placed.part.layer != BuildingPart.Layer.BRIDGE:
		return of(placed.part, placed.shape).map(func(shape: Array) -> Array: return [shape[0], where * (shape[1] as Transform3D)])
	var shapes := []
	for i in range(0, placed.part.solids.size(), 2):
		var box := AABB(placed.part.solids[i] - placed.part.solids[i + 1] * 0.5, placed.part.solids[i + 1])
		var points := PackedVector3Array()
		for corner in 8:
			points.append(where * box.get_endpoint(corner))
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		shapes.append([shape, Transform3D.IDENTITY])
	return shapes


## The posts under a part, in their own space.
static func of_leg(part: BuildingPart) -> Array:
	var key := StringName("%s/leg" % part.id)
	if not _made.has(key):
		var shapes := []
		for i in range(0, part.leg_solids.size(), 2):
			var box := BoxShape3D.new()
			box.size = part.leg_solids[i + 1]
			shapes.append([box, Transform3D(Basis.IDENTITY, part.leg_solids[i])])
		_made[key] = shapes
	return _made[key]


static func _roof(part: BuildingPart, form: int) -> Array:
	var shapes := []
	for facet in RoofForm.facets(form):
		var points := PackedVector3Array()
		for spot in facet:
			var low := Vector3(spot.x * BuildingGrid.CELL * 0.5, RoofForm.height(form, spot) * part.rise * BuildingGrid.STEP, spot.y * BuildingGrid.CELL * 0.5)
			points.append(low)
			points.append(low + Vector3.UP * part.slope_thickness)
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		shapes.append([shape, Transform3D.IDENTITY])
	return shapes


## Where the outline of a gable is highest, and how high: at its side or in the middle, and
## twice as much under a steep roof.
static func gable_top(form: int) -> Vector2:
	var high := BuildingGrid.STEP * (2.0 if form >= 2 else 1.0)
	return Vector2(0.0, high * 0.5) if form % 2 == 1 else Vector2(BuildingGrid.CELL * 0.5, high)


## A triangle as thick as the usual gable.
static func _gable(part: BuildingPart, form: int) -> Array:
	var thick := part.solids[1].z * 0.5
	var top := gable_top(form)
	var points := PackedVector3Array()
	for z: float in [-thick, thick]:
		points.append_array([Vector3(-BuildingGrid.CELL * 0.5, 0.0, z), Vector3(BuildingGrid.CELL * 0.5, 0.0, z), Vector3(top.x, top.y, z)])
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	return [[shape, Transform3D.IDENTITY]]


static func _slope(part: BuildingPart) -> ConvexPolygonShape3D:
	var half := BuildingGrid.CELL * 0.5
	# A roof lies on its slope, stairs hang below it.
	var low := 0.0 if part.layer == BuildingPart.Layer.ROOF else -part.slope_thickness
	var points := PackedVector3Array()
	for x: float in [-half, half]:
		for y: float in [low, low + part.slope_thickness]:
			points.append(Vector3(x, y, half))
			points.append(Vector3(x, BuildingGrid.STEP * part.rise + y, -half))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	if part.layer == BuildingPart.Layer.STAIRS:
		shape.set_meta(&"stairs", true)
	return shape


## How far the board of a stair lies above its slope at a point that was hit, or -1 where
## there are no stairs. Bodies glide up a slope, feet stand on boards.
static func tread_above(body: Object, shape_index: int, at: Vector3) -> float:
	var solid := body as CollisionObject3D
	if solid == null:
		return -1.0
	var owner_id := solid.shape_find_owner(shape_index)
	var shape := solid.shape_owner_get_shape(owner_id, 0)
	if shape == null or not shape.has_meta(&"stairs"):
		return -1.0
	var local := (solid.global_transform * solid.shape_owner_get_transform(owner_id)).affine_inverse() * at
	var gone := clampf(0.5 - local.z / BuildingGrid.CELL, 0.0, 0.999) * TREADS
	return (floorf(gone) + 1.0 - gone) * BuildingGrid.STEP / TREADS


## The space a part takes up, for asking whether something stands in it.
static func bounds(part: BuildingPart) -> AABB:
	var half := BuildingGrid.CELL * 0.5
	if part.is_slope:
		return AABB(Vector3(-half, 0.0, -half), Vector3(half * 2.0, BuildingGrid.STEP * part.rise, half * 2.0))
	var box := AABB(part.solids[0] - part.solids[1] * 0.5, part.solids[1])
	for i in range(2, part.solids.size(), 2):
		box = box.merge(AABB(part.solids[i] - part.solids[i + 1] * 0.5, part.solids[i + 1]))
	return box
