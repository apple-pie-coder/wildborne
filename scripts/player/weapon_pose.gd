class_name WeaponPose
extends SkeletonModifier3D
## Puts both arms and the upper body where a bow, a spear or a rod needs them, on top of
## whatever the legs do. Hands are placed by solving the arm, so they really touch what
## they hold. Everything is in the space of the skeleton: x to the left hand, y up, z ahead.

enum Style { NONE, CARRY_BOW, BOW, CARRY_SPEAR, THROW, THRUST, CARRY_ROD, CAST, WORK, CARRY_TOOL, CARRY_LIGHT, REACH, PADDLE, HAUL, GUARD_SHIELD, GUARD_SPEAR, GUARD_TOOL, GUARD_ARMS, RIDE }

## Every change of pose is blended over this time.
## How much of looking up and down the hands go along with.
const FOLLOWS_LOOK := 0.35
const SECONDS := 0.22
## Metres from the grip back to the string, at rest and fully drawn.
const STRING_REST := 0.128
const STRING_DRAWN := 0.56
## Turn of the chest away from the target, and how much of an aim up or down the back takes.
const TWIST: Dictionary[Style, float] = {Style.BOW: -0.62, Style.THROW: -0.55, Style.THRUST: -0.5, Style.CAST: -0.15, Style.GUARD_SHIELD: -0.35, Style.GUARD_SPEAR: -0.5, Style.GUARD_TOOL: -0.2, Style.GUARD_ARMS: -0.25}
## Share of a stroke in which the blade is pulled through the water, and the metres between
## the hands on the shaft.
const PULL := 0.56
const HANDS_ON_PADDLE := 0.52
const BACK: Array[String] = ["Spine", "Chest", "UpperChest"]

## Whose arms these are.
var body: BodyDefinition
var style := Style.NONE
## Where the player aims, seen from the way the hips face.
var aim_yaw: float = 0.0
var aim_pitch: float = 0.0
## How far the bow is drawn, or how far a throw, thrust or cast has come, 0 to 1.
var share: float = 0.0
## Where the string is held now, in the space of the skeleton. For drawing string and arrow.
var string_at := Vector3.ZERO
var aim_way := Vector3.BACK
## A spear is turned round in the hand before it is thrown: 0 thumb to the tip, 1 thumb to the end.
var turned: float = 0.0
## A paddle slides through the hand: 0 held in the middle, 1 at its upper end.
var slid: float = 0.0
## How much of a stroke the arms make, 0 to 1. `share` is where in it they are.
var effort: float = 0.0
## What a hand reaches for, in the space of the skeleton, and which hand it is.
var reach_at := Vector3.ZERO
var is_left: bool = false
## What the other hand holds meanwhile.
var keeps: Style = Style.NONE
## Seen through their own eyes, people hold up what they carry and work on.
var is_own_view: bool = false
## Length of the held thing above the hand. Short ones are held higher.
var held_length: float = 0.5
## What the right hand has beside a shield: a spear is levelled, anything else held ready.
var has_spear: bool = false
## A blow that shakes the upper body, 1 to 0, and where it pushes: x to the left hand, z ahead.
var jolt: float = 0.0
var jolt_way := Vector3.BACK

var _shown := Style.NONE
## Bones this moves, how they stood last, and how they stood when the pose changed.
var _bones: PackedInt32Array = []
var _last: Array[Quaternion] = []
var _from: Array[Quaternion] = []
var _change: float = 0.0
var _left: Arm
var _right: Arm


class Arm:
	var upper: int
	var lower: int
	var hand: int
	var length: Vector2
	## 1 for the left, -1 for the right.
	var side: float


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if _left == null:
		_left = arm_of(skeleton, "Left", 1.0)
		_right = arm_of(skeleton, "Right", -1.0)
		for bone in BACK + ["Neck", "Head"]:
			_bones.append(skeleton.find_bone(bone))
		_bones.append_array([_left.upper, _left.lower, _left.hand, _right.upper, _right.lower, _right.hand])
		_remember(skeleton)
	if style != _shown:
		_shown = style
		_from = _last.duplicate()
		_change = 1.0
	_change = move_toward(_change, 0.0, delta / SECONDS)
	turned = move_toward(turned, 1.0 if _shown in [Style.THROW, Style.PADDLE] else 0.0, delta / SECONDS)
	slid = move_toward(slid, 1.0 if _shown == Style.PADDLE else 0.0, delta / SECONDS)
	var weight := 1.0
	match _shown:
		Style.CARRY_BOW:
			_carry_bow(skeleton, weight)
		Style.CARRY_SPEAR:
			_place(skeleton, _right, _beside(skeleton, Vector3(-0.29, -0.36, 0.20)), Vector3(0.05, 0.98, 0.12), Vector3(0.1, -0.1, 1.0), weight)
		Style.CARRY_ROD:
			_place(skeleton, _right, _beside(skeleton, Vector3(-0.20, -0.34, 0.30)), Vector3(0.06, 0.72, 0.70), Vector3(0.0, -0.7, 0.7), weight)
		Style.BOW:
			_draw_bow(skeleton, weight)
		Style.THROW:
			_throw(skeleton, weight)
		Style.THRUST:
			_thrust(skeleton, weight)
		Style.CAST:
			_cast(skeleton, weight)
		Style.WORK:
			_work(skeleton, weight)
		Style.CARRY_TOOL:
			_carry_tool(skeleton, weight)
		Style.CARRY_LIGHT:
			_carry_light(skeleton, weight)
		Style.PADDLE:
			_paddle(skeleton, weight)
		Style.RIDE:
			_hold_reins(skeleton, weight)
		Style.HAUL:
			_haul(skeleton, weight)
		Style.REACH:
			_reach(skeleton, weight)
			if is_left and keeps == Style.CARRY_TOOL:
				_carry_tool(skeleton, 1.0)
			elif is_left and keeps == Style.CARRY_LIGHT:
				_carry_light(skeleton, 1.0)
		Style.GUARD_SHIELD:
			_hold_shield(skeleton, weight)
		Style.GUARD_SPEAR:
			_level_spear(skeleton, weight)
		Style.GUARD_TOOL:
			_hold_across(skeleton, weight)
		Style.GUARD_ARMS:
			_cover_face(skeleton, weight)
	if jolt > 0.0:
		var shaken := jolt * jolt
		_lean_back(skeleton, Vector2(jolt_way.z, jolt_way.x) * 0.42 * shaken, jolt_way.x * 0.3 * shaken)
	if _change > 0.0:
		var back := smoothstep(0.0, 1.0, _change)
		for i in _bones.size():
			skeleton.set_bone_pose_rotation(_bones[i], skeleton.get_bone_pose_rotation(_bones[i]).slerp(_from[i], back))
	_remember(skeleton)


func _remember(skeleton: Skeleton3D) -> void:
	_last.resize(_bones.size())
	for i in _bones.size():
		_last[i] = skeleton.get_bone_pose_rotation(_bones[i])


## The bow hangs beside the thigh, so that its lower end does not cut into the legs.
func _carry_bow(skeleton: Skeleton3D, weight: float) -> void:
	_place(skeleton, _left, _beside(skeleton, Vector3(0.31, -0.42, 0.12)), Vector3(0.22, 0.80, 0.56), Vector3(0.0, -0.56, 0.80), weight)


func _draw_bow(skeleton: Skeleton3D, weight: float) -> void:
	_turn_back(skeleton, weight)
	var way := aim_way
	# The bow leans a little to the right, away from the eye.
	var up := (Vector3.UP - way * way.y).normalized().rotated(way, 0.16)
	var shoulder := skeleton.get_bone_global_pose(_left.upper).origin
	var grip := shoulder + way * (_left.length.x + _left.length.y + 0.045) * lerpf(0.86, 0.96, share) + Vector3.UP * 0.05
	_place(skeleton, _left, grip, up, way, weight)
	var pull := lerpf(STRING_REST, STRING_DRAWN, share)
	string_at = _palm(skeleton, _left, body.grip_point * Vector3(-1, 1, 1)) - way * pull
	# The fingers hook the string with the back of the hand outwards.
	_place(skeleton, _right, string_at, up, way, weight * clampf(share * 6.0, 0.0, 1.0), Vector3(-0.7, 0.35, -0.6))


## Raised over the shoulder, then over and forwards.
func _throw(skeleton: Skeleton3D, weight: float) -> void:
	var gone := smoothstep(0.0, 1.0, share)
	_turn_back(skeleton, weight, lerpf(TWIST[Style.THROW], 0.45, gone), lerpf(-0.10, 0.22, gone))
	var way := aim_way
	var shoulder := skeleton.get_bone_global_pose(_right.upper).origin
	var side := Vector3.UP.cross(way).normalized()
	var back := shoulder - way * 0.20 + Vector3.UP * 0.27 - side * 0.12
	var ahead := shoulder + way * 0.44 + Vector3.UP * 0.12
	var hand := back.lerp(ahead, gone) + Vector3.UP * sin(gone * PI) * 0.10
	# Knuckles up, thumb to the end, the way everybody throws a spear.
	_place(skeleton, _right, hand, -way, Vector3.UP + way * lerpf(-0.35, 0.9, gone), weight, Vector3(-0.9, -0.5, 0.1))
	var other := skeleton.get_bone_global_pose(_left.upper).origin
	_place(skeleton, _left, other + (way * lerpf(0.44, 0.10, gone) + side * lerpf(0.12, 0.22, gone) + Vector3.UP * lerpf(0.04, -0.34, gone)), Vector3.UP, way, weight)


## Both hands on the shaft, straight ahead and back again.
func _thrust(skeleton: Skeleton3D, weight: float) -> void:
	var out := sin(clampf(share, 0.0, 1.0) * PI)
	_turn_back(skeleton, weight, TWIST[Style.THRUST] + out * 0.55, out * 0.12)
	var way := aim_way
	var side := Vector3.UP.cross(way).normalized()
	var shoulder := skeleton.get_bone_global_pose(_right.upper).origin
	var hand := shoulder - Vector3.UP * lerpf(0.36, 0.20, out) + way * lerpf(0.05, 0.42, out) + side * 0.06
	_place(skeleton, _right, hand, way, Vector3.DOWN, weight, Vector3(-0.6, -0.4, -0.8))
	# The front hand carries the shaft from below, coming in from the side.
	_place(skeleton, _left, hand + way * 0.36, way, -side - Vector3.UP * 0.35, weight, Vector3(0.9, -0.7, 0.0))


## Back over the shoulder and forwards, with the rod drawing an arc.
func _cast(skeleton: Skeleton3D, weight: float) -> void:
	var back := smoothstep(0.0, 0.42, share) * (1.0 - smoothstep(0.5, 0.72, share))
	_turn_back(skeleton, weight, TWIST[Style.CAST] - back * 0.35, 0.0)
	var lift := lerpf(0.72, 1.75, back)
	var tip := Vector3(0.0, sin(lift), cos(lift))
	_place(skeleton, _right, _beside(skeleton, Vector3(-0.20, lerpf(-0.34, 0.02, back), lerpf(0.34, 0.12, back))), tip, Vector3(0.0, -cos(lift), sin(lift)), weight)


## Both hands in front of the belly, the left one holding, the right one busy with it.
## `share` counts the knocks.
func _work(skeleton: Skeleton3D, weight: float) -> void:
	var beat := fposmod(share, 1.0)
	# Lifts slowly, comes down fast.
	var lift := smoothstep(0.0, 0.55, beat) * (1.0 - smoothstep(0.62, 0.78, beat))
	var turn := sin(share * TAU * 0.5) * 0.02
	# In sight of whoever looks through their own eyes, at the belly for everybody else.
	var up := Vector3(0.0, 0.25, 0.15) if is_own_view else Vector3.ZERO
	_turn_back(skeleton, weight, 0.0, 0.0 if is_own_view else 0.10)
	_place(skeleton, _left, _beside(skeleton, up + Vector3(0.05 + turn, -0.40, 0.33)), Vector3(-0.55, 0.55, 0.62), Vector3(0.2, -0.7, 0.7), weight, Vector3(0.8, -0.8, -0.35))
	_place(skeleton, _right, _beside(skeleton, up + Vector3(-0.09 - turn, -0.34 + lift * 0.13, 0.35 - lift * 0.05)), Vector3(0.35, 0.45 + lift * 0.5, 0.75), Vector3(0.6, -0.8, 0.1), weight, Vector3(-0.8, -0.7, -0.35))


## Upright in the right hand, where its owner sees it.
func _carry_tool(skeleton: Skeleton3D, weight: float) -> void:
	var short := 1.0 - clampf(held_length / 0.4, 0.0, 1.0)
	_place(skeleton, _right, _in_sight(skeleton, Vector3(-0.23 + short * 0.03, -0.47 + short * 0.21, 0.36 + short * 0.09)), Vector3(0.10, 0.82, 0.56), Vector3(0.05, -0.56, 0.82), weight)


## Well to the side and away, or one would see nothing but the flame.
func _carry_light(skeleton: Skeleton3D, weight: float) -> void:
	_place(skeleton, _right, _in_sight(skeleton, Vector3(-0.38, -0.47, 0.43)), Vector3(-0.22, 0.86, 0.46), Vector3(0.05, -0.46, 0.88), weight)


## A point given from the eyes, that goes up and down a little with the look.
func _in_sight(skeleton: Skeleton3D, offset: Vector3) -> Vector3:
	return _beside(skeleton, Vector3(0.0, 0.27, 0.10) + Basis(Vector3.LEFT, aim_pitch * FOLLOWS_LOOK) * offset)


## One hand at the handle of a door, fingers round it. Further than the arm it only points there.
func _reach(skeleton: Skeleton3D, weight: float) -> void:
	var arm := _left if is_left else _right
	var shoulder := skeleton.get_bone_global_pose(arm.upper).origin
	var way := (reach_at - shoulder) * Vector3(1.0, 0.0, 1.0)
	way = way.normalized() if way.length() > 0.05 else Vector3.BACK
	HandTouch.lean(skeleton, arm, reach_at - way * body.grip_point.length(), 0.5)
	_place(skeleton, arm, reach_at, Vector3(0.12 * arm.side, 1.0, 0.0), way, weight)


## Standing up, over the left side: into the water ahead, back along the raft, out and ahead again.
func _paddle(skeleton: Skeleton3D, weight: float) -> void:
	var pull := smoothstep(0.0, PULL, share)
	var ahead := smoothstep(PULL, 1.0, share)
	var swing := lerpf(lerpf(0.50, -0.34, pull), 0.50, ahead)
	# Out of the water, and well over the edge of the raft.
	var lift := sin(clampf((share - PULL + 0.06) / (1.0 - PULL), 0.0, 1.0) * PI)
	var out := lerpf(0.42, 0.98, lift)
	# At rest it lies across, its blade clear of the water.
	swing = lerpf(0.25, swing, effort)
	out = lerpf(0.95, out, effort)
	_lean_back(skeleton, Vector2(lerpf(0.05, lerpf(0.26, 0.06, pull), effort), 0.05 + 0.09 * effort * (1.0 - lift)), lerpf(0.0, 0.20 - 0.40 * pull + 0.40 * ahead, effort))
	var way := Vector3(tan(out), -1.0, tan(swing)).normalized()
	var top := _beside(skeleton, Vector3(-0.03, -0.17 + 0.07 * lift * effort, 0.34 + 0.10 * sin(swing) * effort))
	_place(skeleton, _right, top, -way, Vector3.RIGHT + Vector3.BACK * 0.15, weight, Vector3(-0.9, -0.5, -0.2))
	_place(skeleton, _left, top + way * HANDS_ON_PADDLE, -way, Vector3(0.25, 0.0, 1.0), weight, Vector3(0.9, -0.8, -0.3))


## Upright in the saddle, both hands low before the belly. The faster, the further ahead.
func _hold_reins(skeleton: Skeleton3D, weight: float) -> void:
	_lean_back(skeleton, Vector2(0.04 + 0.34 * effort, 0.0), 0.0)
	for arm: Arm in [_left, _right]:
		_place(skeleton, arm, _beside(skeleton, Vector3(0.09 * arm.side, -0.36 + 0.05 * effort, 0.33 + 0.07 * effort)), Vector3(-0.45 * arm.side, 1.0, 0.1), Vector3(0.0, 0.1, 1.0), weight, Vector3(0.45 * arm.side, -1.0, -0.5))


## Both palms on the edge of whatever one pulls oneself up on.
func _haul(skeleton: Skeleton3D, weight: float) -> void:
	for arm: Arm in [_left, _right]:
		_place(skeleton, arm, reach_at + Vector3(0.21 * arm.side, 0.05, 0.05), Vector3(-arm.side, 0.12, 0.1), Vector3(0.0, -0.35, 1.0), weight, Vector3(0.8 * arm.side, 0.1, -0.7))


## Where the blow pushes the guard: back towards the chest.
func _give(way: Vector3) -> Vector3:
	return way * -0.13 * jolt


## The shield before the chest in the left fist, the right hand low and ready behind it.
func _hold_shield(skeleton: Skeleton3D, weight: float) -> void:
	_turn_back(skeleton, weight, TWIST[Style.GUARD_SHIELD], 0.10)
	var way := aim_way
	var side := Vector3.UP.cross(way).normalized()
	var shoulder := skeleton.get_bone_global_pose(_left.upper).origin
	_place(skeleton, _left, shoulder + way * 0.40 - side * 0.10 - Vector3.UP * 0.13 + _into_view(way, 0.13, 0.05) + _give(way), Vector3.UP + side * 0.12, way, weight, Vector3(0.8, -0.8, -0.3))
	var other := skeleton.get_bone_global_pose(_right.upper).origin
	if has_spear:
		_place(skeleton, _right, other - Vector3.UP * 0.30 + way * 0.04 - side * 0.06 + _into_view(way, 0.12, 0.05), way + Vector3.UP * 0.06, Vector3.DOWN, weight, Vector3(-0.6, -0.4, -0.8))
	else:
		_place(skeleton, _right, other - Vector3.UP * 0.24 + way * 0.20 - side * 0.05 + _into_view(way, 0.12, 0.05), Vector3.UP - way * 0.35 - side * 0.15, way + Vector3.UP * 0.3, weight, Vector3(-0.8, -0.8, -0.4))


## Both hands on the shaft, the tip towards whatever comes.
func _level_spear(skeleton: Skeleton3D, weight: float) -> void:
	_turn_back(skeleton, weight, TWIST[Style.GUARD_SPEAR], 0.12)
	var way := aim_way
	var side := Vector3.UP.cross(way).normalized()
	var shoulder := skeleton.get_bone_global_pose(_right.upper).origin
	var hand := shoulder - Vector3.UP * 0.36 + way * 0.10 + side * 0.06 + _into_view(way, 0.23, 0.05) + _give(way)
	var along := way + Vector3.UP * 0.05
	_place(skeleton, _right, hand, along, Vector3.DOWN, weight, Vector3(-0.6, -0.4, -0.8))
	_place(skeleton, _left, hand + along.normalized() * 0.40, along, -side - Vector3.UP * 0.35, weight, Vector3(0.9, -0.7, 0.0))


## A handle held across before the chest with both hands, blade up on the left.
func _hold_across(skeleton: Skeleton3D, weight: float) -> void:
	_turn_back(skeleton, weight, TWIST[Style.GUARD_TOOL], 0.10)
	var way := aim_way
	var side := Vector3.UP.cross(way).normalized()
	var middle := _beside(skeleton, Vector3.ZERO) + way * 0.36 - Vector3.UP * 0.16 + _into_view(way, 0.20, 0.08) + _give(way)
	var along := (side * 0.86 + Vector3.UP * 0.52).normalized()
	var apart := clampf(held_length * 0.8, 0.0, 0.36)
	_place(skeleton, _right, middle - along * apart * 0.5, along, way + Vector3.UP * 0.4, weight, Vector3(-0.9, -0.6, -0.2))
	if apart > 0.16:
		_place(skeleton, _left, middle + along * apart * 0.5, along, way + Vector3.UP * 0.4, weight, Vector3(0.9, -0.6, -0.2))
	else:
		_place(skeleton, _left, middle + side * 0.14 + Vector3.UP * 0.10, Vector3.UP - side * 0.5, way, weight, Vector3(0.9, -0.6, -0.1))


## Whoever looks through these eyes should see what they hold up: higher, and further ahead.
func _into_view(way: Vector3, up: float, ahead: float) -> Vector3:
	return Vector3.UP * up + way * ahead if is_own_view else Vector3.ZERO


## Nothing to hold up but the forearms.
func _cover_face(skeleton: Skeleton3D, weight: float) -> void:
	_turn_back(skeleton, weight, TWIST[Style.GUARD_ARMS], 0.16)
	var way := aim_way
	var side := Vector3.UP.cross(way).normalized()
	var middle := _beside(skeleton, Vector3.ZERO) + way * 0.30 + Vector3.UP * 0.06 + _into_view(way, 0.10, 0.12) + _give(way)
	_place(skeleton, _left, middle + side * 0.10 + way * 0.05, Vector3.UP - side * 0.45, way - side * 0.4, weight, Vector3(0.75, -0.9, 0.1))
	_place(skeleton, _right, middle - side * 0.11 - Vector3.UP * 0.05, Vector3.UP + side * 0.45, way + side * 0.4, weight, Vector3(-0.75, -0.9, 0.1))


## Bends the upper body: x forwards, y to the left, and turns it.
func _lean_back(skeleton: Skeleton3D, lean: Vector2, twist: float) -> void:
	for bone in BACK:
		var i := skeleton.find_bone(bone)
		var turn := Basis(Vector3.UP, twist / BACK.size()) * Basis(Vector3.RIGHT, lean.x / BACK.size()) * Basis(Vector3.BACK, -lean.y / BACK.size())
		turn_bone(skeleton, i, turn * skeleton.get_bone_global_pose(i).basis.orthonormalized(), 1.0)


## Turns the back so that the shoulders stand right for the aim, and keeps the eyes on it.
func _turn_back(skeleton: Skeleton3D, weight: float, twist: float = TWIST[_shown], lean: float = 0.0) -> void:
	aim_way = Basis(Vector3.UP, aim_yaw) * Basis(Vector3.LEFT, aim_pitch) * Vector3.BACK
	var across := Vector3.UP.cross(Vector3(aim_way.x, 0.0, aim_way.z)).normalized()
	for bone in BACK:
		var i := skeleton.find_bone(bone)
		var turn := Basis(Vector3.UP, (aim_yaw + twist) * weight / BACK.size()) * Basis(across, (lean - aim_pitch * 0.6) * weight / BACK.size())
		turn_bone(skeleton, i, turn * skeleton.get_bone_global_pose(i).basis.orthonormalized(), 1.0)
	var eyes := Basis(Vector3.UP, aim_yaw) * Basis(Vector3.LEFT, aim_pitch * 0.8)
	turn_bone(skeleton, skeleton.find_bone("Neck"), eyes, weight * 0.55)
	turn_bone(skeleton, skeleton.find_bone("Head"), eyes, weight * 0.9)


## Puts the palm at a point with the held thing standing along `handle`, edge towards `blade`.
func _place(skeleton: Skeleton3D, arm: Arm, palm: Vector3, handle: Vector3, blade: Vector3, weight: float, elbow: Vector3 = Vector3(-0.35, -1.0, -0.45)) -> void:
	if weight <= 0.0:
		return
	var mirror := Vector3(-arm.side, 1.0, 1.0)
	var hand := _frame(handle, blade) * _frame(body.grip_handle * mirror, body.grip_blade * mirror).inverse()
	var wrist := palm - hand * (body.grip_point * mirror)
	var shoulder := skeleton.get_bone_global_pose(arm.upper).origin
	var bend := joint_between(shoulder, wrist, arm.length, Vector3(elbow.x * (1.0 if arm.side < 0.0 or elbow != Vector3(-0.35, -1.0, -0.45) else -1.0), elbow.y, elbow.z))
	turn_bone(skeleton, arm.upper, towards(skeleton.get_bone_rest(arm.lower).origin, bend - shoulder), weight)
	var joint := skeleton.get_bone_global_pose(arm.lower).origin
	turn_bone(skeleton, arm.lower, towards(skeleton.get_bone_rest(arm.hand).origin, wrist - joint), weight)
	turn_bone(skeleton, arm.hand, hand, weight)


func _palm(skeleton: Skeleton3D, arm: Arm, point: Vector3) -> Vector3:
	var pose := skeleton.get_bone_global_pose(arm.hand)
	return pose.origin + pose.basis.orthonormalized() * point


## A point that moves with the chest, given from the middle between the shoulders.
func _beside(skeleton: Skeleton3D, offset: Vector3) -> Vector3:
	var chest := skeleton.get_bone_global_pose(skeleton.find_bone("UpperChest"))
	return chest.origin + Vector3.UP * 0.10 + Basis(Vector3.UP, chest.basis.get_euler().y) * offset


## Where the elbow or the knee between two points goes.
static func joint_between(from: Vector3, to: Vector3, length: Vector2, pole: Vector3) -> Vector3:
	var way := to - from
	var gap := clampf(way.length(), absf(length.x - length.y) + 0.01, length.x + length.y - 0.002)
	way = way.normalized()
	var along := (length.x * length.x - length.y * length.y + gap * gap) / (2.0 * gap)
	var out := sqrt(maxf(length.x * length.x - along * along, 0.0))
	return from + way * along + (pole - way * pole.dot(way)).normalized() * out


## Gives a bone an orientation in the space of the skeleton.
static func turn_bone(skeleton: Skeleton3D, bone: int, target: Basis, weight: float) -> void:
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp((parent.inverse() * target).get_rotation_quaternion(), clampf(weight, 0.0, 1.0)))


static func towards(from: Vector3, to: Vector3) -> Basis:
	return Basis(Quaternion(from.normalized(), to.normalized()))


static func _frame(handle: Vector3, blade: Vector3) -> Basis:
	var up := handle.normalized()
	var ahead := (blade - up * blade.dot(up)).normalized()
	return Basis(up.cross(ahead), up, ahead)


static func arm_of(skeleton: Skeleton3D, side: String, sign_: float) -> Arm:
	var arm := Arm.new()
	arm.upper = skeleton.find_bone(side + "UpperArm")
	arm.lower = skeleton.find_bone(side + "LowerArm")
	arm.hand = skeleton.find_bone(side + "Hand")
	arm.length = Vector2(skeleton.get_bone_rest(arm.lower).origin.length(), skeleton.get_bone_rest(arm.hand).origin.length())
	arm.side = sign_
	return arm
