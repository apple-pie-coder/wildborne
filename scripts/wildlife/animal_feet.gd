class_name AnimalFeet
extends RefCounted
## Puts the feet of an animal on the ground below each of them. The movements were made on a
## flat floor, so across a slope the feet on one side would hang in the air and the others sink
## in. The body comes down until the lowest foot reaches, and the other legs bend.

## Upper end, joint and foot of a leg, for both sides, under the names the models have.
const LEGS: Array[Array] = [
	["FrontLeg1_%s", "FrontLeg2_%s", "FrontToe_%s"], ["BackLeg1_%s", "BackLeg2_%s", "BackToe_%s"],
	["Frontleg_%s", "Frontleg_%s.001", "Frontleg_%s.002"], ["Backleg_%s", "Backleg_%s.001", "Backleg_%s.002"],
	["body.001_%s.001", "body.001_%s.003", "body.001_%s.002"], ["body_%s.001", "body_%s.003", "body_%s.002"],
	["FrontUpLeg_%s", "FrontLeg_%s", "FrontPaw_%s"], ["BackUpLeg_%s", "BackLeg_%s", "BackPaw_%s"],
	["Leg_%s.001", "Leg_%s.002", "Finger3_%s"], ["Leg_%s.001", "Leg_%s.002", "Finger_%s"],
]
## Most that a foot goes up and the body comes down, as a share of the length of a leg.
const MOST := 0.34
## How quickly both follow, per second.
const PACE := 14.0
## Less than this share of a leg is not worth the work.
const LEAST := 0.004

var _skeleton: Skeleton3D
var _legs: Array[Leg] = []
var _drop: float = 0.0
var _sole: float = 0.0


class Leg:
	var upper: int
	var joint: int
	var foot: int
	var length: Vector2
	var lift: float = 0.0


func _init(skeleton: Skeleton3D) -> void:
	_skeleton = skeleton
	for names in LEGS:
		for side: String in ["L", "R"]:
			var leg := Leg.new()
			leg.upper = skeleton.find_bone(names[0] % side)
			leg.joint = skeleton.find_bone(names[1] % side)
			leg.foot = skeleton.find_bone(names[2] % side)
			if leg.upper < 0 or leg.joint < 0 or leg.foot < 0:
				continue
			var knee := skeleton.get_bone_global_rest(leg.joint).origin
			leg.length = Vector2(knee.distance_to(skeleton.get_bone_global_rest(leg.upper).origin), knee.distance_to(skeleton.get_bone_global_rest(leg.foot).origin))
			_legs.append(leg)


func count() -> int:
	return _legs.size()


func places() -> PackedVector3Array:
	var found := PackedVector3Array()
	for leg in _legs:
		found.append(_skeleton.global_transform * _skeleton.get_bone_global_pose(leg.foot).origin)
	return found


## Height of the lowest of these bones over the floor while it stands as the movement has it.
func sole() -> float:
	return _sole


## Right after a movement was laid on the bones. `body` is where the animal stands, its floor
## going through it, and `ground` gives the height of the ground at x and z. Returns how far
## down the body has to go, in metres.
func settle(body: Transform3D, ground: Callable, delta: float) -> float:
	if _legs.is_empty():
		return 0.0
	var frame := _skeleton.global_transform
	var unit := frame.basis.y.length()
	var up := frame.basis.inverse() * Vector3.UP
	var share := 1.0 - exp(-PACE * delta)
	var lowest := 0.0
	_sole = INF
	for leg in _legs:
		var foot := body.affine_inverse() * (frame * _skeleton.get_bone_global_pose(leg.foot).origin)
		var under := body * Vector3(foot.x, 0.0, foot.z)
		_sole = minf(_sole, foot.y)
		var most := (leg.length.x + leg.length.y) * unit * MOST
		leg.lift = lerpf(leg.lift, clampf(float(ground.call(under.x, under.z)) - under.y, -most, most), share)
		lowest = minf(lowest, leg.lift)
	_drop = lerpf(_drop, -lowest, share)
	for leg in _legs:
		var lift := leg.lift + _drop
		if absf(lift) > (leg.length.x + leg.length.y) * unit * LEAST:
			_bend(leg, up * lift)
	return _drop


## Moves a foot by `way`, in the space of the skeleton, without turning it.
func _bend(leg: Leg, way: Vector3) -> void:
	var hip := _skeleton.get_bone_global_pose(leg.upper).origin
	var knee := _skeleton.get_bone_global_pose(leg.joint).origin
	var foot := _skeleton.get_bone_global_pose(leg.foot)
	var to := foot.origin + way
	# The joint keeps the side it is on.
	var pole := knee - (hip + foot.origin) * 0.5
	var bend := WeaponPose.joint_between(hip, to, Vector2(knee.distance_to(hip), knee.distance_to(foot.origin)), pole)
	_swing(leg.upper, knee - hip, bend - hip)
	knee = _skeleton.get_bone_global_pose(leg.joint).origin
	_swing(leg.joint, _skeleton.get_bone_global_pose(leg.foot).origin - knee, to - knee)
	_lay(leg.foot, foot.basis.orthonormalized())


func _swing(bone: int, from: Vector3, to: Vector3) -> void:
	_lay(bone, Basis(Quaternion(from.normalized(), to.normalized())) * _skeleton.get_bone_global_pose(bone).basis.orthonormalized())


func _lay(bone: int, wanted: Basis) -> void:
	var parent := _skeleton.get_bone_parent(bone)
	var above := _skeleton.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	_skeleton.set_bone_pose_rotation(bone, (above.inverse() * wanted).get_rotation_quaternion())
