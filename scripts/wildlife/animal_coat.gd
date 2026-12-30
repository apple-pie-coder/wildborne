class_name AnimalCoat
extends RefCounted
## Layered fur for animals seen from close by. The layers are extra passes of the coat's
## material, so they follow every movement and need no nodes of their own.

const SHADER := preload("res://shaders/fur.gdshader")
## Length of the longest hair in metres, and how fine it is.
const HAIR: Dictionary[String, Vector2] = {
	"wolf": Vector2(0.040, 520.0), "fox": Vector2(0.034, 520.0), "boar": Vector2(0.036, 420.0), "hare": Vector2(0.013, 560.0),
	"goat": Vector2(0.030, 480.0),
}

## How much their hairs are banded, dark at the tip.
const BANDED: Dictionary[String, float] = {"wolf": 0.85, "fox": 0.25, "boar": 0.7, "hare": 0.6, "goat": 0.35}

## Materials are shared by all animals of a kind.
static var _made: Dictionary[String, Material] = {}


## No layers leave the bare skin, for animals farther away.
static func dress(mesh: MeshInstance3D, animal: String, layers: int, tint := Color.WHITE) -> void:
	for i in mesh.mesh.get_surface_count():
		var skin := mesh.mesh.surface_get_material(i) as BaseMaterial3D
		if skin == null or skin.albedo_texture == null or skin.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var key := "%s:%d:%d:%s" % [animal, layers, skin.get_rid().get_id(), tint.to_html(false)]
		if not _made.has(key):
			var unit := absf(mesh.global_basis.get_scale().x)
			var next: ShaderMaterial = null
			for k in range(layers if HAIR.has(animal) else 0, 0, -1):
				var fur := ShaderMaterial.new()
				fur.shader = SHADER
				fur.set_shader_parameter(&"coat", skin.albedo_texture)
				fur.set_shader_parameter(&"layer", float(k) / layers)
				fur.set_shader_parameter(&"hair_metres", HAIR[animal].x)
				fur.set_shader_parameter(&"hairs", HAIR[animal].y)
				fur.set_shader_parameter(&"unit", unit)
				fur.set_shader_parameter(&"tint", tint)
				fur.set_shader_parameter(&"banded", BANDED.get(animal, 0.0))
				fur.next_pass = next
				next = fur
			var base := skin.duplicate() as BaseMaterial3D
			# The mesh keeps the length of the hair there, not a colour.
			base.vertex_color_use_as_albedo = false
			base.albedo_color *= tint
			# Without this the bare skin shines grey next to the matt hair.
			base.metallic_specular = 0.12 if HAIR.has(animal) else 0.25
			base.next_pass = next
			_made[key] = base
		mesh.set_surface_override_material(i, _made[key])
