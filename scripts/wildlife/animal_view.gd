class_name AnimalView
extends Node3D
## What an animal looks like: its model, its movements and its fur, with less of each the
## farther away it is.

const FUR_WITHIN := 24.0
const SHADOW_WITHIN := 60.0
const BLEND := 0.22
## Clips that are played once.
const ONCE: Array[StringName] = [&"attack", &"die"]

## Layers of fur on the present quality setting.
static var fur_layers: int = 10

var animal_name: String
var _player: AnimationPlayer
var _meshes: Array[MeshInstance3D] = []
var _kind: SpeciesDefinition
var _clip: StringName = &""
var _owed: float = 0.0
var _turn: int = 0
var _has_fur: bool = false
var _has_shadow: bool = true


func setup(kind: SpeciesDefinition, look: int) -> void:
	_kind = kind
	var scene := kind.models[posmod(look, kind.models.size())]
	animal_name = kind.coat
	var model := scene.instantiate() as Node3D
	# The models look along +Z, everything in the game moves along -Z.
	model.rotate_y(PI)
	add_child(model)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_player = model.find_child("AnimationPlayer") as AnimationPlayer
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip in _player.get_animation_list():
		_player.get_animation(clip).loop_mode = Animation.LOOP_NONE if clip in ONCE else Animation.LOOP_LINEAR
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D"):
		mesh.visibility_range_end = 190.0
		_meshes.append(mesh)
		AnimalCoat.dress(mesh, animal_name, 0)
	_turn = randi() % 4


func has_clip(clip: StringName) -> bool:
	return _player.has_animation(clip)


## Shows a clip at the pace of the real movement.
func show_clip(clip: StringName, speed: float = 0.0) -> void:
	if not _player.has_animation(clip):
		clip = &"idle"
	if clip != _clip:
		var phase := 0.0
		if _kind.clip_speeds.has(clip) and _kind.clip_speeds.has(_clip):
			phase = _player.current_animation_position / _player.current_animation_length
		_clip = clip
		_player.play(clip, BLEND)
		if phase > 0.0:
			_player.seek(phase * _player.current_animation_length)
		elif not clip in ONCE:
			# Nobody in a herd nods at the same moment.
			_player.seek(randf() * _player.current_animation_length)
	_player.speed_scale = clampf(speed / _kind.clip_speeds[clip], 0.55, 1.75) if _kind.clip_speeds.has(clip) else 1.0


func clip_share() -> float:
	return _player.current_animation_position / _player.current_animation_length if _player.is_playing() else 1.0


## Lies there as it fell, without falling again.
func lie_down() -> void:
	_clip = &"die"
	_player.play(&"die")
	_player.advance(10.0)


func update(delta: float, distance: float, is_seen: bool) -> void:
	_owed += delta
	_turn += 1
	var pause := 1 if distance < 28.0 else (2 if distance < 60.0 else 4)
	if not is_seen:
		pause = 10
	if _turn % pause == 0:
		_player.advance(_owed)
		_owed = 0.0
	var wants_fur := distance < FUR_WITHIN and is_seen and fur_layers > 0
	if wants_fur != _has_fur and (wants_fur or distance > FUR_WITHIN + 2.0 or not is_seen):
		_has_fur = wants_fur
		for mesh in _meshes:
			AnimalCoat.dress(mesh, animal_name, fur_layers if wants_fur else 0)
	if (distance < SHADOW_WITHIN) != _has_shadow:
		_has_shadow = not _has_shadow
		for mesh in _meshes:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _has_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
