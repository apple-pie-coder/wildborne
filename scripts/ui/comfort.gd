extends CanvasLayer
## Autoload "Comfort". What makes the picture easier to see for this player, over every
## screen: other colours, and bigger and brighter text.

const ABOVE_ALL := 90

var _colours := ColorRect.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = ABOVE_ALL
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/colour_help.gdshader")
	_colours.material = look
	_colours.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_colours.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_colours)
	Settings.changed.connect(_apply)
	_apply()


func _apply() -> void:
	WildTheme.adopt_settings(get_tree().root)
	var kind: int = Settings.read(&"colour_help")
	# Switched off it costs nothing at all.
	_colours.visible = kind > 0
	(_colours.material as ShaderMaterial).set_shader_parameter(&"kind", kind)
	(_colours.material as ShaderMaterial).set_shader_parameter(&"strength", Settings.read(&"colour_strength"))
