class_name ShutterLeaves
extends DoorLeaf
## The two leaves before a window. They always swing outwards, until they lie flat against
## the wall. Its origin is the middle of the window, at the foot of the wall.

const FLAT := deg_to_rad(172.0)
## Half the width of the window, and the height of its middle.
const HALF := 0.45
const MIDDLE := 1.4
## Room between the wall and the boards.
const BEFORE_WALL := 0.045
const BOARD := Vector3(0.44, 0.92, 0.05)

var _right := MeshInstance3D.new()


## Half the thickness of the wall at an edge.
static func depth_of(building: Building, at: Vector4i) -> float:
	var wall := building.find(BuildingPart.Layer.EDGE, at)
	return PartShapes.bounds(wall.part).end.z if wall != null else 0.0


func open_angle() -> float:
	return FLAT


func _hang(seen_to: float) -> void:
	for leaf: MeshInstance3D in [_leaf, _right]:
		leaf.mesh = placed.part.leaf.get_matt_mesh()
		leaf.visibility_range_end = seen_to
		leaf.position = Vector3(-HALF if leaf == _leaf else HALF, MIDDLE, 0.0)
		add_child(leaf)
	_pose(0.0)


## The one on the right is the other one in a mirror.
func _pose(angle: float) -> void:
	_leaf.basis = Basis(Vector3.UP, -angle)
	_right.basis = Basis(Vector3.UP, angle) * Basis.from_scale(Vector3(-1.0, 1.0, 1.0))


## The hand pushes where the leaves meet.
func handle_from(at: Vector3) -> Vector3:
	var side := signf((global_transform.affine_inverse() * at).z)
	return to_global(Vector3(0.06, MIDDLE - 0.12, 0.05 * (side if side != 0.0 else 1.0)))


func _shape_body() -> void:
	for i in 2:
		var outline := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = BOARD
		outline.shape = box
		_body.add_child(outline)


func _turn_body() -> void:
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var outline := _body.get_child(i) as CollisionShape3D
		var turn := Basis(Vector3.UP, _wanted * side)
		outline.transform = Transform3D(turn, Vector3(HALF * side, MIDDLE, 0.0) + turn * Vector3(-side * BOARD.x * 0.5, 0.0, 0.0))
