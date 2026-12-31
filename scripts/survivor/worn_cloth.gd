class_name WornCloth
extends RefCounted
## Shows on a garment how worn it is. What is as good as new keeps its own material.

const SHADER := preload("res://shaders/worn_cloth.gdshader")
## Below this wear nobody sees a difference.
const VISIBLE_FROM := 0.12
## Patches along the picture of a material, where the usual number does not suit it.
const PATCHES: Dictionary[String, float] = {"cape_reeds": 6.0, "cape_lining": 6.0}
const USUAL_PATCHES := 9.0


## `wear` is 0 for new and 1 for rags.
static func show(garment: MeshInstance3D, wear: float) -> void:
	if garment == null or garment.mesh == null:
		return
	for i in garment.mesh.get_surface_count():
		if wear < VISIBLE_FROM:
			garment.set_surface_override_material(i, null)
			continue
		var worn := garment.get_surface_override_material(i) as ShaderMaterial
		if worn == null:
			var plain := garment.mesh.surface_get_material(i) as BaseMaterial3D
			if plain == null:
				continue
			worn = _made_from(plain)
			garment.set_surface_override_material(i, worn)
		worn.set_shader_parameter(&"wear", wear)


static func _made_from(plain: BaseMaterial3D) -> ShaderMaterial:
	var worn := ShaderMaterial.new()
	worn.shader = SHADER
	worn.set_shader_parameter(&"albedo", plain.albedo_color)
	worn.set_shader_parameter(&"albedo_picture", plain.albedo_texture)
	worn.set_shader_parameter(&"roughness", plain.roughness)
	worn.set_shader_parameter(&"specular", plain.metallic_specular)
	worn.set_shader_parameter(&"patches", PATCHES.get(plain.resource_name, USUAL_PATCHES))
	# Cords, toggles and bone have no picture. They get dull, but do not tear.
	worn.set_shader_parameter(&"tears", 1.0 if plain.albedo_texture != null else 0.0)
	return worn
