class_name Weathered
extends RefCounted
## Gives imported models a skin that gets wet and carries snow. Leaves have their own
## shader and stay as they are.

const SOLID := preload("res://shaders/weathered.gdshader")
## For the trunks of trees, which have several models.
const DISSOLVING := preload("res://shaders/weathered_step.gdshader")
## For houses, which wear out: their roofs, everything else, and thin hide in windows.
const ROOF := preload("res://shaders/weathered_part.gdshader")
const PART := preload("res://shaders/part.gdshader")
const PANE := preload("res://shaders/pane.gdshader")
## How materials wear, by their names in the models. See shaders/wear.gdshaderinc.
const STRAW: PackedStringArray = ["thatch", "straw"]
const STONE: PackedStringArray = ["masonry", "flagstone"]
const PANE_NAME := "stretched_hide"

static var _meshes: Dictionary[Mesh, Mesh] = {}
static var _skins: Dictionary[BaseMaterial3D, ShaderMaterial] = {}
static var _dissolving: Dictionary[BaseMaterial3D, ShaderMaterial] = {}
static var _roofs: Dictionary[Mesh, Mesh] = {}
static var _parts: Dictionary[Mesh, Mesh] = {}
static var _part_skins: Dictionary[Array, ShaderMaterial] = {}


## The same mesh for outdoors. Made once.
static func of(mesh: Mesh, dissolves: bool = false) -> Mesh:
	if mesh == null or DisplayServer.get_name() == "headless":
		return mesh
	if not _meshes.has(mesh):
		var result := mesh
		for i in mesh.get_surface_count():
			var plain := mesh.surface_get_material(i) as BaseMaterial3D
			if plain == null or plain.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or plain.emission_enabled or plain.cull_mode != BaseMaterial3D.CULL_BACK:
				continue
			if result == mesh:
				result = mesh.duplicate() as Mesh
			result.surface_set_material(i, _skin(plain, dissolves))
		_meshes[mesh] = result
	return _meshes[mesh]


static func _skin(plain: BaseMaterial3D, dissolves: bool) -> ShaderMaterial:
	var skins := _dissolving if dissolves else _skins
	if not skins.has(plain):
		skins[plain] = _dressed(plain, DISSOLVING if dissolves else SOLID)
	return skins[plain]


static func _dressed(plain: BaseMaterial3D, shader: Shader) -> ShaderMaterial:
	var skin := ShaderMaterial.new()
	skin.shader = shader
	skin.set_shader_parameter(&"albedo", plain.albedo_color)
	skin.set_shader_parameter(&"albedo_picture", plain.albedo_texture)
	skin.set_shader_parameter(&"normal_picture", plain.normal_texture if plain.normal_enabled else null)
	skin.set_shader_parameter(&"normal_depth", plain.normal_scale if plain.normal_enabled else 0.0)
	skin.set_shader_parameter(&"roughness", plain.roughness)
	skin.set_shader_parameter(&"specular", plain.metallic_specular)
	return skin


## The mesh of a part of a house, that shows how worn it is. Made once for roofs and once for
## the rest.
static func of_part(mesh: Mesh, is_roof: bool) -> Mesh:
	if mesh == null or DisplayServer.get_name() == "headless":
		return mesh
	var known := _roofs if is_roof else _parts
	if not known.has(mesh):
		var result := mesh.duplicate() as Mesh
		for i in mesh.get_surface_count():
			var plain := mesh.surface_get_material(i) as BaseMaterial3D
			if plain != null:
				var has_numbers := (mesh as ArrayMesh).surface_get_format(i) & Mesh.ARRAY_FORMAT_TEX_UV2 != 0
				result.surface_set_material(i, _part_skin(plain, is_roof, has_numbers))
		known[mesh] = result
	return known[mesh]


static func _part_skin(plain: BaseMaterial3D, is_roof: bool, has_numbers: bool) -> ShaderMaterial:
	var key := [plain, is_roof, has_numbers]
	if not _part_skins.has(key):
		var title := plain.resource_name
		var is_pane := title == PANE_NAME
		var skin := _dressed(plain, PANE if is_pane else (ROOF if is_roof else PART))
		skin.set_shader_parameter(&"wears_as", 1 if title in STRAW else (2 if has_numbers else (3 if title in STONE else 0)))
		_part_skins[key] = skin
	return _part_skins[key]
