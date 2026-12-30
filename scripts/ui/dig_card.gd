class_name DigCard
extends PanelContainer
## Beside the view while a spade is held: how high the ground will be, what the next stroke
## does or why it does nothing, and the controls.

var _player: Player
var _title := WildTheme.label("Level the ground", 23)
var _height := WildTheme.label("", 18)
var _note := WildTheme.label("", 18, WildTheme.MUTED)
var _keys := GridContainer.new()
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
	var picture := TextureRect.new()
	picture.texture = Session.catalogue.find(PlayerDigger.TOOL).icon
	picture.custom_minimum_size = Vector2(64, 64)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top.add_child(picture)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 2)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(words)
	words.add_child(_title)
	words.add_child(_height)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.x = 270
	column.add_child(_note)
	_keys.columns = 2
	_keys.add_theme_constant_override("h_separation", 10)
	_keys.add_theme_constant_override("v_separation", 3)
	column.add_child(_keys)
	for i in 4:
		_keys.add_child(WildTheme.label("", 17, WildTheme.TEXT if i % 2 == 0 else WildTheme.MUTED))
	_player.digger.view_changed.connect(refresh)
	refresh()


func use_gamepad(gamepad: bool) -> void:
	_uses_gamepad = gamepad
	refresh()


func refresh() -> void:
	var digger := _player.digger
	if digger.plan == null:
		return
	_height.text = height_text(digger)
	var plan := digger.plan
	_note.text = plan.problem if not plan.problem.is_empty() else note_of(plan)
	_note.add_theme_color_override("font_color", WildTheme.shown(WildTheme.EMBER if not plan.problem.is_empty() and not plan.problem.ends_with("already") else WildTheme.MUTED))
	var lines: Array[Array] = [[&"use_item", "Dig, hold to go on"], [&"turn_part", "Level to where you stand now" if digger.has_level else "Take the height from here"]]
	_keys.visible = _uses_gamepad or not InputActions.by_touch
	for i in lines.size():
		(_keys.get_child(i * 2) as Label).text = InputActions.prompt(lines[i][0], _uses_gamepad)
		(_keys.get_child(i * 2 + 1) as Label).text = lines[i][1]


## The height that is kept, as seen from where the player stands.
static func height_text(digger: PlayerDigger) -> String:
	var rise := digger.rise()
	if absf(rise) < 0.05 or not digger.has_level:
		return "To the height you stand at"
	return "%.1f m %s where you stand" % [absf(rise), "above" if rise > 0.0 else "below"]


static func note_of(plan: Levelling) -> String:
	var moved := plan.moved()
	var strokes := ceili(plan.left() / Levelling.PER_STROKE)
	var what := "Cuts soil away" if moved.x > moved.y * 4.0 else ("Fills up with soil" if moved.y > moved.x * 4.0 else "Cuts and fills")
	return "%s. %d more %s here" % [what, strokes, "stroke" if strokes == 1 else "strokes"]
