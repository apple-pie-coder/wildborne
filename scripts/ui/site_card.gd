class_name SiteCard
extends PanelContainer
## Beside the view while a place is looked for: what will stand there, whether it fits, and
## the controls.

var _player: Player
var _picture := TextureRect.new()
var _title := WildTheme.label("", 23)
var _time := WildTheme.label("", 18, WildTheme.MUTED)
var _note := WildTheme.label("", 18)
var _keys := GridContainer.new()
## For fingers, whose buttons have no names.
var _hint := WildTheme.label("", 17, WildTheme.MUTED)
var _uses_gamepad: bool = false


func setup(player: Player) -> void:
	_player = player
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", WildTheme.box(Color(0.04, 0.05, 0.04, 0.72), 5, WildTheme.LINE, 14, 16))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	_picture.custom_minimum_size = Vector2(64, 64)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top.add_child(_picture)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 2)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(words)
	words.add_child(_title)
	words.add_child(_time)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.x = 270
	column.add_child(_note)
	_keys.columns = 2
	_keys.add_theme_constant_override("h_separation", 10)
	_keys.add_theme_constant_override("v_separation", 3)
	column.add_child(_keys)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_hint)
	for i in 6:
		_keys.add_child(WildTheme.label("", 17, WildTheme.TEXT if i % 2 == 0 else WildTheme.MUTED))
	_player.sites.view_changed.connect(refresh)
	refresh()


func use_gamepad(gamepad: bool) -> void:
	_uses_gamepad = gamepad
	refresh()


func refresh() -> void:
	var sites := _player.sites
	if not sites.is_choosing():
		return
	_picture.texture = Session.recipes.picture_item(sites.recipe).icon
	_title.text = sites.definition.display_name
	_time.text = time_text(sites.recipe, _player.crafting.pace)
	var fits := sites.spot.fits()
	_note.text = note_of(sites.definition, sites.spot) if fits else sites.spot.problem
	_note.add_theme_color_override("font_color", WildTheme.shown(WildTheme.MOSS if fits else WildTheme.EMBER))
	var lines: Array[Array] = [[&"use_item", "Build it here"], [&"turn_part", "Turn it"], [&"take_down", "Not now"]]
	_keys.visible = _uses_gamepad or not InputActions.by_touch
	_hint.visible = not _keys.visible
	_hint.text = "Tap its picture to build it here%s" % (", or the arrow to turn it" if sites.can_turn() else "")
	for i in lines.size():
		for side in 2:
			var label := _keys.get_child(i * 2 + side) as Label
			label.visible = lines[i][0] != &"turn_part" or sites.can_turn()
			label.text = InputActions.prompt(lines[i][0], _uses_gamepad) if side == 0 else lines[i][1]


static func time_text(recipe: RecipeDefinition, pace: float) -> String:
	return "Done at once" if CraftingQueue.is_instant else "%s of work" % WorkStrip.time_text(recipe.minutes / (WorldClock.LIVED_PER_SECOND * pace))


## What is good to know about the place, when nothing is wrong with it.
static func note_of(definition: StationDefinition, spot: StationSpot) -> String:
	if definition.backs_to_wall:
		return "It fits here, with its back to the wall." if spot.is_at_wall else "It fits. Better still, look at a wall from inside: it goes against it."
	if definition.most_water > 0 and definition.seeps_minutes <= 0.0 and definition.drips_minutes <= 0.0:
		return "It fits. Under the open sky the rain fills it."
	if definition.floats:
		return "It fits. The water is deep enough."
	return "It fits here."
