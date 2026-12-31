class_name FootPlant
extends SkeletonModifier3D
## Puts the feet on whatever is under them. The clips were recorded on a flat floor, so on
## a slope, a stair or a stone one foot would hang in the air and the other one sink in.
## The hips come down until the lower foot reaches, and the other knee bends.

## How far below and above the player's own height a foot looks for ground, in metres.
const REACH := 0.55
## Most that the hips come down, and that a foot is lifted.
const MOST_DROP := 0.36
const MOST_LIFT := 0.42
## Height of the ankle from which a foot counts as in the air, and does not tilt.
const LIFTED := 0.24
const MOST_TILT := 0.62
## How quickly feet and hips follow, per second.
const FOOT_PACE := 16.0
const HIP_PACE := 11.0
const SHIFT_PACE := 20.0
## The seconds it takes to begin or stop, for example with a jump.
const FADE := 0.14

## Off in the air, in the water and lying down.
var wanted: bool = false
## Where hands that work low or far away ask the hips to go, and how far they are.
var shift := Vector3.ZERO
var shifted := Vector3.ZERO

var _amount: float = 0.0
var _drop: float = 0.0
var _legs: Array[Leg] = []
var _hips: int = -1
var _query := PhysicsRayQueryParameters3D.new()


class Leg:
	var upper: int
	var lower: int
	var foot: int
	## Height of the ankle over the sole while standing.
	var ankle: float
	var offset: float = 0.0
	var normal := Vector3.UP


func _init() -> void:
	_query.collision_mask = GameLayers.SOLID


func _process_modification_with_delta(delta: float) -> void:
	_amount = move_toward(_amount, 1.0 if wanted else 0.0, delta / FADE)
	if _amount <= 0.0:
		_drop = 0.0
		shifted = Vector3.ZERO
		for leg in _legs:
			leg.offset = 0.0
			leg.normal = Vector3.UP
		return
	var skeleton := get_skeleton()
	if _hips < 0:
		_find_bones(skeleton)
	var frame := skeleton.global_transform
	var share := smoothstep(0.0, 1.0, _amount)
	var lowest := 0.0
	for leg in _legs:
		_feel_ground(leg, frame, skeleton.get_bone_global_pose(leg.foot).origin, delta)
		lowest = minf(lowest, leg.offset)
	_drop = lerpf(_drop, minf(-lowest, MOST_DROP), 1.0 - exp(-HIP_PACE * delta))
	shifted = shifted.lerp(shift * share, 1.0 - exp(-SHIFT_PACE * delta))
	var moved := Vector3.DOWN * _drop * share + shifted
	# Where the feet and knees are by the clip, before the hips move.
	var feet: Array[Transform3D] = []
	var knees: Array[Vector3] = []
	for leg in _legs:
		feet.append(skeleton.get_bone_global_pose(leg.foot))
		knees.append(skeleton.get_bone_global_pose(leg.lower).origin)
	skeleton.set_bone_pose_position(_hips, skeleton.get_bone_pose_position(_hips) + moved)
	for i in _legs.size():
		_place(skeleton, _legs[i], feet[i], knees[i], frame.basis.orthonormalized(), share, moved)


## How far the ground under a foot lies above or below the player's own.
func _feel_ground(leg: Leg, frame: Transform3D, foot: Vector3, delta: float) -> void:
	var at := frame * foot
	var root := frame.origin.y
	_query.from = Vector3(at.x, root + REACH, at.z)
	_query.to = Vector3(at.x, root - REACH, at.z)
	var hit := get_world_3d().direct_space_state.intersect_ray(_query)
	var height := 0.0
	var normal := Vector3.UP
	if not hit.is_empty():
		var ground: Vector3 = hit["position"]
		normal = hit["normal"]
		var rise := PartShapes.tread_above(hit["collider"], hit["shape"], ground)
		if rise >= 0.0:
			ground.y += rise
			normal = Vector3.UP
		height = clampf(ground.y - root, -MOST_DROP, MOST_LIFT)
	leg.offset = lerpf(leg.offset, height, 1.0 - exp(-FOOT_PACE * delta))
	leg.normal = leg.normal.lerp(normal, 1.0 - exp(-FOOT_PACE * delta)).normalized()


func _place(skeleton: Skeleton3D, leg: Leg, foot: Transform3D, knee: Vector3, facing: Basis, share: float, moved: Vector3) -> void:
	var hip := skeleton.get_bone_global_pose(leg.upper).origin
	var target := foot.origin + Vector3.UP * leg.offset * share
	var thigh := skeleton.get_bone_rest(leg.lower).origin
	var shin := skeleton.get_bone_rest(leg.foot).origin
	# The knee keeps the way it points in the clip. A straight leg bends to the front.
	var pole := knee - (hip - moved + foot.origin) * 0.5 + Vector3.BACK * 0.06
	var bend := WeaponPose.joint_between(hip, target, Vector2(thigh.length(), shin.length()), pole)
	_aim(skeleton, leg.upper, thigh, bend - hip)
	_aim(skeleton, leg.lower, shin, target - skeleton.get_bone_global_pose(leg.lower).origin)
	# Lies flat on the slope while it carries weight.
	var on_ground := 1.0 - smoothstep(leg.ankle + 0.02, LIFTED, foot.origin.y)
	var normal := (facing.inverse() * leg.normal).normalized()
	var angle := minf(Vector3.UP.angle_to(normal), MOST_TILT) * on_ground * share
	var axis := Vector3.UP.cross(normal)
	var tilt := Basis(axis.normalized(), angle) if axis.length() > 0.001 else Basis.IDENTITY
	_turn(skeleton, leg.foot, tilt * foot.basis.orthonormalized())


## Turns a bone the shortest way, so that its child comes to lie in a direction.
func _aim(skeleton: Skeleton3D, bone: int, child: Vector3, to: Vector3) -> void:
	var now := skeleton.get_bone_global_pose(bone).basis.orthonormalized()
	_turn(skeleton, bone, Basis(Quaternion((now * child).normalized(), to.normalized())) * now)


func _turn(skeleton: Skeleton3D, bone: int, target: Basis) -> void:
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(bone, (parent.inverse() * target).get_rotation_quaternion())


func _find_bones(skeleton: Skeleton3D) -> void:
	_hips = skeleton.find_bone("Hips")
	for side: String in ["Left", "Right"]:
		var leg := Leg.new()
		leg.upper = skeleton.find_bone(side + "UpperLeg")
		leg.lower = skeleton.find_bone(side + "LowerLeg")
		leg.foot = skeleton.find_bone(side + "Foot")
		leg.ankle = skeleton.get_bone_global_rest(leg.foot).origin.y
		_legs.append(leg)
