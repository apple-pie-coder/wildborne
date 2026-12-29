class_name DifficultyPanel
extends PanelContainer
## The difficulty of a world and its fine adjustments. Before a game begins it only keeps
## what was chosen. While playing, every change counts from that moment on.

signal closed
signal changed

const WIDTH := 760.0
const HEIGHT := 460.0
const LEAST_HEIGHT := 250.0
## What stands above and below the list.
const AROUND := 330.0

var rules_id: String = Session.DEFAULT_RULES
var tuning: Dictionary[StringName, float] = {}

var _base := OptionButton.new()
var _about := WildTheme.label("", 19, WildTheme.MUTED)
var _choices: Dictionary[StringName, OptionButton] = {}
var _reset: Button
var _scroll := ScrollContainer.new()


func _ready() -> void:
	theme = WildTheme.build()
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = WIDTH
	add_child(column)
	column.add_child(WildTheme.heading("Difficulty"))
	for id in Session.rule_ids():
		_base.add_item(Session.rules_named(id).difficulty_name)
	_base.accessibility_name = "Difficulty"
	_base.item_selected.connect(func(index: int) -> void:
		rules_id = Session.rule_ids()[index]
		_show()
		changed.emit())
	column.add_child(_base)
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_about.custom_minimum_size = Vector2(WIDTH, 30)
	column.add_child(_about)
	_scroll.custom_minimum_size = Vector2(WIDTH, HEIGHT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	column.add_child(_scroll)
	var room := MarginContainer.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.add_theme_constant_override("margin_right", 20)
	_scroll.add_child(room)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 7)
	room.add_child(rows)
	for dial in Difficulty.dials():
		rows.add_child(_make_row(dial))
	_reset = WildTheme.button("Everything as usual", func() -> void:
		tuning.clear()
		_show()
		changed.emit())
	column.add_child(_reset)
	column.add_child(WildTheme.button("Back", func() -> void: closed.emit()))
	_show()


func open(p_rules_id: String, p_tuning: Dictionary[StringName, float]) -> void:
	rules_id = p_rules_id
	tuning = p_tuning.duplicate()
	_scroll.custom_minimum_size.y = clampf(get_viewport_rect().size.y - AROUND, LEAST_HEIGHT, HEIGHT)
	visible = true
	_show()
	_base.grab_focus()


func _make_row(dial: Difficulty.Dial) -> Control:
	var row := HBoxContainer.new()
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	words.add_child(WildTheme.label(dial.title))
	words.add_child(WildTheme.label(dial.about, 18, WildTheme.MUTED))
	row.add_child(words)
	var choice := OptionButton.new()
	for pair in dial.choices:
		choice.add_item(pair[0])
	choice.custom_minimum_size.x = 200
	choice.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	choice.accessibility_name = dial.title
	choice.accessibility_description = dial.about
	choice.item_selected.connect(func(index: int) -> void:
		var factor: float = dial.choices[index][1]
		if is_equal_approx(factor, 1.0):
			tuning.erase(dial.id)
		else:
			tuning[dial.id] = factor
		_show()
		changed.emit())
	_choices[dial.id] = choice
	row.add_child(choice)
	return row


func _show() -> void:
	_base.selected = Session.rule_ids().find(rules_id)
	_about.text = Session.rules_named(rules_id).difficulty_description
	for dial in Difficulty.dials():
		var choice := _choices[dial.id]
		choice.selected = dial.position_of(tuning.get(dial.id, 1.0))
		var colour := WildTheme.EMBER if tuning.has(dial.id) else WildTheme.TEXT
		for state: String in ["font_color", "font_focus_color", "font_hover_color"]:
			choice.add_theme_color_override(state, colour)
	_reset.disabled = tuning.is_empty()
