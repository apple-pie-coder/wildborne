class_name BuildCard
extends PanelContainer
## Beside the view while a mallet is held: the chosen part, what it costs, why it does
## not fit, and the controls. Or what taking down would do.

var _player: Player
var _picture := TextureRect.new()
var _name := WildTheme.label("", 23)
var _costs := HBoxContainer.new()
var _problem := WildTheme.label("", 18, WildTheme.EMBER)
var _keys := GridContainer.new()
var _uses_gamepad: bool = false
var _shown_costs: String = ""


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
	words.add_child(_name)
	_costs.add_theme_constant_override("separation", 10)
	words.add_child(_costs)
	_problem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_problem.custom_minimum_size.x = 270
	column.add_child(_problem)
	_keys.columns = 2
	_keys.add_theme_constant_override("h_separation", 10)
	_keys.add_theme_constant_override("v_separation", 3)
	column.add_child(_keys)
	_player.builder.view_changed.connect(refresh)
	_player.builder.chosen_changed.connect(refresh)
	_player.builder.removal_changed.connect(refresh)
	_player.inventory.changed.connect(refresh)
	refresh()


func use_gamepad(gamepad: bool) -> void:
	_uses_gamepad = gamepad
	refresh()


func refresh() -> void:
	var builder := _player.builder
	if builder.is_removing:
		_show_removing(builder)
		return
	if builder.plan == null:
		return
	var part := builder.chosen
	_picture.texture = part.icon
	_name.text = part.display_name
	_costs.visible = true
	_show_costs(part)
	_say(_warning(builder) if not builder.doomed.is_empty() else builder.plan.problem, WildTheme.EMBER)
	var turn := "Turn"
	if part.layer == BuildingPart.Layer.ROOF and not builder.plan.way.is_empty():
		turn = "Other roof (now %s)" % builder.plan.way
	elif not builder.plan.way.is_empty() and builder.plan.problem.is_empty() and builder.doomed.is_empty():
		turn = "Turn it freely"
		_say(builder.plan.way, WildTheme.MUTED)
	_show_keys([[&"use_item", "Build"], [&"turn_part", turn], [&"build_menu", "Choose a part"], [&"take_down", "Take down what you look at"]])


func _show_removing(builder: PlayerBuilder) -> void:
	_picture.texture = Session.catalogue.find(&"mallet").icon
	_name.text = "Taking down"
	_costs.visible = false
	var warning := _warning(builder)
	if warning.is_empty():
		_say("All it took comes back into your pack.", WildTheme.MUTED)
	else:
		_say(warning, WildTheme.EMBER)
	_show_keys([[&"use_item", "Take down what is red"], [&"build_menu", "Back to building"]])


## What else would come down with the part in view.
static func _warning(builder: PlayerBuilder) -> String:
	var asks := not builder.doomed.is_empty()
	var others := builder.doomed.size() - 1 if asks else (builder.removal.falling.size() - 1 if builder.removal != null else 0)
	if others <= 0:
		return ""
	return "%s other part%s rest%s on it and would come down as well.%s" % [others, "" if others == 1 else "s", "s" if others == 1 else "", " Press again to do it." if asks else ""]


func _say(text: String, colour: Color) -> void:
	_problem.text = text
	_problem.visible = not text.is_empty()
	_problem.add_theme_color_override("font_color", WildTheme.shown(colour))


func _show_costs(part: BuildingPart) -> void:
	var parts: Array[Array] = []
	for id in PlayerBuilder.cost_of(part):
		parts.append([id, _player.inventory.count_of(id), part.cost[id]])
	if str(parts) == _shown_costs:
		return
	_shown_costs = str(parts)
	for child in _costs.get_children():
		child.free()
	for entry in parts:
		var icon := TextureRect.new()
		icon.texture = Session.catalogue.find(entry[0]).icon
		icon.custom_minimum_size = Vector2(26, 26)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 3)
		pair.add_child(icon)
		pair.add_child(WildTheme.label("%d/%d" % [entry[1], entry[2]], 18, WildTheme.MOSS if entry[1] >= entry[2] else WildTheme.DANGER, WildTheme.BOLD_FONT))
		_costs.add_child(pair)


func _show_keys(lines: Array[Array]) -> void:
	# On the screen the buttons themselves show it, except for the shape of a roof.
	if InputActions.by_touch and not _uses_gamepad:
		lines = lines.filter(func(line: Array) -> bool: return line[0] == &"turn_part" and line[1] != "Turn")
	while _keys.get_child_count() < lines.size() * 2:
		_keys.add_child(WildTheme.label("", 17, WildTheme.TEXT if _keys.get_child_count() % 2 == 0 else WildTheme.MUTED))
	for i in _keys.get_child_count():
		var label := _keys.get_child(i) as Label
		label.visible = i < lines.size() * 2
		if label.visible:
			label.text = InputActions.prompt(lines[i >> 1][0], _uses_gamepad) if i % 2 == 0 else lines[i >> 1][1]
