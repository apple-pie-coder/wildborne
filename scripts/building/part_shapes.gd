class_name PartShapes
extends RefCounted
## Collision outlines of building parts, made once and shared.

static var _made: Dictionary[StringName, Array] = {}


## Pairs of a shape and its place inside the part.
static func of(part: BuildingPart) -> Array:
	if _made.has(part.id):
		return _made[part.id]
	var shapes := []
	for i in range(0, part.solids.size(), 2):
		var box := BoxShape3D.new()
		box.size = part.solids[i + 1]
		shapes.append([box, Transform3D(Basis.IDENTITY, part.solids[i])])
	if part.is_slope:
		shapes.append([_slope(part), Transform3D.IDENTITY])
	_made[part.id] = shapes
	return shapes


static func _slope(part: BuildingPart) -> ConvexPolygonShape3D:
	var half := BuildingGrid.CELL * 0.5
	# A roof lies on its slope, stairs hang below it.
	var low := 0.0 if part.layer == BuildingPart.Layer.ROOF else -part.slope_thickness
	var points := PackedVector3Array()
	for x: float in [-half, half]:
		for y: float in [low, low + part.slope_thickness]:
			points.append(Vector3(x, y, half))
			points.append(Vector3(x, BuildingGrid.STEP + y, -half))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	return shape


## The space a part takes up, for asking whether something stands in it.
static func bounds(part: BuildingPart) -> AABB:
	var half := BuildingGrid.CELL * 0.5
	if part.is_slope:
		return AABB(Vector3(-half, 0.0, -half), Vector3(half * 2.0, BuildingGrid.STEP, half * 2.0))
	var box := AABB(part.solids[0] - part.solids[1] * 0.5, part.solids[1])
	for i in range(2, part.solids.size(), 2):
		box = box.merge(AABB(part.solids[i] - part.solids[i + 1] * 0.5, part.solids[i + 1]))
	return box
