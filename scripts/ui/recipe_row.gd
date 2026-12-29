class_name RecipeRow
extends Button
## One recipe in the list: what it makes, and beside it what it is made from.

enum State { READY, WITH_PARTS, MISSING, UNKNOWN }

const COLOURS: Dictionary[State, Color] = {State.READY: WildTheme.MOSS, State.WITH_PARTS: WildTheme.EMBER, State.MISSING: Color(1, 1, 1, 0.08), State.UNKNOWN: Color(1, 1, 1, 0.03)}

var recipe: RecipeDefinition

var _edge := ColorRect.new()
var _title: Label
var _icon := TextureRect.new()
var _amounts: Dictionary[StringName, Label] = {}
var _pictures: Dictionary[StringName, TextureRect] = {}


## `place` says where it is made when that is not here.
func _init(p_recipe: RecipeDefinition, item: ItemDefinition, place: String = "") -> void:
	recipe = p_recipe
	toggle_mode = true
	custom_minimum_size = Vector2(0, 58)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_edge.offset_left = 1
	_edge.offset_right = 5
	_edge.offset_top = 1
	_edge.offset_bottom = -1
	add_child(_edge)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 14
	row.offset_right = -12
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	show_picture(_icon, item.icon, 46)
	row.add_child(_icon)
	var given := recipe.results[recipe.main_result()]
	_title = WildTheme.label(Session.recipes.title(recipe) + (" ×%d" % given if given > 1 else ""), 20)
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", -3)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(words)
	words.add_child(_title)
	if not place.is_empty():
		words.add_child(WildTheme.label(place, 16, WildTheme.MUTED))
	# With many of them the name still needs room.
	var is_tight := recipe.ingredients.size() > 3
	if is_tight:
		row.add_theme_constant_override("separation", 5)
	for id in recipe.ingredients:
		var part := HBoxContainer.new()
		part.add_theme_constant_override("separation", 3)
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := TextureRect.new()
		show_picture(icon, Session.catalogue.find(id).icon, 25 if is_tight else 32)
		part.add_child(icon)
		var amount := WildTheme.label(str(recipe.ingredients[id]), 18, WildTheme.TEXT, WildTheme.BOLD_FONT)
		amount.custom_minimum_size.x = 0 if is_tight else 20
		part.add_child(amount)
		row.add_child(part)
		_amounts[id] = amount
		_pictures[id] = icon


func show_state(state: State, pack: Inventory) -> void:
	_edge.color = COLOURS[state]
	var is_dim := state == State.MISSING or state == State.UNKNOWN
	_title.add_theme_color_override("font_color", WildTheme.shown(Color(WildTheme.MUTED, 0.85 if state == State.MISSING else 0.6) if is_dim else WildTheme.TEXT))
	# Only the outline of what nobody has explained yet.
	_icon.modulate = Color(0.32, 0.32, 0.32, 0.8) if state == State.UNKNOWN else Color(1, 1, 1, 0.6 if is_dim else 1.0)
	for id in _amounts:
		(_amounts[id].get_parent() as Control).visible = state != State.UNKNOWN
	for id in _amounts:
		var has := CraftingQueue.is_free or pack.count_of(id) >= recipe.ingredients[id]
		_amounts[id].add_theme_color_override("font_color", WildTheme.MOSS if has else (WildTheme.EMBER if state == State.WITH_PARTS else WildTheme.DANGER))
		_pictures[id].modulate.a = 1.0 if has else 0.65


## Shows a picture as a whole in a square.
static func show_picture(rect: TextureRect, texture: Texture2D, side: float) -> void:
	rect.texture = texture
	rect.custom_minimum_size = Vector2(side, side)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
