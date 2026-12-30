class_name AnimalView
extends Node3D
## What an animal looks like: its model, its movements and its fur, with less of each the
## farther away it is.

const FUR_WITHIN := 24.0
const SHADOW_WITHIN := 60.0
## Feet are set on the ground one by one as long as somebody could see it.
const FEET_WITHIN := 26.0
## How much bigger the head of a newborn is than the rest of it.
const YOUNG_HEAD := 1.32
## Parts of a model that are only seen when it wears them.
const GEAR: Array[StringName] = [&"halter", &"reins", &"bags"]
const HEADS: Array[String] = ["Head", "Head_2", "head", "Skull"]
const BLEND := 0.22
## Clips that are played once.
const ONCE: Array[StringName] = [&"attack", &"die"]

## Layers of fur on the present quality setting.
static var fur_layers: int = 10

var animal_name: String
## Height of the ground at x and z. Without it the feet stay as the movements have them.
var ground := Callable()
var _player: AnimationPlayer
var _meshes: Array[MeshInstance3D] = []
var _kind: SpeciesDefinition
var _clip: StringName = &""
var _owed: float = 0.0
var _turn: int = 0
var _has_fur: bool = false
var _tint := Color.WHITE
var _feet: AnimalFeet
var _skeleton: Skeleton3D
var _gear: Dictionary[StringName, MeshInstance3D] = {}
var _has_shadow: bool = true


func setup(kind: SpeciesDefinition, look: int) -> void:
	_kind = kind
	var scene := kind.models[posmod(look, kind.models.size())]
	animal_name = kind.coat
	_tint = kind.tint(look)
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
		if StringName(mesh.name) in GEAR:
			mesh.visible = false
			_gear[StringName(mesh.name)] = mesh
			continue
		_meshes.append(mesh)
		AnimalCoat.dress(mesh, animal_name, 0, _tint)
	_skeleton = model.find_children("*", "Skeleton3D")[0] as Skeleton3D
	if kind.medium == SpeciesDefinition.Medium.LAND:
		_feet = AnimalFeet.new(_skeleton)
	_turn = randi() % 4


## `size` is the whole of it, `grown` how far it has come, 0 to 1.
func grow(size: float, grown: float) -> void:
	scale = Vector3.ONE * size
	for name_ in HEADS:
		var bone := _skeleton.find_bone(name_)
		if bone >= 0:
			_skeleton.set_bone_pose_scale(bone, Vector3.ONE * lerpf(YOUNG_HEAD, 1.0, clampf(grown, 0.0, 1.0)))


func wear(what: StringName, is_on: bool) -> void:
	if _gear.has(what):
		_gear[what].visible = is_on


## Where a bone is now.
func bone_place(bone: String) -> Vector3:
	var index := _skeleton.find_bone(bone)
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(index).origin if index >= 0 else global_position


## Where a point of something worn, drawn as it was modelled and moving with `bone`, is now.
func worn_place(what: StringName, bone: String, modelled: Vector3) -> Vector3:
	var index := _skeleton.find_bone(bone)
	if index < 0 or not _gear.has(what):
		return global_position
	var skin := _gear[what].skin
	for i in skin.get_bind_count():
		if skin.get_bind_bone(i) == index or skin.get_bind_name(i) == bone:
			return _skeleton.global_transform * (_skeleton.get_bone_global_pose(index) * (skin.get_bind_pose(i) * modelled))
	return bone_place(bone)


## Where its feet are now, and how high they are over the ground on a flat floor.
func legs() -> PackedVector3Array:
	return _feet.places() if _feet != null else PackedVector3Array()


func sole() -> float:
	return _feet.sole() if _feet != null else 0.0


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
	_player.speed_scale = clampf(speed / (_kind.clip_speeds[clip] * scale.x), 0.55, 1.75) if _kind.clip_speeds.has(clip) else 1.0


func clip_seconds(clip: StringName) -> float:
	return _player.get_animation(clip).length if _player.has_animation(clip) else 0.0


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
		if _feet != null and ground.is_valid():
			position.y = -_feet.settle((get_parent() as Node3D).global_transform, ground, _owed) if distance < FEET_WITHIN and is_seen else 0.0
		_owed = 0.0
	var wants_fur := distance < FUR_WITHIN and is_seen and fur_layers > 0
	if wants_fur != _has_fur and (wants_fur or distance > FUR_WITHIN + 2.0 or not is_seen):
		_has_fur = wants_fur
		for mesh in _meshes:
			AnimalCoat.dress(mesh, animal_name, fur_layers if wants_fur else 0, _tint)
	if (distance < SHADOW_WITHIN) != _has_shadow:
		_has_shadow = not _has_shadow
		for mesh in _meshes:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _has_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
