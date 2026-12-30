class_name GateLeaf
extends DoorLeaf
## The leaf of a gate in a fence. It is as wide as the gap and drags a little on the grass.

## Length of the leaf from its hinge, and where the hand takes hold.
const WIDE := 2.18
const TOP := 1.12
const LATCH := Vector3(1.98, 0.98, 0.05)


func open_angle() -> float:
	return deg_to_rad(98.0)


func handle() -> Vector3:
	return LATCH


func _shape_body() -> void:
	var outline := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(WIDE, TOP, 0.12)
	outline.shape = box
	outline.position = Vector3(WIDE * 0.5, TOP * 0.5, 0.0)
	_body.add_child(outline)
