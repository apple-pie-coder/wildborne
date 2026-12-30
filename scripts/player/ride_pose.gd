class_name RidePose
extends SkeletonModifier3D
## Bends the legs around the back of a horse: thighs out and ahead, shins down its sides.

const FADE := 0.4
## Where the ankles are, from the hips: out, down and ahead.
const ANKLE := Vector3(0.37, -0.66, 0.05)
const KNEE := Vector3(0.7, 0.35, 1.0)
const TOES_DOWN := 0.12
const TOES_OUT := 0.35

var wanted: bool = false

var _amount: float = 0.0
var _legs: Array[Dictionary] = []


func _process_modification_with_delta(delta: float) -> void:
	_amount = move_toward(_amount, 1.0 if wanted else 0.0, delta / FADE)
	if _amount <= 0.0:
		return
	var skeleton := get_skeleton()
	if _legs.is_empty():
		for side: String in ["Left", "Right"]:
			_legs.append({"upper": skeleton.find_bone(side + "UpperLeg"), "lower": skeleton.find_bone(side + "LowerLeg"), "foot": skeleton.find_bone(side + "Foot"), "side": 1.0 if side == "Left" else -1.0})
	var share := smoothstep(0.0, 1.0, _amount)
	var hips := skeleton.get_bone_global_pose(skeleton.find_bone("Hips")).origin
	for leg in _legs:
		var mirror := Vector3(leg["side"], 1.0, 1.0)
		var hip := skeleton.get_bone_global_pose(leg["upper"]).origin
		var thigh := skeleton.get_bone_rest(leg["lower"]).origin
		var shin := skeleton.get_bone_rest(leg["foot"]).origin
		var ankle := hips + ANKLE * mirror
		var knee := WeaponPose.joint_between(hip, ankle, Vector2(thigh.length(), shin.length()), KNEE * mirror)
		var standing := skeleton.get_bone_global_pose(leg["foot"]).basis.orthonormalized()
		_aim(skeleton, leg["upper"], thigh, knee - hip, share)
		_aim(skeleton, leg["lower"], shin, ankle - skeleton.get_bone_global_pose(leg["lower"]).origin, share)
		_turn(skeleton, leg["foot"], Basis(Vector3.UP, TOES_OUT * mirror.x) * Basis(Vector3.RIGHT, TOES_DOWN) * standing, share)


func _aim(skeleton: Skeleton3D, bone: int, child: Vector3, to: Vector3, share: float) -> void:
	var now := skeleton.get_bone_global_pose(bone).basis.orthonormalized()
	_turn(skeleton, bone, Basis(Quaternion((now * child).normalized(), to.normalized())) * now, share)


func _turn(skeleton: Skeleton3D, bone: int, target: Basis, share: float) -> void:
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp((parent.inverse() * target).get_rotation_quaternion(), share))
