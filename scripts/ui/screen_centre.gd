class_name ScreenCentre
extends CenterContainer
## Fills its parent and centres what is inside. Something too large for the window,
## with a big interface size or on a small screen, is made to fit instead of cut off.

const EDGE := 12.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_parent_control().resized.connect(fit)
	minimum_size_changed.connect(fit)
	fit()


func fit() -> void:
	var space := get_parent_control().size
	var needed := get_combined_minimum_size() + Vector2.ONE * EDGE * 2.0
	var share := clampf(minf(space.x / needed.x, space.y / needed.y), 0.2, 1.0)
	scale = Vector2.ONE * share
	# Drawn smaller, it has to reach further to cover the same window.
	anchor_right = 1.0 / share
	anchor_bottom = 1.0 / share
	offset_right = 0.0
	offset_bottom = 0.0
