class_name PartTile
extends Button
## One thing a recipe needs: its picture, where it comes from, and whether it is there.
## Pressing it leads to how it is made.

const HEIGHT := 56.0
## On one line, where several have to be seen at once.
const LOW := 37.0


## `leads_on` when pressing it shows something. Without that it is only read.
func _init(icon_: Texture2D, title: String, from: String, state: String, colour: Color, leads_on: bool, is_low: bool = false) -> void:
	custom_minimum_size.y = LOW if is_low else HEIGHT
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	disabled = not leads_on
	focus_mode = Control.FOCUS_ALL if leads_on else Control.FOCUS_NONE
	add_theme_stylebox_override("disabled", WildTheme.box(Color(1, 1, 1, 0.025), 4, Color(WildTheme.LINE, 0.07), 12, 20))
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10
	row.offset_right = -12
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var picture := TextureRect.new()
	RecipeRow.show_picture(picture, icon_, 32 if is_low else 42)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(picture)
	var words := BoxContainer.new()
	words.vertical = not is_low
	words.add_theme_constant_override("separation", 10 if is_low else -2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(words)
	words.add_child(WildTheme.label(title, 19))
	if not from.is_empty():
		var source := WildTheme.label(from, 16, WildTheme.MUTED)
		source.clip_text = true
		source.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		source.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		words.add_child(source)
		tooltip_text = from
	for text: Array in [[state, colour, 19], ["›" if leads_on else " ", WildTheme.MUTED, 24]]:
		var shown := WildTheme.label(text[0], text[2], text[1], WildTheme.BOLD_FONT)
		shown.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		shown.custom_minimum_size.x = 10
		row.add_child(shown)
