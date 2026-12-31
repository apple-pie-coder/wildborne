class_name HandTouch
extends SkeletonModifier3D
## Leads the hands of a recorded movement to the very thing they work on. The recording was
## made for one height and one distance. Here the back leans, the knees bend and the arm is
## solved anew, so that fingers or the head of a tool touch it at the right moment.

## Most that the back leans over, in radians, and that the hips come down, in metres.
const MOST_LEAN := 0.62
const MOST_SINK := 0.46
## A shoulder this far above what it reaches for does not have to come down.
const ABOVE := 0.72
## Metres that a leaning back brings a shoulder ahead, and the most that the hips follow.
const LEAN_GAINS := 0.26
const MOST_AHEAD := 0.26
## Most that a hand is turned to point at its goal, in radians.
const MOST_TURN := 1.25
## Share of an arm that is stretched before the back begins to help.
const STRETCH := 0.94
## Further than this from where the recording has the hand, it goes less and less of the way.
const EASY := 1.1
const HOPELESS := 2.0

## Whose hands these are.
var body: BodyDefinition
## Where the hand goes, in the world. INF leaves it alone.
var goal_at := Vector3.INF
## For the other hand.
var other_at := Vector3.INF
## The right hand goes to the goal, unless it holds something that is not needed for it.
var is_left: bool = false
## How much of the way the other hand comes along when it has no goal of its own.
var follows: float = 0.0
## Both hands are held this much further up and ahead, in the space of the skeleton. For those
## who watch their own hands.
var lifted := Vector3.ZERO
## How far the hands have left the recording for their goal, 0 to 1.
var share: float = 0.0
## What touches, in the axes of the right hand. INF is the fingertips.
var tool_at := Vector3.INF
## The legs, which take the whole body down and ahead when an arm and the back are too short.
var feet: FootPlant
## Metres between the hand, or its tool, and its goal. For tests.
var gap: float = INF

var _left: WeaponPose.Arm
var _right: WeaponPose.Arm
var _tips: Array[PackedInt32Array] = []


func _process_modification_with_delta(_delta: float) -> void:
	gap = INF
	if (share <= 0.0 or not goal_at.is_finite()) and lifted.is_zero_approx():
		feet.shift = Vector3.ZERO
		return
	var skeleton := get_skeleton()
	if _left == null:
		_left = WeaponPose.arm_of(skeleton, "Left", 1.0)
		_right = WeaponPose.arm_of(skeleton, "Right", -1.0)
		for side: String in ["Left", "Right"]:
			_tips.append(PackedInt32Array([skeleton.find_bone(side + "Index3"), skeleton.find_bone(side + "Middle3"), skeleton.find_bone(side + "Thumb3")]))
	if not lifted.is_zero_approx():
		feet.shift = Vector3.ZERO
		for arm: WeaponPose.Arm in [_left, _right]:
			_lead(skeleton, arm, Vector3.ZERO, skeleton.get_bone_global_pose(arm.hand).origin + lifted, false, 0.0)
		return
	var here := skeleton.global_transform.affine_inverse()
	var goal := here * goal_at
	var side := 0 if is_left else 1
	var arm := _left if is_left else _right
	var other := _right if is_left else _left
	var tip := _fingertips(skeleton, side) if not tool_at.is_finite() else tool_at
	# Where it would be had the legs not moved, so that this does not chase itself.
	var stands := skeleton.get_bone_global_pose(arm.upper).origin - feet.shifted
	var ahead := (goal - stands) * Vector3(1, 0, 1)
	var missing := ahead.length() - arm_reach(stands.y - goal.y, (arm.length.x + arm.length.y) * STRETCH + tip.length() * 0.8) - LEAN_GAINS
	feet.shift = (ahead.normalized() * clampf(missing, 0.0, MOST_AHEAD) + Vector3.DOWN * clampf(stands.y - goal.y - ABOVE, 0.0, MOST_SINK)) * share
	var before := skeleton.get_bone_global_pose(arm.hand) * tip
	var led := share * (1.0 - smoothstep(EASY, HOPELESS, before.distance_to(goal)))
	var other_tip := _fingertips(skeleton, 1 - side)
	var other_before := skeleton.get_bone_global_pose(other.hand) * other_tip
	_lead(skeleton, arm, tip, before.lerp(goal, led), true)
	var after := skeleton.get_bone_global_pose(arm.hand) * tip
	gap = after.distance_to(goal)
	if other_at.is_finite():
		_lead(skeleton, other, other_tip, other_before.lerp(here * other_at, led), false)
	elif follows > 0.0:
		_lead(skeleton, other, other_tip, other_before + (after - before) * follows, false)


## How far ahead a hand gets that has to come down as well.
static func arm_reach(down: float, length: float) -> float:
	return sqrt(maxf(length * length - minf(absf(down), length * 0.8) ** 2.0, 0.0))


## Between the ends of thumb and first fingers, in the axes of the hand.
func _fingertips(skeleton: Skeleton3D, side: int) -> Vector3:
	var middle := Vector3.ZERO
	for bone in _tips[side]:
		middle += skeleton.get_bone_global_pose(bone).origin / _tips[side].size()
	return skeleton.get_bone_global_pose(_left.hand if side == 0 else _right.hand).affine_inverse() * middle


## Brings a point of a hand to a place. The hand turns with the way from the shoulder to there.
func _lead(skeleton: Skeleton3D, arm: WeaponPose.Arm, tip: Vector3, to: Vector3, may_lean: bool, most_turn: float = MOST_TURN) -> void:
	var hand := skeleton.get_bone_global_pose(arm.hand).basis.orthonormalized()
	var pointed := skeleton.get_bone_global_pose(arm.hand) * tip - skeleton.get_bone_global_pose(arm.upper).origin
	if may_lean:
		lean(skeleton, arm, to - hand * tip)
	var shoulder := skeleton.get_bone_global_pose(arm.upper).origin
	var turn := Quaternion(pointed.normalized(), (to - shoulder).normalized())
	if turn.get_angle() > most_turn:
		turn = Quaternion.IDENTITY.slerp(turn, most_turn / turn.get_angle())
	hand = Basis(turn) * hand
	var wrist := to - hand * tip
	var elbow := skeleton.get_bone_global_pose(arm.lower).origin
	# The elbow stays on the side where the recording has it.
	var pole := elbow - (shoulder + skeleton.get_bone_global_pose(arm.hand).origin) * 0.5 + Vector3(0.1 * arm.side, -0.16, -0.1)
	var bend := WeaponPose.joint_between(shoulder, wrist, arm.length, pole)
	WeaponPose.turn_bone(skeleton, arm.upper, _swung(skeleton, arm.upper, elbow - shoulder, bend - shoulder), 1.0)
	var joint := skeleton.get_bone_global_pose(arm.lower).origin
	WeaponPose.turn_bone(skeleton, arm.lower, _swung(skeleton, arm.lower, skeleton.get_bone_global_pose(arm.hand).origin - joint, wrist - joint), 1.0)
	WeaponPose.turn_bone(skeleton, arm.hand, hand, 1.0)


## A bone turned the shortest way, so that what lay in one direction lies in another.
static func _swung(skeleton: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> Basis:
	return Basis(Quaternion(from.normalized(), to.normalized())) * skeleton.get_bone_global_pose(bone).basis.orthonormalized()


## Leans the back over until an arm is long enough for its wrist to get somewhere.
static func lean(skeleton: Skeleton3D, arm: WeaponPose.Arm, wrist: Vector3, most: float = MOST_LEAN) -> void:
	var foot := skeleton.get_bone_global_pose(skeleton.find_bone(WeaponPose.BACK[0])).origin
	for again in 2:
		var shoulder := skeleton.get_bone_global_pose(arm.upper).origin
		var way := wrist - shoulder
		var missing := way.length() - (arm.length.x + arm.length.y) * STRETCH
		var axis := (shoulder - foot).cross(way)
		if missing <= 0.0 or axis.length() < 0.001:
			return
		var gain := axis.length() / way.length()
		var angle := minf(missing / maxf(gain, 0.12), most)
		most -= angle
		var turn := Basis(axis.normalized(), angle / WeaponPose.BACK.size())
		for name_ in WeaponPose.BACK:
			var bone := skeleton.find_bone(name_)
			WeaponPose.turn_bone(skeleton, bone, turn * skeleton.get_bone_global_pose(bone).basis.orthonormalized(), 1.0)
