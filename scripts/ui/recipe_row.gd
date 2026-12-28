class_name RecipeRow
extends Button
## One recipe in the list: picture, name and how many could be made right now.

var recipe: RecipeDefinition

var _count := WildTheme.label("", 18, WildTheme.MOSS, WildTheme.BOLD_FONT)
var _title: Label
var _icon := TextureRect.new()


func _init(p_recipe: RecipeDefinition, item: ItemDefinition) -> void:
	recipe = p_recipe
	toggle_mode = true
	custom_minimum_size = Vector2(0, 54)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_icon.texture = item.icon
	_icon.custom_minimum_size = Vector2(42, 42)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_icon)
	_title = WildTheme.label(item.display_name, 21)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.size_flags_vertical = Control.SIZE_FILL
	row.add_child(_title)
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count.size_flags_vertical = Control.SIZE_FILL
	row.add_child(_count)
	var gap := Control.new()
	gap.custom_minimum_size.x = 4
	row.add_child(gap)


## `possible` is how many the ingredients allow, `ready` whether nothing else is missing.
func show_state(possible: int, ready_to_make: bool) -> void:
	var can := possible > 0 and ready_to_make
	_count.text = str(possible) if can else ""
	_title.add_theme_color_override("font_color", WildTheme.TEXT if can else Color(WildTheme.MUTED, 0.75))
	_icon.modulate.a = 1.0 if can else 0.5
