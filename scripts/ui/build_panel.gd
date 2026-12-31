class_name BuildPanel
extends ScreenCentre
## All parts to build with, sorted into groups, and what the one in view costs.

signal closed

const GROUP_NAMES: Dictionary[BuildingPart.Group, String] = {
	BuildingPart.Group.BASE: "Floors and stairs", BuildingPart.Group.WALLS: "Walls and fences",
	BuildingPart.Group.OPENINGS: "Doors and windows", BuildingPart.Group.ROOFS: "Roofs",
}
const TILE := Vector2(118, 126)
const COLUMNS := 6
const HEIGHT := 470.0
const LEAST_HEIGHT := 380.0
const AROUND := 130.0

var _player: Player
var _tiles: Dictionary[BuildingPart, Button] = {}
var _seen: BuildingPart
var _scroll := ScrollContainer.new()
var _picture := TextureRect.new()
var _name := WildTheme.heading("", 28)
var _facts := WildTheme.label("", 18, WildTheme.EMBER)
var _text := WildTheme.label("", 19, WildTheme.MUTED)
var _needs := VBoxContainer.new()
var _remove: Button
var _uses_gamepad: bool = false


func setup(player: Player) -> void:
	_player = player
	_build()
	_player.inventory.changed.connect(_refresh)
	get_parent_control().resized.connect(_use_height)


func open(gamepad: bool = false) -> void:
	_uses_gamepad = gamepad
	visible = true
	_use_height()
	if _player.builder.is_removing:
		_remove.grab_focus()
	else:
		_tiles[_player.builder.chosen].grab_focus()
		_look_at(_player.builder.chosen)


func _use_height() -> void:
	_scroll.custom_minimum_size.y = clampf(get_parent_control().size.y - AROUND, LEAST_HEIGHT, HEIGHT)


func _build() -> void:
	var frame := PanelContainer.new()
	add_child(frame)
	var page := VBoxContainer.new()
	frame.add_child(page)
	var top := HBoxContainer.new()
	page.add_child(top)
	var title := WildTheme.heading("Build", 32)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_remove = WildTheme.button("Take something down", _start_removing, false)
	_remove.focus_entered.connect(func() -> void: _look_at(null))
	_remove.mouse_entered.connect(func() -> void: _look_at(null))
	top.add_child(_remove)
	top.add_child(WildTheme.button("Close", func() -> void: closed.emit(), false))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 30)
	page.add_child(columns)
	_scroll.custom_minimum_size = Vector2(TILE.x * COLUMNS + 6.0 * (COLUMNS - 1) + 14.0, HEIGHT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	columns.add_child(_scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	_scroll.add_child(list)
	var grid: GridContainer
	var group := -1
	for part in _player.builder.buildings.parts():
		if part.group != group:
			group = part.group
			list.add_child(WildTheme.label(GROUP_NAMES[part.group], 18, WildTheme.MUTED))
			grid = GridContainer.new()
			grid.columns = COLUMNS
			grid.add_theme_constant_override("h_separation", 6)
			grid.add_theme_constant_override("v_separation", 6)
			list.add_child(grid)
		grid.add_child(_make_tile(part))
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 290
	columns.add_child(right)
	_picture.custom_minimum_size = Vector2(150, 150)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	right.add_child(_picture)
	right.add_child(_name)
	for text: Label in [_facts, _text]:
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = 290
		right.add_child(text)
	_needs.add_theme_constant_override("separation", 4)
	right.add_child(_needs)


func _make_tile(part: BuildingPart) -> Button:
	var tile := WildTheme.button("", func() -> void: _choose(part), false)
	tile.custom_minimum_size = TILE
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 2)
	var icon := TextureRect.new()
	icon.texture = part.icon
	icon.custom_minimum_size.y = 72
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(icon)
	var title := WildTheme.label(part.display_name, 16)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.size_flags_vertical = Control.SIZE_EXPAND_FILL
	title.add_theme_constant_override("line_spacing", -3)
	column.add_child(title)
	tile.add_child(column)
	tile.focus_entered.connect(func() -> void: _look_at(part))
	tile.mouse_entered.connect(func() -> void: _look_at(part))
	_tiles[part] = tile
	return tile


func _choose(part: BuildingPart) -> void:
	_player.builder.choose(part)
	closed.emit()


func _start_removing() -> void:
	_player.builder.start_removing()
	closed.emit()


## Null is about taking down.
func _look_at(part: BuildingPart) -> void:
	_seen = part
	_refresh()


func _refresh() -> void:
	if not visible:
		return
	for part in _tiles:
		var can := PlayerBuilder.cost_of(part).keys().all(func(id: StringName) -> bool: return _player.inventory.count_of(id) >= part.cost[id])
		_tiles[part].get_child(0).modulate.a = 1.0 if can else 0.5
	for child in _needs.get_children():
		child.free()
	if _seen == null:
		_picture.texture = Session.catalogue.find(&"mallet").icon
		_name.text = "Take something down"
		_facts.visible = false
		_text.text = "Look at a wall, a roof, a chest or a fire: what is about to go turns red. One press takes it away, and all it took comes back into your pack.\n\nWithout this menu it is one key: %s." % InputActions.prompt(&"take_down", _uses_gamepad)
		return
	_picture.texture = _seen.icon
	_name.text = _seen.display_name
	_text.text = _seen.description
	_facts.text = "Keeps out %d %% of the wind" % roundi(_seen.closes * 100.0) if _seen.closes > 0.0 else ""
	_facts.visible = not _facts.text.is_empty()
	if PlayerBuilder.cost_of(_seen).is_empty():
		_needs.add_child(WildTheme.label("Nothing, while free building is on", 18, WildTheme.EMBER))
		return
	for id in _seen.cost:
		_needs.add_child(CraftingPanel.need_line(Session.catalogue.find(id), _player.inventory.count_of(id), _seen.cost[id]))
