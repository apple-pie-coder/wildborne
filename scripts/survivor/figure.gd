class_name Figure
extends Node3D
## The body of a survivor as it was chosen, with hair, beard and what is worn. It looks along +Z
## of its own, like every model, and knows nothing of the game around it.

const HAIR_SHADER := preload("res://shaders/hair.gdshader")
const FINE_SHADER := preload("res://shaders/fine_hair.gdshader")
const SKIN_SHADER := preload("res://shaders/skin.gdshader")
const EYE_SHADER := preload("res://shaders/eye.gdshader")
const HAIR_TINTS: Dictionary[StringName, Color] = {
	&"black": Color(0.125, 0.112, 0.106), &"dark_brown": Color(0.20, 0.145, 0.11), &"brown": Color(0.285, 0.21, 0.155), &"chestnut": Color(0.345, 0.195, 0.125),
	&"red": Color(0.47, 0.225, 0.115), &"blond": Color(0.72, 0.565, 0.375), &"grey": Color(0.53, 0.52, 0.505), &"white": Color(0.73, 0.72, 0.69),
}
## The iris near the pupil and at its rim.
const EYE_TINTS: Dictionary[StringName, Array] = {
	&"brown": [Color(0.40, 0.235, 0.12), Color(0.23, 0.135, 0.08)], &"amber": [Color(0.62, 0.41, 0.17), Color(0.42, 0.26, 0.12)], &"green": [Color(0.50, 0.43, 0.25), Color(0.33, 0.37, 0.27)],
	&"blue": [Color(0.50, 0.55, 0.54), Color(0.29, 0.39, 0.47)], &"grey": [Color(0.58, 0.59, 0.57), Color(0.39, 0.44, 0.47)],
}
const BROWN := Color(0.27, 0.19, 0.13)
## Brows are never as light as the hair above them.
const BROWS_AT_MOST := 0.42
const LASHES := Color(0.09, 0.07, 0.06)
## How much a shaved head still shows of its hair.
const SHAVED := 0.45
## Share of the shape of old age that a face has.
const AGEING: Dictionary[StringName, float] = {&"young": 0.0, &"middle": 0.42, &"old": 1.0}
## Seconds that the eyes stay open, at least and at most, and that they take to shut and open.
const OPEN_FOR := Vector2(2.2, 6.0)
const BLINK := 0.16

var looks: Looks
var body: BodyDefinition
var skeleton: Skeleton3D
var player: AnimationPlayer
## Held open or shut by whoever sleeps, is hurt or gasps for air, each from 0 to 1.
var eyes_shut: float = 0.0
var mouth_open: float = 0.0
var strain: float = 0.0

var _torso: MeshInstance3D
var _head: MeshInstance3D
var _hair: MeshInstance3D
var _beard: MeshInstance3D
var _worn: Dictionary[StringName, Array] = {}
var _until_blink: float = 3.0
var _shown := Vector3.ZERO
var _is_head_left_out: bool = false


static func of(wanted: Looks) -> Figure:
	var figure := Figure.new()
	figure._build(wanted)
	return figure


func _build(wanted: Looks) -> void:
	looks = wanted.copy()
	body = looks.definition()
	var model := (load(body.model_path()) as PackedScene).instantiate() as Node3D
	add_child(model)
	skeleton = model.find_child("Skeleton3D") as Skeleton3D
	player = model.find_child("AnimationPlayer") as AnimationPlayer
	_torso = skeleton.get_node("Survivor") as MeshInstance3D
	_head = skeleton.get_node("Face") as MeshInstance3D
	var tint := HAIR_TINTS[looks.hair_colour]
	var whiskers := _of_the_beard(tint)
	var skin := ShaderMaterial.new()
	skin.shader = SKIN_SHADER
	skin.set_shader_parameter(&"skin", load(body.skin_path(looks.skin, looks.age)))
	skin.set_shader_parameter(&"pores", load(BodyDefinition.FOLDER + "/pores.png"))
	skin.set_shader_parameter(&"hair_tint", tint)
	skin.set_shader_parameter(&"beard_tint", whiskers)
	skin.set_shader_parameter(&"scalp", SHAVED if looks.hair == &"" else 1.0)
	skin.set_shader_parameter(&"stubble", {&"": 0.0, &"stubble": 0.40}.get(looks.beard, 0.7))
	for part: MeshInstance3D in [_torso, _head]:
		for i in part.mesh.get_surface_count():
			match part.mesh.surface_get_material(i).resource_name:
				"skin":
					part.set_surface_override_material(i, skin)
				"eyes":
					var eyes := ShaderMaterial.new()
					eyes.shader = EYE_SHADER
					eyes.set_shader_parameter(&"parts", load(BodyDefinition.FOLDER + "/eye.png"))
					eyes.set_shader_parameter(&"inner", EYE_TINTS[looks.eyes][0])
					eyes.set_shader_parameter(&"outer", EYE_TINTS[looks.eyes][1])
					part.set_surface_override_material(i, eyes)
				"brows":
					part.set_surface_override_material(i, _strands(tint.lerp(BROWN, 0.45) * minf(1.0, BROWS_AT_MOST / tint.v), FINE_SHADER))
				"lashes":
					part.set_surface_override_material(i, _strands(LASHES, FINE_SHADER))
	if looks.hair != &"":
		_hair = _attach("hair_" + looks.hair)[0]
		_hair.set_surface_override_material(0, _strands(tint))
	if looks.beard in [&"short", &"full"]:
		_beard = _attach("beard_" + looks.beard)[0]
		_beard.set_surface_override_material(0, _strands(whiskers))
	for part: MeshInstance3D in [_head, _hair, _beard]:
		_shape(part, looks.face, 1.0)
		_shape(part, &"old", AGEING[looks.age])


## Shows the garments that belong to the body, by the names of their meshes, and no others.
func wear(parts: Array[StringName]) -> void:
	for part: StringName in _worn.keys():
		if part not in parts:
			for mesh: MeshInstance3D in _worn[part]:
				mesh.queue_free()
			_worn.erase(part)
	for part in parts:
		if not _worn.has(part):
			_worn[part] = _attach(String(part).trim_suffix("Over").to_snake_case(), part)


func worn_meshes(part: StringName) -> Array:
	return _worn.get(part, [])


## How worn a garment looks, from 0 for new to 1 for rags.
func show_wear(part: StringName, wear: float) -> void:
	for mesh: MeshInstance3D in _worn.get(part, []):
		WornCloth.show(mesh, wear)


## A hat needs hair that lies flat, and a basket on the back leaves no room for a long braid.
func press_hair(is_pressed: bool, has_pack: bool = false) -> void:
	_shape(_hair, &"over_pack", 1.0 if has_pack else 0.0)
	_shape(_hair, &"under_hat", 1.0 if is_pressed else 0.0)
	if _hair != null and looks.hair == &"curls":
		_hair.visible = not is_pressed


## Seen through its own eyes the body is drawn without the head, which still casts its shadow.
func leave_out_head(leave: bool) -> void:
	_is_head_left_out = leave
	for part: MeshInstance3D in [_head, _hair, _beard]:
		if part != null:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if leave else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func is_head_left_out() -> bool:
	return _is_head_left_out


## The middle between the eyes, in the axes of the head.
func between_eyes() -> Vector3:
	for i in _head.mesh.get_surface_count():
		if _head.mesh.surface_get_material(i).resource_name == "eyes":
			var points := _head.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array
			var box := AABB(points[0], Vector3.ZERO)
			for point in points:
				box = box.expand(point)
			return skeleton.get_bone_global_rest(skeleton.find_bone("Head")).affine_inverse() * box.get_center()
	return Vector3(0.0, 0.07, 0.09)


func _process(delta: float) -> void:
	_until_blink -= delta
	if _until_blink < -BLINK:
		_until_blink = randf_range(OPEN_FOR.x, OPEN_FOR.y)
	var lids := maxf(eyes_shut, 1.0 - absf(_until_blink / BLINK * 2.0 + 1.0) if _until_blink < 0.0 else 0.0)
	var wanted := Vector3(lids, move_toward(_shown.y, mouth_open, delta * 7.0), move_toward(_shown.z, strain, delta * 7.0))
	if wanted.is_equal_approx(_shown) or _is_head_left_out:
		return
	_shown = wanted
	for part: MeshInstance3D in [_head, _beard]:
		_shape(part, &"blink", wanted.x * (1.0 - 0.45 * wanted.z))
		_shape(part, &"gasp", wanted.y)
		_shape(part, &"strain", wanted.z)


func _shape(part: MeshInstance3D, title: StringName, amount: float) -> void:
	if part == null or title == &"":
		return
	var index := part.find_blend_shape_by_name(title)
	if index >= 0:
		part.set_blend_shape_value(index, amount)


## Hair of one colour. It is drawn by its own shader, from one picture for all that grows on a head.
static func _strands(tint: Color, shader: Shader = HAIR_SHADER) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"strands", load(BodyDefinition.FOLDER + "/strands.png"))
	material.set_shader_parameter(&"tint", tint)
	return material


## A beard is a little darker and redder than the hair, but white hair has a white one.
static func _of_the_beard(tint: Color) -> Color:
	return (tint * 0.86).lerp(BROWN, 0.22 * clampf(tint.s * 3.0, 0.0, 1.0))


## Hangs the meshes of a file on this skeleton. `only` takes the one with this name.
func _attach(file: String, only: StringName = &"") -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	var root := (load(body.part_path(file)) as PackedScene).instantiate()
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if only != &"" and part.name != only:
			continue
		part.owner = null
		part.get_parent().remove_child(part)
		skeleton.add_child(part)
		part.skeleton = part.get_path_to(skeleton)
		found.append(part)
	root.free()
	return found
