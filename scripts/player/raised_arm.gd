class_name RaisedArm
extends SkeletonModifier3D
## Holds the right hand up in front of the shoulder, on top of whatever the body does.
## Used for a torch, which would otherwise swing at the hip.

const SECONDS := 0.35
## Directions seen from the chest: x to the left hand, y up, z ahead.
const UPPER := Vector3(-0.34, -0.80, 0.50)
const LOWER := Vector3(-0.20, 0.42, 0.88)
const HANDLE := Vector3(-0.10, 0.96, 0.26)
const BLADE := Vector3(0.25, -0.24, 0.94)

var wanted: bool = false
## Whose arm it is.
var body: BodyDefinition

var _amount: float = 0.0


func _process_modification_with_delta(delta: float) -> void:
	_amount = move_toward(_amount, 1.0 if wanted else 0.0, delta / SECONDS)
	if _amount <= 0.0:
		return
	var skeleton := get_skeleton()
	var share := smoothstep(0.0, 1.0, _amount)
	var chest := skeleton.get_bone_global_pose(skeleton.find_bone("UpperChest")).basis.orthonormalized()
	var upper := skeleton.find_bone("RightUpperArm")
	var lower := skeleton.find_bone("RightLowerArm")
	var hand := skeleton.find_bone("RightHand")
	_turn(skeleton, upper, chest * _towards(skeleton.get_bone_rest(lower).origin, UPPER), share)
	_turn(skeleton, lower, chest * _towards(skeleton.get_bone_rest(hand).origin, LOWER), share)
	var held := _frame(body.grip_handle, body.grip_blade)
	_turn(skeleton, hand, chest * _frame(HANDLE, BLADE) * held.inverse(), share)


## Turns one bone so that it stands like `target` in the space of the skeleton.
func _turn(skeleton: Skeleton3D, bone: int, target: Basis, share: float) -> void:
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis.orthonormalized()
	var local := (parent.inverse() * target).get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(local, share))


static func _towards(from: Vector3, to: Vector3) -> Basis:
	return Basis(Quaternion(from.normalized(), to.normalized()))


static func _frame(handle: Vector3, blade: Vector3) -> Basis:
	var up := handle.normalized()
	var ahead := (blade - up * blade.dot(up)).normalized()
	return Basis(up.cross(ahead), up, ahead)
