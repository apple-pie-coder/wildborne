class_name Weathered
extends RefCounted
## Gives imported models a skin that gets wet and carries snow. Leaves have their own
## shader and stay as they are.

const SOLID := preload("res://shaders/weathered.gdshader")
## For the trunks of trees, which have several models.
const DISSOLVING := preload("res://shaders/weathered_step.gdshader")

static var _meshes: Dictionary[Mesh, Mesh] = {}
static var _skins: Dictionary[BaseMaterial3D, ShaderMaterial] = {}
static var _dissolving: Dictionary[BaseMaterial3D, ShaderMaterial] = {}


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
		var skin := ShaderMaterial.new()
		skin.shader = DISSOLVING if dissolves else SOLID
		skin.set_shader_parameter(&"albedo", plain.albedo_color)
		skin.set_shader_parameter(&"albedo_picture", plain.albedo_texture)
		skin.set_shader_parameter(&"normal_picture", plain.normal_texture if plain.normal_enabled else null)
		skin.set_shader_parameter(&"normal_depth", plain.normal_scale if plain.normal_enabled else 0.0)
		skin.set_shader_parameter(&"roughness", plain.roughness)
		skin.set_shader_parameter(&"specular", plain.metallic_specular)
		skins[plain] = skin
	return skins[plain]
