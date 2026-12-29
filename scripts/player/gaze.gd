class_name Gaze
extends SkeletonModifier3D
## Turns the upper body to where its owner looks: the head most of all, the neck and the
## shoulders after it. Seen through their own eyes, the body then belongs to the view.

const BACK: PackedStringArray = ["Spine", "Chest", "UpperChest"]
const FADE := 0.25
## Of a turn to the side and of a look up or down, this much is taken by the back.
const BACK_TURNS := 0.62
const BACK_BENDS := 0.28
## Nobody's neck goes further.
const MOST_TURN := 1.25
const PACE := 9.0

var wanted: bool = false
## Where the look goes, seen from the way the hips face.
var yaw: float = 0.0
var pitch: float = 0.0

var _amount: float = 0.0
var _turned: float = 0.0


func _process_modification_with_delta(delta: float) -> void:
	_amount = move_toward(_amount, 1.0 if wanted else 0.0, delta / FADE)
	_turned = lerpf(_turned, clampf(yaw, -MOST_TURN, MOST_TURN), 1.0 - exp(-PACE * delta))
	if _amount <= 0.0:
		return
	var skeleton := get_skeleton()
	var share := smoothstep(0.0, 1.0, _amount)
	for title in BACK:
		_turn(skeleton, title, _turned * BACK_TURNS * share / BACK.size(), -pitch * BACK_BENDS * share / BACK.size())
	_turn(skeleton, "Neck", _turned * (1.0 - BACK_TURNS) * 0.5 * share, -pitch * 0.25 * share)
	_turn(skeleton, "Head", _turned * (1.0 - BACK_TURNS) * 0.5 * share, -pitch * 0.35 * share)


func _turn(skeleton: Skeleton3D, title: String, side: float, bend: float) -> void:
	var bone := skeleton.find_bone(title)
	var across := Vector3(cos(_turned), 0.0, -sin(_turned))
	var target := Basis(Vector3.UP, side) * Basis(across, bend) * skeleton.get_bone_global_pose(bone).basis.orthonormalized()
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(bone, (parent.inverse() * target).get_rotation_quaternion())
