class_name BuildCard
extends PanelContainer
## Beside the view while a mallet is held: the chosen part, what it costs, why it does
## not fit, and the controls.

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
	_player.inventory.changed.connect(refresh)
	refresh()


func use_gamepad(gamepad: bool) -> void:
	_uses_gamepad = gamepad
	refresh()


func refresh() -> void:
	var builder := _player.builder
	if builder.plan == null:
		return
	var part := builder.chosen
	_picture.texture = part.icon
	_name.text = part.display_name
	_show_costs(part)
	var falling := builder.doomed.size() - 1
	if falling > 0:
		_problem.text = "%d other part%s would come down as well. Press again to do it." % [falling, "" if falling == 1 else "s"]
	else:
		_problem.text = builder.plan.problem
	_problem.visible = not _problem.text.is_empty()
	var lines: Array[Array] = [[&"use_item", "Build"], [&"turn_part", "Turn"], [&"build_menu", "Choose a part"]]
	if not builder.aimed.is_empty():
		lines.append([&"take_down", "Take down %s" % (builder.aimed["placed"] as PlacedPart).part.display_name.to_lower()])
	_show_keys(lines)


func _show_costs(part: BuildingPart) -> void:
	var parts: Array[Array] = []
	for id in part.cost:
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
	while _keys.get_child_count() < 8:
		_keys.add_child(WildTheme.label("", 17, WildTheme.TEXT if _keys.get_child_count() % 2 == 0 else WildTheme.MUTED))
	for i in 4:
		var key := _keys.get_child(i * 2) as Label
		var text := _keys.get_child(i * 2 + 1) as Label
		# Always four lines, so that the card does not jump about.
		key.text = InputActions.prompt(lines[i][0], _uses_gamepad) if i < lines.size() else " "
		text.text = lines[i][1] if i < lines.size() else ""
