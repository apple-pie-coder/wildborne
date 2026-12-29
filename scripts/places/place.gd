class_name Place
extends RefCounted
## One place on the island.

var id: StringName
var definition: PlaceDefinition
## A cave looks from its mouth into the hill.
var frame: Transform3D
var to_local: Transform3D

var _rounds: PackedVector3Array = []
var _has_rounds: bool = false


func _init(p_id: StringName, p_definition: PlaceDefinition, p_frame: Transform3D) -> void:
	id = p_id
	definition = p_definition
	frame = p_frame
	to_local = frame.affine_inverse()


func at() -> Vector2:
	return Vector2(frame.origin.x, frame.origin.z)


func yaw() -> float:
	return frame.basis.get_euler().y


## A spot of this place on its floor or on the ground, raised by its own height.
func on_ground(local: Vector3, world: GameWorld, is_level: bool = false) -> Vector3:
	var point := frame * Vector3(local.x, 0.0, local.z)
	if is_level:
		return point + Vector3.UP * local.y
	if definition.cave != null:
		var floor_ := definition.cave.floor_at(local.x, local.z)
		if is_finite(floor_):
			return Vector3(point.x, frame.origin.y + floor_, point.z)
	return Vector3(point.x, world.height_at(point.x, point.z) + local.y, point.z)


## What stands here, as circles for animals to go round: x and z of the middle, and the radius.
func rounds() -> PackedVector3Array:
	if _has_rounds:
		return _rounds
	_has_rounds = true
	if definition.cave != null:
		_add_round(Vector3(0.0, 0.0, -4.0), 4.6)
	for piece in definition.pieces:
		var model := PlaceView.model_in(PlaceView.PLACES, piece.model + "_solid")
		if model == null:
			model = PlaceView.model_in(PlaceView.PLACES, piece.model)
		var box := model.get_aabb()
		if box.end.y < 0.4:
			continue
		# Something long is a row of circles.
		var way := Vector3.RIGHT if box.size.x > box.size.z else Vector3.BACK
		var narrow := minf(box.size.x, box.size.z)
		var rest := maxf(box.size.x, box.size.z) - narrow
		var many := ceili(rest / maxf(narrow, 0.5)) + 1
		for i in many:
			var along := 0.0 if many == 1 else (float(i) / (many - 1) - 0.5) * rest
			_add_round(piece.at + ((box.get_center() + way * along) * piece.scale).rotated(Vector3.UP, piece.turn), narrow * 0.5 * piece.scale)
	return _rounds


func _add_round(local: Vector3, radius: float) -> void:
	var point := frame * local
	_rounds.append(Vector3(point.x, point.z, radius))


## Whether a point is inside this cave, or right before its mouth.
func holds(point: Vector3) -> bool:
	if definition.cave == null:
		return false
	var local := to_local * point
	return local.z < CaveShape.THRESHOLD and definition.cave.holds(local)


## 1 outside, 0 where no light from the mouth reaches.
func daylight(point: Vector3) -> float:
	return CaveShape.daylight(to_local * point) if holds(point) else 1.0


## Height of the cave's floor, or INF where there is rock.
func floor_at(point: Vector3) -> float:
	var local := to_local * point
	return frame.origin.y + definition.cave.floor_at(local.x, local.z)
