class_name CloudShadow
extends MeshInstance3D
## Shadows of clouds over the land, as one sheet before the lens.

## The share of its light that sunlit land gets from the sky and not from the sun.
const FROM_THE_SKY := 0.4

## Not on the lowest quality. There only the sun gets weaker when a cloud covers it.
static var is_drawn: bool = true

## Whether the sheet can show sunny land that is brighter than the shade the player stands in.
## If not, the sun keeps its strength and the sheet darkens the shade around the player too.
static var can_brighten: bool = RenderingServer.get_current_rendering_method() != "mobile"

var _look := ShaderMaterial.new()


func _init() -> void:
	_look.shader = preload("res://shaders/cloud_shadow.gdshader")
	# After the water, before the haze below the surface.
	_look.render_priority = 90
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE
	mesh = sheet
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0
	visible = false


## How much of a cloud over the player the sun itself shows. The sheet does the rest. A weak
## sun looks right close by, but then sunny land far off has to be brightened, haze and all.
static func left_to_the_sun() -> float:
	if not is_drawn:
		return 1.0
	return 0.65 if can_brighten else 0.0


## `strength` is how much the sun counts at all, `here` how thick the cloud over the player is.
func show_clouds(noise: Texture2D, cover: float, towards_sun: Vector2, strength: float, here: float, haze: float) -> void:
	var takes := (1.0 - FROM_THE_SKY) * (1.0 - Clouds.THROUGH) * strength
	visible = is_drawn and takes > 0.01
	if not visible:
		return
	_look.set_shader_parameter(&"cloud_noise", noise)
	_look.set_shader_parameter(&"cloud_cover", cover)
	_look.set_shader_parameter(&"towards_sun", towards_sun)
	_look.set_shader_parameter(&"per_metre", Clouds.PER_METRE)
	_look.set_shader_parameter(&"takes", takes)
	_look.set_shader_parameter(&"here", 1.0 - takes * here * left_to_the_sun())
	_look.set_shader_parameter(&"haze", haze)
