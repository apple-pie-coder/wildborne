class_name PlayerAnimator
extends Node3D
## Picks the animation for what the player is doing and holds the current item.

## The whole body stands as it will be drawn.
signal posed
signal footstep
signal action_hit

const BLEND := 0.18
## Between standing, walking and running.
const PACE_BLEND := 0.28
## Share of the lean that physics would ask for in a turn, and the most there is.
const LEAN := 0.4
const MOST_LEAN := 0.15
## The body rises this far to lie flat on the water.
const SWIM_LIFT := 0.42
## Speed each clip was recorded at, printed by tools/assets/build_character.py.
## Playback follows the real speed, so feet stay put.
const CLIP_SPEEDS: Dictionary[StringName, float] = {
	&"walk": 1.64, &"run": 3.51, &"sprint": 5.81, &"crouch_walk": 1.02, &"swim": 1.7,
}
## Moments in the clip, from 0 to 1, when a foot comes down.
const STEP_MOMENTS: PackedFloat32Array = [0.09, 0.58]
## When a one-off action takes effect.
const HIT_MOMENTS: Dictionary[StringName, float] = {
	&"reach_under": 0.45, &"reach_in_water": 0.47, &"chop": 0.53, &"mine": 0.57, &"dig": 0.33, &"hammer": 0.55, &"gather": 0.5, &"pick": 0.54, &"drink": 0.55, &"eat": 0.5,
}
## Faster than this, a jump is a leap from one leg.
const LEAPS_FROM := 3.2
## The seconds until the second hand has the handle, or has let go.
const REGRIP := 0.16

## How a tool lies in the right hand, printed by tools/assets/build_character.py.
const GRIP_POINT := Vector3(-0.019, -0.068, 0.077)
const GRIP_HANDLE := Vector3(0.506, 0.579, 0.639)
const GRIP_BLADE := Vector3(-0.43, -0.473, 0.769)
## Tool models stand upright, blade towards +Z. This spot goes into the palm.
const TOOL_HOLD_POINT := Vector3(0.0, 0.11, -0.044)
## With both hands on the handle, the right one holds this much further up.
const TWO_HANDED: Array[StringName] = [&"chop", &"mine"]
const HANDS_APART := 0.24
## From the middle of a paddle, where it is carried, to its upper end.
const PADDLE_TOP := -1.09
## A spade is carried by its middle, and dug with by its end.
const SPADE_MIDDLE := 0.50
## Share of pulling oneself up after which the hands let go of the edge.
const LETS_GO := 0.72
## While these play, the feet are nowhere near the ground, or the body lies on it.
const OFF_THE_FEET: Array[StringName] = [&"jump", &"leap", &"lie_down", &"get_up", &"dodge_left", &"dodge_right", &"dodge_ahead", &"dodge_back"]
const DODGES: Array[StringName] = [&"dodge_left", &"dodge_right", &"dodge_ahead", &"dodge_back"]
## Seconds that a shield takes from the back to the arm, and that a blow is felt.
const SHIELD_SECONDS := 0.16
const JOLT_SECONDS := 0.42
## A shield hangs over a basket, not in it.
const OVER_THE_BASKET := Vector3(0.0, 0.0, -0.25)

## Where the hips are at the end of lying down and at the start of getting up, printed by
## tools/assets/build_character.py, seen from this node. The head then points to +X.
const LYING_HIPS := Vector3(0.574, 0.0, 0.06)
const RISING_HIPS := Vector3(-0.032, 0.0, -0.019)
const RISING_PACE := 1.45

## Surfaces of the body that belong to the head alone, and the bones that move the rest of it.
const OF_THE_HEAD: PackedStringArray = ["hair", "eyes", "brows"]
const HEAD_BONES: PackedStringArray = ["Head", "HeadTop_End", "Jaw", "LeftEye", "RightEye"]
## A torch burns as high as an arm is long. Right before the eyes that is too much.
const OWN_FLAME := 0.6
## Seconds that the hand stays at the handle of a door once it moves.
const HOLDS_HANDLE := 0.36

## Longest side of a thing that is being made, in metres.
const MADE_SIZE := 0.34

@export var model: Node3D
@export var hand: BoneAttachment3D

var _player: AnimationPlayer
var _one_shot: StringName = &""
var _hit_sent: bool = false
var _last_phase: float = 0.0
var _held_item: ItemDefinition
var _held_model: MeshInstance3D
## How the held thing lies in its hand: grip, and the spot in the palm.
var _grip := Transform3D.IDENTITY
var _dead: bool = false
## Walks backwards while aiming the other way.
var is_backing: bool = false
## How the arms hold a bow, a spear or a rod.
var pose := WeaponPose.new()
var _skeleton: Skeleton3D
var _worn_models: Array[Node3D] = []
var _raised := RaisedArm.new()
var _gaze := Gaze.new()
var _head := BoneAttachment3D.new()
## The body with its head, and the one that is drawn for its own eyes.
var _whole: MeshInstance3D
var _headless := MeshInstance3D.new()
## The middle between the eyes in the space of the head.
var _between_eyes := Vector3(0.0, 0.07, 0.09)
var _flame: FireView
## The door whose handle a hand is on, and for how much longer.
## A door, shutters or a light on the wall: anything that says where a hand goes.
var _door: Node3D
var _door_seconds: float = 0.0
var _feet := FootPlant.new()
var _legs := RidePose.new()
## 1 while both hands hold the tool.
var _both_hands: float = 0.0
var _carries_long: float = 0.0
var _left_hand := BoneAttachment3D.new()
var _bow: BowView
## What is being made in the hands, and how many knocks it has had.
var _made: MeshInstance3D
var _made_item: ItemDefinition
var _knocks: float = 0.0
var _last_turn: float = 0.0
var _is_lying: bool = false
## Beside the player's own place while in a bed: from, to and the share of the way.
var _shift: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _shifted: float = 1.0
var _lean: float = 0.0
var _shield: MeshInstance3D
## How it hangs on the back, in the axes of the chest, and how far it is on the arm, 0 to 1.
var _on_back := Transform3D.IDENTITY
var _on_arm: float = 0.0


func _ready() -> void:
	_player = model.find_child("AnimationPlayer") as AnimationPlayer
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	_player.playback_default_blend_time = BLEND
	_player.animation_finished.connect(_on_finished)
	var skeleton := model.find_child("Skeleton3D") as Skeleton3D
	_skeleton = skeleton
	for part in _clothes():
		part.visible = false
	# The feet first, because they lower the whole body.
	skeleton.add_child(_feet)
	skeleton.add_child(_legs)
	skeleton.add_child(_gaze)
	skeleton.add_child(_raised)
	skeleton.add_child(pose)
	skeleton.add_child(_left_hand)
	_left_hand.bone_name = "LeftHand"
	skeleton.add_child(_head)
	_head.bone_name = "Head"
	_make_headless(skeleton)
	skeleton.skeleton_updated.connect(_draw_bow)
	skeleton.skeleton_updated.connect(_turn_held)
	skeleton.skeleton_updated.connect(_move_shield)
	skeleton.skeleton_updated.connect(func() -> void: posed.emit())
	hand.reparent(skeleton, false)
	hand.bone_name = "RightHand"
	_player.play(&"idle")


## Where the eyes are drawn, seen from the player's place.
func eyes() -> Vector3:
	return _head.global_transform * _between_eyes - (get_parent() as Node3D).global_position


## Seen through its own eyes the body is drawn without the head, which still casts its shadow.
func leave_out_head(leave: bool) -> void:
	if leave == _headless.visible:
		return
	_headless.visible = leave
	var way := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if leave else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_whole.cast_shadow = way
	for hat: Node in _skeleton.find_children("*", "GeometryInstance3D", true, false):
		if hat.get_parent() is BoneAttachment3D and (hat.get_parent() as BoneAttachment3D).bone_name == "Head":
			(hat as GeometryInstance3D).cast_shadow = way


## A second body that ends at the neck, and where the eyes are.
func _make_headless(skeleton: Skeleton3D) -> void:
	_whole = skeleton.get_node("Survivor") as MeshInstance3D
	var mesh := ArrayMesh.new()
	for i in _whole.mesh.get_surface_count():
		var material := _whole.mesh.surface_get_material(i)
		var title := material.resource_name if material != null else ""
		var arrays := _whole.mesh.surface_get_arrays(i)
		if title == "eyes":
			var points := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
			var box := AABB(points[0], Vector3.ZERO)
			for point in points:
				box = box.expand(point)
			_between_eyes = skeleton.get_bone_global_rest(skeleton.find_bone("Head")).affine_inverse() * box.get_center()
		if title in OF_THE_HEAD:
			continue
		if title == "skin":
			arrays[Mesh.ARRAY_INDEX] = _below_head(arrays)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, _whole.mesh.surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	_headless.mesh = mesh
	_headless.skin = _whole.skin
	_headless.visible = false
	_headless.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skeleton.add_child(_headless)
	_headless.skeleton = _headless.get_path_to(skeleton)


## The triangles that do not move with the head.
func _below_head(arrays: Array) -> PackedInt32Array:
	var triangles := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
	var bones := arrays[Mesh.ARRAY_BONES] as PackedInt32Array
	var weights := arrays[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array
	var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	@warning_ignore("integer_division")
	var each := bones.size() / count
	var binds := PackedInt32Array()
	for i in _whole.skin.get_bind_count():
		if _whole.skin.get_bind_name(i) in HEAD_BONES or (_whole.skin.get_bind_bone(i) >= 0 and _skeleton_name(_whole.skin.get_bind_bone(i)) in HEAD_BONES):
			binds.append(i)
	var is_head := PackedByteArray()
	is_head.resize(count)
	for i in count:
		var share := 0.0
		for k in each:
			if bones[i * each + k] in binds:
				share += weights[i * each + k]
		is_head[i] = int(share > 0.3)
	var kept := PackedInt32Array()
	for i in range(0, triangles.size(), 3):
		if is_head[triangles[i]] + is_head[triangles[i + 1]] + is_head[triangles[i + 2]] == 0:
			kept.append_array(triangles.slice(i, i + 3))
	return kept


func _skeleton_name(bone: int) -> String:
	return (_whole.get_parent() as Skeleton3D).get_bone_name(bone)


func is_at_a_door() -> bool:
	return _door_seconds > 0.0


## Puts a hand on the handle of a door while it begins to move.
func reach_for(what: Node3D) -> void:
	_door = what
	var door := what as DoorLeaf
	_door_seconds = DoorLeaf.REACH_SECONDS + (HOLDS_HANDLE if door == null or door.placed.is_open else DoorLeaf.SHUT_SECONDS)


## The body stays where it is seen while the point it is measured from moves.
func shift_model(up: float) -> void:
	model.position.y += up


func show_movement(body: Player) -> void:
	# Diving turns the whole body up and down around its middle.
	rotation.x = body.diver.pitch
	_gaze.wanted = body.camera_rig.is_own_view() and _one_shot == &"" and not _dead and not _is_lying
	_gaze.yaw = angle_difference(rotation.y, body.camera_rig.yaw)
	_gaze.pitch = body.camera_rig.pitch
	_raised.wanted = _held_item != null and _held_item.light_range > 0.0 and _one_shot == &"" and not _dead and body.mode != PlayerMovement.Mode.SWIMMING and not body.camera_rig.is_own_view()
	_legs.wanted = body.rider.is_riding() and not _dead
	_feet.wanted = body.mode == PlayerMovement.Mode.GROUND and not _dead and not _legs.wanted and _one_shot not in OFF_THE_FEET
	_both_hands = move_toward(_both_hands, 1.0 if _one_shot in TWO_HANDED else 0.0, get_physics_process_delta_time() / REGRIP)
	_carries_long = move_toward(_carries_long, 1.0 if _held_item != null and _held_item.tool_tag == PlayerDigger.TOOL and _one_shot != &"dig" else 0.0, get_physics_process_delta_time() / REGRIP)
	_pick_pose(body)
	_watch_one_shot()
	# In the air there is nothing to walk on.
	var is_carried := body.can_fly or body.ledge != null or body.sailor.is_steering() or body.rider.is_riding()
	var speed := 0.0 if is_carried else Vector2(body.velocity.x, body.velocity.z).length()
	_lean_into_turn(speed if body.mode == PlayerMovement.Mode.GROUND else 0.0)
	_shift_to_bed()
	if _held_model != null and (_is_lying or is_rising()):
		_held_model.visible = false
	if _dead or _is_lying or _one_shot != &"":
		return
	var clip := &"idle"
	match body.mode:
		PlayerMovement.Mode.SWIMMING:
			clip = &"swim" if speed > 0.5 or body.diver.is_under else &"swim_idle"
		PlayerMovement.Mode.AIR:
			clip = &"fall"
		_:
			if body.is_crouching:
				clip = &"crouch_walk" if speed > 0.25 else &"crouch_idle"
			elif body.guard.is_up and speed <= 0.25:
				clip = &"guard"
			elif speed > 5.0:
				clip = &"sprint"
			elif speed > 2.6:
				clip = &"run"
			elif speed > 0.25 or (body.is_turning_feet and not is_carried):
				clip = &"walk"
	if body.ledge != null:
		clip = &"swim_idle" if body.ledge.progress < Ledge.KNEELS else &"crouch_idle"
	if clip == &"":
		clip = &"idle"
	_switch(clip)
	_player.speed_scale = clampf(speed / CLIP_SPEEDS[clip], 0.5, 1.6) if CLIP_SPEEDS.has(clip) else 1.0
	if body.diver.is_under:
		# Slow strokes keep somebody in place who only looks around.
		_player.speed_scale = clampf(body.velocity.length() / CLIP_SPEEDS[&"swim"], 0.38, 1.4)
	if is_backing and speed > 0.25:
		_player.speed_scale *= -1.0
	# The body rises to lie flat on the water while swimming.
	var lift := SWIM_LIFT - (PlayerDiver.ORIGIN_SHIFT if body.diver.is_under else 0.0) if clip == &"swim" else 0.0
	model.position.y = lerpf(model.position.y, lift, 0.12)
	if _held_model != null:
		_held_model.visible = body.mode != PlayerMovement.Mode.SWIMMING and body.ledge == null and (_made_item == null or not (PlayerWeapons.handles(_held_item) or PlayerAngler.handles(_held_item)))
	_watch_steps(clip)


func play_action(clip: StringName) -> void:
	_play_once(clip)


func is_playing_action() -> bool:
	return HIT_MOMENTS.has(_one_shot)


func play_jump(speed: float) -> void:
	_play_once(&"leap" if speed > LEAPS_FROM else &"jump")


## Back on the ground and running on.
func stop_jump() -> void:
	if _one_shot in [&"jump", &"leap"]:
		_one_shot = &""


## A quick step. `way` is seen from the chest: x to the right, -z ahead.
func play_dodge(way: Vector3) -> void:
	if absf(way.x) > absf(way.z) * 0.8:
		_play_once(&"dodge_right" if way.x > 0.0 else &"dodge_left")
	else:
		_play_once(&"dodge_ahead" if way.z < 0.0 else &"dodge_back")


## A blow arrives. `way` is where it pushes, in the world.
func feel_blow(way: Vector3, strength: float) -> void:
	pose.jolt = clampf(strength, 0.0, 1.0)
	pose.jolt_way = (_skeleton.global_basis.orthonormalized().inverse() * way * Vector3(1, 0, 1)).normalized()


func play_landing() -> void:
	_play_once(&"land")


## Lies down, on a bed when there is one. `at` is where the hips should rest, in the space
## of the player, for a body that has turned to `yaw`.
func lie_down(at: Vector3 = Vector3.ZERO, yaw: float = 0.0, has_bed: bool = false) -> void:
	_shift = [position, at - Basis(Vector3.UP, yaw) * LYING_HIPS if has_bed else Vector3.ZERO]
	_shifted = 0.0
	_is_lying = true
	_play_once(&"lie_down")


func get_up() -> void:
	if not _is_lying:
		return
	_is_lying = false
	# The two recordings begin and end at different spots. The body stays where it is.
	_shift = [position + basis * (LYING_HIPS - RISING_HIPS), Vector3.ZERO]
	_shifted = 0.0
	position = _shift[0]
	_play_once(&"get_up")
	_player.play(&"get_up", 0.0)
	_player.speed_scale = RISING_PACE


func is_rising() -> bool:
	return _one_shot == &"get_up"


func _shift_to_bed() -> void:
	if _shifted >= 1.0:
		return
	_shifted = 1.0 if _one_shot not in [&"lie_down", &"get_up"] else _player.current_animation_position / _player.current_animation_length
	position = _shift[0].lerp(_shift[1], smoothstep(0.1, 0.85, _shifted))


func play_death() -> void:
	# Whoever dies asleep stays where they lie.
	if _is_lying:
		_dead = true
		return
	_dead = true
	_one_shot = &""
	_player.speed_scale = 1.0
	_player.play(&"die", 0.25)


func revive() -> void:
	_dead = false
	_is_lying = false
	_shifted = 1.0
	position = Vector3.ZERO
	_one_shot = &""
	_player.play(&"idle", 0.0)


func cancel_action() -> void:
	_one_shot = &""


func show_held_item(item: ItemDefinition) -> void:
	if item == _held_item:
		return
	_held_item = item
	if _held_model != null:
		_held_model.queue_free()
		_held_model = null
		_bow = null
		_flame = null
	# Only tools are carried in the hand. Food and materials stay in the pack.
	if item == null or not item.is_tool() or item.visual == null:
		return
	_held_model = MeshInstance3D.new()
	_held_model.mesh = item.visual.get_mesh()
	pose.held_length = _held_model.mesh.get_aabb().end.y - TOOL_HOLD_POINT.y
	# A bow lies in the left hand, because the right one draws it.
	var is_bow := item.shoots != &""
	var mirror := Vector3(-1, 1, 1) if is_bow else Vector3.ONE
	(_left_hand if is_bow else hand).add_child(_held_model)
	var handle := GRIP_HANDLE * mirror
	var blade := GRIP_BLADE * mirror
	var grip := Basis(handle.cross(blade), handle, blade)
	_grip = Transform3D(grip, GRIP_POINT * mirror)
	_turn_held()
	if is_bow:
		_bow = BowView.new()
		_held_model.add_child(_bow)
		_bow.setup(Session.catalogue.find(item.shoots).flies_as.get_mesh())
	if item.light_range > 0.0:
		var flame := FireView.new(0.42, item.light_range)
		_flame = flame
		flame.keeps_upright = true
		flame.is_enclosed = item.hangs
		_held_model.add_child(flame)
		var top := _held_model.mesh.get_aabb().end.y
		if item.hangs:
			# The light comes from inside, so its own walls must not hold it back.
			_held_model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flame.position = Vector3(0.0, top * 0.1, 0.0)
		else:
			flame.position = Vector3(0.0, top - 0.07, TOOL_HOLD_POINT.z)
		flame.is_burning = true
		flame.settle()


## The spot of a tool that lies in the right palm.
static func hold_point(clip: StringName) -> Vector3:
	return TOOL_HOLD_POINT + (Vector3.UP * HANDS_APART if clip in TWO_HANDED else Vector3.ZERO)


## Where an arrow or a spear starts, in the world.
func missile_point() -> Vector3:
	if _bow != null and pose.style == WeaponPose.Style.BOW:
		return _skeleton.global_transform * (pose.string_at + pose.aim_way * 0.45)
	# The hand as it is drawn. The skeleton itself only knows the arm without the pose.
	return hand.global_transform * GRIP_POINT


## A point of the held thing in the world, for example the tip of a rod.
func held_point(local: Vector3) -> Vector3:
	return _held_model.global_transform * local if _held_model != null else global_position + Vector3.UP


func _pick_pose(body: Player) -> void:
	pose.aim_yaw = angle_difference(rotation.y, body.camera_rig.yaw)
	pose.aim_pitch = body.camera_rig.pitch
	pose.share = 0.0
	pose.is_own_view = body.camera_rig.is_own_view()
	var style := WeaponPose.Style.NONE
	if _held_item != null and not _dead and _one_shot == &"" and body.mode != PlayerMovement.Mode.SWIMMING:
		if PlayerWeapons.handles(_held_item):
			var is_bow := _held_item.shoots != &""
			style = WeaponPose.Style.CARRY_BOW if is_bow else WeaponPose.Style.CARRY_SPEAR
			pose.share = body.weapons.draw
			match body.weapons.step:
				PlayerWeapons.Step.AIMING:
					style = WeaponPose.Style.BOW if is_bow else WeaponPose.Style.THROW
					if not is_bow:
						pose.share = 0.0
				PlayerWeapons.Step.THROWING:
					style = WeaponPose.Style.THROW
				PlayerWeapons.Step.THRUSTING:
					style = WeaponPose.Style.THRUST
					pose.aim_yaw = 0.0
					pose.aim_pitch = -0.08
		elif PlayerAngler.handles(_held_item):
			style = WeaponPose.Style.CAST if body.angler.is_casting() else WeaponPose.Style.CARRY_ROD
			pose.share = body.angler.cast_share()
		elif _held_item.tool_tag == PlayerSailor.TOOL:
			style = WeaponPose.Style.CARRY_SPEAR
			if body.sailor.is_steering():
				style = WeaponPose.Style.PADDLE
				pose.share = body.sailor.stroke
				pose.effort = body.sailor.effort
	var gone := body.get_physics_process_delta_time()
	pose.jolt = move_toward(pose.jolt, 0.0, gone / JOLT_SECONDS)
	var guards := body.guard.is_up and not _dead and (_one_shot == &"" or _one_shot in DODGES)
	if guards and body.weapons.step == PlayerWeapons.Step.READY:
		style = _guard_style(body)
		pose.aim_yaw = angle_difference(rotation.y, body.guard.yaw)
		pose.aim_pitch = -0.05
	_on_arm = move_toward(_on_arm, 1.0 if guards and _shield != null else 0.0, gone / SHIELD_SECONDS)
	if body.ledge != null and body.ledge.progress < LETS_GO:
		style = WeaponPose.Style.HAUL
		pose.reach_at = _skeleton.global_transform.affine_inverse() * body.ledge.edge
	var making := _making(body)
	if making != null:
		style = WeaponPose.Style.WORK
		_knocks += body.get_physics_process_delta_time() / MakingView.BEAT
		pose.share = _knocks
		pose.aim_yaw = 0.0
		pose.aim_pitch = -0.5
	elif style == WeaponPose.Style.NONE and pose.is_own_view and _held_model != null and _one_shot == &"" and not _dead and body.mode != PlayerMovement.Mode.SWIMMING:
		# In view, or one would not know what one holds.
		style = WeaponPose.Style.CARRY_LIGHT if _flame != null else WeaponPose.Style.CARRY_TOOL
	if _flame != null:
		_flame.closeness = OWN_FLAME if pose.is_own_view else 1.0
	_show_made(making)
	if body.rider.is_riding():
		style = WeaponPose.Style.RIDE
		pose.effort = lerpf(pose.effort, clampf(body.rider.speed() / body.rider.animal.kind.run_speed, 0.0, 1.0), 1.0 - exp(-4.0 * gone))
	_door_seconds -= body.get_physics_process_delta_time()
	if _door_seconds > 0.0 and is_instance_valid(_door) and _one_shot == &"":
		pose.keeps = style
		style = WeaponPose.Style.REACH
		pose.is_left = _held_model != null and _bow == null
		pose.reach_at = _skeleton.global_transform.affine_inverse() * _door.handle_from(body.global_position + Vector3.UP)
	pose.style = style


func _guard_style(body: Player) -> WeaponPose.Style:
	pose.has_spear = _held_item != null and _held_item.spikes > 0.0
	if _shield != null:
		return WeaponPose.Style.GUARD_SHIELD
	var part := body.guard.with()
	if part == null:
		return WeaponPose.Style.GUARD_ARMS
	return WeaponPose.Style.GUARD_SPEAR if pose.has_spear else WeaponPose.Style.GUARD_TOOL


## The shield goes from the back to the left arm and back again.
## The middle of the left and of the right fist. Only right while `posed` is told.
func fists() -> PackedVector3Array:
	return [_left_hand.global_transform * (GRIP_POINT * Vector3(-1, 1, 1)), hand.global_transform * GRIP_POINT]


func _move_shield() -> void:
	if _shield == null:
		return
	var chest := _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone("UpperChest"))
	var mirror := Vector3(-1, 1, 1)
	var handle := (GRIP_HANDLE * mirror).normalized()
	var ahead := (GRIP_BLADE * mirror - handle * (GRIP_BLADE * mirror).dot(handle)).normalized()
	var fist := _left_hand.global_transform * Transform3D(Basis(handle.cross(ahead), handle, ahead), GRIP_POINT * mirror)
	_shield.global_transform = (chest * _on_back).interpolate_with(fist, smoothstep(0.0, 1.0, _on_arm))


## What the hands are making right now. Only somebody who stands still has both free.
func _making(body: Player) -> RecipeDefinition:
	var queue := body.crafting
	if queue == null or queue.jobs.is_empty() or not queue.waiting_for.is_empty() or _dead or _one_shot != &"" or _flame != null or body.is_crouching:
		return null
	if body.mode != PlayerMovement.Mode.GROUND or not body.can_work() or body.ledge != null or body.sailor.is_steering() or body.rider.is_riding() or Vector2(body.velocity.x, body.velocity.z).length() > 0.2 or body.builder.is_active():
		return null
	return queue.jobs[0].recipe


## Holds a small one of it in the left hand. A tool in the right one is used on it.
func _show_made(recipe: RecipeDefinition) -> void:
	var item := Session.recipes.picture_item(recipe) if recipe != null else null
	if item == _made_item:
		return
	_made_item = item
	if _made != null:
		_made.queue_free()
		_made = null
	if item == null or item.visual == null:
		return
	_made = MeshInstance3D.new()
	_made.mesh = item.visual.get_mesh()
	var box := _made.mesh.get_aabb()
	var size := minf(MADE_SIZE / maxf(box.get_longest_axis_size(), 0.01), 1.0)
	var mirror := Vector3(-1, 1, 1)
	var handle := GRIP_HANDLE * mirror
	var blade := GRIP_BLADE * mirror
	var grip := Basis(handle.cross(blade), handle, blade).scaled(Vector3.ONE * size)
	_made.transform = Transform3D(grip, GRIP_POINT * mirror + handle * 0.02 - grip * box.get_center())
	_left_hand.add_child(_made)


## Lays the held thing into the palm, turned round for a throw.
func _turn_held() -> void:
	if _held_model != null and _held_item.hangs:
		var at := hand.global_transform * GRIP_POINT
		_held_model.global_transform = Transform3D(Basis(Vector3.UP, rotation.y), at + Vector3.DOWN * (_held_model.mesh.get_aabb().end.y - 0.012))
	elif _held_model != null:
		var basis_ := _grip.basis * Basis(Vector3.BACK, PI * smoothstep(0.0, 1.0, maxf(pose.turned, _carries_long if _headless.visible else 0.0) if _bow == null else 0.0))
		_held_model.transform = Transform3D(basis_, _grip.origin - basis_ * (TOOL_HOLD_POINT + Vector3.UP * (HANDS_APART * smoothstep(0.0, 1.0, _both_hands) + PADDLE_TOP * smoothstep(0.0, 1.0, pose.slid) + SPADE_MIDDLE * smoothstep(0.0, 1.0, _carries_long))))


## Pulls the string to the fingers once the arms stand where they belong.
func _draw_bow() -> void:
	if _bow == null:
		return
	if pose.style != WeaponPose.Style.BOW or pose.share <= 0.02:
		_bow.rest()
		return
	_bow.show_draw(_skeleton.global_transform * pose.string_at, _skeleton.global_basis.orthonormalized() * pose.aim_way)


## Puts hats and baskets on the body and shows the clothes that belong to the model.
func show_worn(equipment: Equipment) -> void:
	for node in _worn_models:
		node.queue_free()
	_worn_models.clear()
	_shield = null
	# Straps run over a cape, not under it.
	var ending := "Over" if equipment.worn_at(ItemDefinition.WearSlot.BODY) != null else ""
	for part in _clothes():
		part.visible = Equipment.SLOTS.any(func(place: ItemDefinition.WearSlot) -> bool:
			var stack := equipment.worn_at(place)
			return stack != null and part.name == String(stack.item.worn_model_part) + (ending if place == ItemDefinition.WearSlot.BACK else ""))
	for place in Equipment.SLOTS:
		var stack := equipment.worn_at(place)
		if stack == null or stack.item.worn_visual == null:
			continue
		if place == ItemDefinition.WearSlot.ARM:
			_shield = MeshInstance3D.new()
			_shield.mesh = stack.item.worn_visual.get_mesh()
			_shield.top_level = true
			_on_back = stack.item.worn_visual.local_transform()
			if equipment.worn_at(ItemDefinition.WearSlot.BACK) != null:
				_on_back.origin += OVER_THE_BASKET
			_skeleton.add_child(_shield)
			_worn_models.append(_shield)
			_move_shield()
			continue
		var bone := BoneAttachment3D.new()
		_skeleton.add_child(bone)
		bone.bone_name = "Head" if place == ItemDefinition.WearSlot.HEAD else "UpperChest"
		var model_part := MeshInstance3D.new()
		model_part.mesh = stack.item.worn_visual.get_mesh()
		model_part.transform = stack.item.worn_visual.local_transform()
		bone.add_child(model_part)
		_worn_models.append(bone)


## Clothes are separate meshes next to the body.
func _clothes() -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for child in _skeleton.get_children():
		if child is MeshInstance3D and child.name != &"Survivor":
			found.append(child as MeshInstance3D)
	return found


func _play_once(clip: StringName) -> void:
	_one_shot = clip
	_hit_sent = false
	_player.speed_scale = 1.0
	_player.stop(true)
	_player.play(clip, BLEND)


func _switch(clip: StringName) -> void:
	var current := _player.current_animation
	if current == clip:
		return
	var phase := 0.0
	if CLIP_SPEEDS.has(clip) and CLIP_SPEEDS.has(current):
		phase = _player.current_animation_position / _player.current_animation_length
	_player.play(clip, PACE_BLEND if CLIP_SPEEDS.has(clip) or CLIP_SPEEDS.has(current) or clip == &"fall" else BLEND)
	# Changing pace keeps the same foot in front.
	if phase > 0.0:
		_player.seek(phase * _player.current_animation_length)
	_last_phase = phase


func _lean_into_turn(speed: float) -> void:
	var delta := get_physics_process_delta_time()
	var turning := angle_difference(_last_turn, rotation.y) / delta
	_last_turn = rotation.y
	var wanted := clampf(turning * speed / 9.8 * LEAN, -MOST_LEAN, MOST_LEAN)
	_lean = lerpf(_lean, 0.0 if _dead else wanted, 1.0 - exp(-7.0 * delta))
	# The model looks the other way than this node, so its lean is mirrored.
	model.rotation.z = -_lean


func _watch_steps(clip: StringName) -> void:
	if not CLIP_SPEEDS.has(clip) or clip == &"swim":
		return
	var phase := _player.current_animation_position / _player.current_animation_length
	for moment in STEP_MOMENTS:
		if (_last_phase < moment and phase >= moment) or (phase < _last_phase and (phase >= moment or _last_phase < moment)):
			footstep.emit()
	_last_phase = phase


func _watch_one_shot() -> void:
	if _one_shot == &"" or _hit_sent or not HIT_MOMENTS.has(_one_shot) or _player.current_animation != _one_shot:
		return
	if _player.current_animation_position / _player.current_animation_length >= HIT_MOMENTS[_one_shot]:
		_hit_sent = true
		action_hit.emit()


func _on_finished(clip: StringName) -> void:
	if clip == _one_shot:
		_one_shot = &""
