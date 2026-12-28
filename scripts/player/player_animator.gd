class_name PlayerAnimator
extends Node3D
## Picks the animation for what the player is doing and holds the current item.

signal footstep
signal action_hit

const BLEND := 0.18
## Between standing, walking and running.
const PACE_BLEND := 0.28
## Share of the lean that physics would ask for in a turn, and the most there is.
const LEAN := 0.4
const MOST_LEAN := 0.15
## Speed each clip was recorded at, printed by tools/assets/build_character.py.
## Playback follows the real speed, so feet stay put.
const CLIP_SPEEDS: Dictionary[StringName, float] = {
	&"walk": 1.64, &"run": 3.51, &"sprint": 5.81, &"crouch_walk": 1.02, &"swim": 1.7,
}
## Moments in the clip, from 0 to 1, when a foot comes down.
const STEP_MOMENTS: PackedFloat32Array = [0.09, 0.58]
## When a one-off action takes effect.
const HIT_MOMENTS: Dictionary[StringName, float] = {&"chop": 0.5, &"gather": 0.58, &"drink": 0.62, &"eat": 0.55}

## How a tool lies in the right hand, printed by tools/assets/build_character.py.
const GRIP_POINT := Vector3(-0.019, -0.068, 0.077)
const GRIP_HANDLE := Vector3(0.506, 0.579, 0.639)
const GRIP_BLADE := Vector3(-0.43, -0.473, 0.769)
## Tool models stand upright, blade towards +Z. This spot goes into the palm.
const TOOL_HOLD_POINT := Vector3(0.0, 0.11, -0.044)

@export var model: Node3D
@export var hand: BoneAttachment3D

var _player: AnimationPlayer
var _one_shot: StringName = &""
var _hit_sent: bool = false
var _last_phase: float = 0.0
var _held_item: ItemDefinition
var _held_model: MeshInstance3D
var _dead: bool = false
var _skeleton: Skeleton3D
var _worn_models: Array[Node3D] = []
var _raised := RaisedArm.new()
var _last_turn: float = 0.0
var _lean: float = 0.0


func _ready() -> void:
	_player = model.find_child("AnimationPlayer") as AnimationPlayer
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	_player.playback_default_blend_time = BLEND
	_player.animation_finished.connect(_on_finished)
	var skeleton := model.find_child("Skeleton3D") as Skeleton3D
	_skeleton = skeleton
	for part in _clothes():
		part.visible = false
	skeleton.add_child(_raised)
	hand.reparent(skeleton, false)
	hand.bone_name = "RightHand"
	_player.play(&"idle")


func show_movement(body: Player) -> void:
	_raised.wanted = _held_item != null and _held_item.light_range > 0.0 and _one_shot == &"" and not _dead and body.mode != PlayerMovement.Mode.SWIMMING
	_watch_one_shot()
	var speed := Vector2(body.velocity.x, body.velocity.z).length()
	_lean_into_turn(speed if body.mode == PlayerMovement.Mode.GROUND else 0.0)
	if _dead or _one_shot != &"":
		return
	var clip := &"idle"
	match body.mode:
		PlayerMovement.Mode.SWIMMING:
			clip = &"swim" if speed > 0.5 else &"swim_idle"
		PlayerMovement.Mode.AIR:
			clip = &"fall" if body.velocity.y < -2.5 or _player.current_animation == &"fall" else _player.current_animation
		_:
			if body.is_crouching:
				clip = &"crouch_walk" if speed > 0.25 else &"crouch_idle"
			elif speed > 5.0:
				clip = &"sprint"
			elif speed > 2.6:
				clip = &"run"
			elif speed > 0.25:
				clip = &"walk"
	if clip == &"":
		clip = &"idle"
	_switch(clip)
	_player.speed_scale = clampf(speed / CLIP_SPEEDS[clip], 0.5, 1.6) if CLIP_SPEEDS.has(clip) else 1.0
	# The body rises to lie flat on the water while swimming.
	var lift := 0.42 if clip == &"swim" else 0.0
	model.position.y = lerpf(model.position.y, lift, 0.12)
	if _held_model != null:
		_held_model.visible = body.mode != PlayerMovement.Mode.SWIMMING
	_watch_steps(clip)


func play_action(clip: StringName) -> void:
	_play_once(clip)


func is_playing_action() -> bool:
	return HIT_MOMENTS.has(_one_shot)


func play_jump() -> void:
	_play_once(&"jump")


func play_landing() -> void:
	_play_once(&"land")


func play_death() -> void:
	_dead = true
	_one_shot = &""
	_player.speed_scale = 1.0
	_player.play(&"die", 0.25)


func revive() -> void:
	_dead = false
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
	# Only tools are carried in the hand. Food and materials stay in the pack.
	if item == null or not item.is_tool() or item.visual == null:
		return
	_held_model = MeshInstance3D.new()
	_held_model.mesh = item.visual.get_mesh()
	hand.add_child(_held_model)
	var grip := Basis(GRIP_HANDLE.cross(GRIP_BLADE), GRIP_HANDLE, GRIP_BLADE)
	_held_model.transform = Transform3D(grip, GRIP_POINT - grip * TOOL_HOLD_POINT)
	if item.light_range > 0.0:
		var flame := FireView.new(0.42, item.light_range)
		flame.keeps_upright = true
		_held_model.add_child(flame)
		flame.position = Vector3(0.0, _held_model.mesh.get_aabb().end.y - 0.07, TOOL_HOLD_POINT.z)
		flame.is_burning = true
		flame.settle()


## Puts hats and baskets on the body and shows the clothes that belong to the model.
func show_worn(equipment: Equipment) -> void:
	for node in _worn_models:
		node.queue_free()
	_worn_models.clear()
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
	_player.play(clip, PACE_BLEND if CLIP_SPEEDS.has(clip) or CLIP_SPEEDS.has(current) else BLEND)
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
