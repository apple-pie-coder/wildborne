class_name CheatConsole
extends PanelContainer
## Where cheats are typed. While somebody types, it shows what the line may become and what
## that does. While the line is empty there is a button for every cheat that lasts, so that
## fingers and controllers need no keyboard.

signal closed

## The buttons, row by row: words from Cheats, or whole lines with a title for what happens once.
const ROWS: Dictionary[String, Array] = {
	"You": [&"nodamage", &"nohunger", &"nothirst", &"nocold", &"notired", &"stamina", &"noillness"],
	"Things": [&"freecraft", &"freebuild", &"instant", &"noweight", &"nowear", &"nospoil"],
	"World": [&"peace", &"unseen", &"daylight", &"stoptime", &"fly", &"speed", &"jump"],
	"Once": ["heal", "give everything", "learn everything", "map", "mend", "time 8", "weather clear", "go home"],
}
const ONCE_TITLES: Dictionary[String, String] = {
	"heal": "Heal", "give everything": "Chests with everything", "learn everything": "All recipes", "map": "Whole map",
	"mend": "Mend tools", "time 8": "Morning", "weather clear": "Clear sky", "go home": "Go home",
}
## What a press on speed or jump goes through.
const STEPS: Array[float] = [1.0, 2.0, 4.0, 10.0]
const SUGGESTIONS := 5
const ABOUT_AT := 380.0
const MOST_ANSWER_HEIGHT := 190.0
const KEPT_ANSWERS := 30
## As high as the buttons, so that the window keeps its size while one types.
const LOWER_HEIGHT := 172.0
const FINGER_HEIGHT := 47.0

var commands: CheatCommands

var _line := LineEdit.new()
## Line after line: what was typed, and the answer to it.
var _answers := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _chips: Dictionary[StringName, Button] = {}
var _everything: Button
var _off: Button
var _done: Button
## The buttons for what happens once.
var _once: Array[Button] = []
var _buttons := VBoxContainer.new()
var _list := VBoxContainer.new()
var _rows: Array[Button] = []
var _abouts: Array[Label] = []
var _hint := WildTheme.label("", 18, WildTheme.MUTED)
var _found: Array[PackedStringArray] = []
var _chosen: int = -1
var _history: PackedStringArray = []
var _back: int = 0


func _init(game: Game) -> void:
	commands = CheatCommands.new(game)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	add_theme_stylebox_override("panel", WildTheme.box(Color(0.03, 0.04, 0.03, 0.975), 0, Color.TRANSPARENT, 14, 24))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	column.add_child(_build_head())
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.visible = false
	_answers.add_theme_constant_override("separation", 1)
	_answers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_answers.minimum_size_changed.connect(_fit_answers)
	_scroll.add_child(_answers)
	column.add_child(_scroll)
	column.add_child(_build_line())
	var lower := MarginContainer.new()
	lower.custom_minimum_size.y = LOWER_HEIGHT
	lower.add_child(_buttons)
	lower.add_child(_list)
	column.add_child(lower)
	_build_buttons()
	_build_list()
	column.add_child(_hint)
	Session.cheats.changed.connect(_show_state)
	visibility_changed.connect(func() -> void: set_process_input(is_visible_in_tree()))
	_show_state()
	_look_up("")


## With a controller the first button is chosen, with keys one can type at once.
func open(by_pad: bool = false) -> void:
	visible = true
	for button: Button in _chips.values() + _once + _rows + [_everything, _off, _done]:
		button.custom_minimum_size.y = FINGER_HEIGHT if InputActions.by_touch else 0.0
	_line.clear()
	_look_up("")
	_show_state()
	if not InputActions.by_touch:
		# On a phone the keyboard comes up when the line is tapped, not before.
		(_everything if by_pad else _line).grab_focus.call_deferred()


## The key that opens the console also closes it, unless it is one that cheats are written with.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_action_pressed(&"cheats", true):
		return
	var key := event as InputEventKey
	if key != null and _line.has_focus() and key.unicode > 0 and (char(key.unicode).is_valid_identifier() or char(key.unicode) in " 0123456789.:-"):
		return
	get_viewport().set_input_as_handled()
	# Held down for longer it would open and shut the console all the time.
	if not event.is_echo():
		closed.emit()


func _build_head() -> Control:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	var title := WildTheme.heading("Cheats", 28)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_everything = WildTheme.button("Everything", func() -> void: say("off" if Session.cheats.has_everything() else "everything"), false)
	_everything.toggle_mode = true
	_off = WildTheme.button("All off", func() -> void: say("off"), false)
	_done = WildTheme.button("Close", func() -> void: closed.emit(), false)
	_show_when_on(_everything)
	for button: Button in [_everything, _off, _done]:
		WildTheme.resize_text(button, 19)
		head.add_child(button)
	_explain(_everything, "everything", "All helpful cheats at once")
	_explain(_off, "off", "Ends all cheats")
	return head


func _build_line() -> Control:
	var row := HBoxContainer.new()
	_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_line.placeholder_text = "Type a cheat, such as nohunger, give stone axe or everything"
	_line.keep_editing_on_text_submit = true
	_line.text_submitted.connect(func(_text: String) -> void: _enter())
	_line.text_changed.connect(_on_typed)
	_line.gui_input.connect(_on_line_input)
	_line.focus_entered.connect(_make_room)
	_line.focus_exited.connect(_make_room)
	row.add_child(_line)
	row.add_child(WildTheme.button("Do it", _enter, false))
	return row


func _build_buttons() -> void:
	_buttons.add_theme_constant_override("separation", 6)
	for title in ROWS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var name_label := WildTheme.label(title, 18, WildTheme.MUTED)
		name_label.custom_minimum_size = Vector2(74, 37)
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(name_label)
		var flow := HFlowContainer.new()
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		row.add_child(flow)
		for entry: Variant in ROWS[title]:
			flow.add_child(_once_button(entry) if entry is String else _chip(entry))
		_buttons.add_child(row)


func _chip(id: StringName) -> Button:
	var is_number := Cheats.NUMBERS.has(id)
	var chip := WildTheme.button("", (func() -> void: say("%s %s" % [id, String.num(_next_step(id), 1)])) if is_number else (func() -> void: say(String(id))), false)
	chip.toggle_mode = true
	WildTheme.resize_text(chip, 18)
	_show_when_on(chip)
	_chips[id] = chip
	_explain(chip, String(id) + (" 3" if is_number else ""), Cheats.NUMBERS[id][1] if is_number else Cheats.LASTING[id][1])
	return chip


## What is on must not look like what is merely chosen.
func _show_when_on(button: Button) -> void:
	for state: StringName in [&"pressed", &"hover_pressed"]:
		var colour := WildTheme.EMBER if state == &"pressed" else WildTheme.EMBER.lightened(0.15)
		button.add_theme_stylebox_override(state, WildTheme.box(colour, 4, colour, 12, 20))
	for text: StringName in [&"font_pressed_color", &"font_hover_pressed_color"]:
		button.add_theme_color_override(text, Color("17140f"))


func _once_button(line: String) -> Button:
	var button := WildTheme.button(ONCE_TITLES[line], func() -> void: say(line), false)
	WildTheme.resize_text(button, 18)
	_once.append(button)
	var found := commands.about(line.get_slice(" ", 0))
	_explain(button, line, found)
	return button


## Pointing at a button tells what it does and what one could type instead.
func _explain(button: Button, typed: String, about: String) -> void:
	var tell := func() -> void: _hint.text = "%s  ·  type  %s" % [about, typed]
	button.mouse_entered.connect(tell)
	button.focus_entered.connect(tell)


func _build_list() -> void:
	_list.add_theme_constant_override("separation", 2)
	for i in SUGGESTIONS:
		var row := WildTheme.button("", func() -> void: _take(i))
		row.focus_mode = Control.FOCUS_NONE
		row.toggle_mode = true
		WildTheme.resize_text(row, 20)
		var about := WildTheme.label("", 18, WildTheme.MUTED)
		about.mouse_filter = Control.MOUSE_FILTER_IGNORE
		about.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		about.offset_left = ABOUT_AT
		about.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		about.clip_text = true
		row.add_child(about)
		_list.add_child(row)
		_rows.append(row)
		_abouts.append(about)


## The last answer.
func answer() -> String:
	return (_answers.get_child(-1) as Label).text if _answers.get_child_count() > 0 else ""


## Runs a line and writes down the answer.
func say(line: String) -> void:
	var typed := WildTheme.label("› " + line, 18, WildTheme.EMBER)
	var answer := WildTheme.label(commands.run(line), 18)
	answer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for part: Label in [typed, answer]:
		_answers.add_child(part)
	while _answers.get_child_count() > KEPT_ANSWERS * 2:
		_answers.get_child(0).free()
	_make_room()
	_show_state()
	_scroll_to_last.call_deferred()


## On some keyboards the key below Esc waits for the next letter and then writes both.
func _on_typed(text: String) -> void:
	var clean := text.lstrip("`^°§~")
	if clean != text:
		_line.text = clean
		_line.caret_column = clean.length()
	_back = 0
	_look_up(clean)


func _enter() -> void:
	if _chosen >= 0:
		_take(_chosen)
		return
	var text := _line.text.strip_edges()
	if text.is_empty():
		return
	_send(text)


func _send(text: String) -> void:
	if _history.is_empty() or _history[-1] != text:
		_history.append(text)
	_back = 0
	_line.clear()
	_look_up("")
	if InputActions.by_touch:
		# The keyboard on the screen goes away, so that the answer can be seen.
		_line.release_focus()
	say(text)


## Takes over a suggestion: runs it when nothing is missing, and waits for the rest otherwise.
func _take(index: int) -> void:
	if index >= _found.size():
		return
	var line := _found[index][0]
	if commands.needs_more(line):
		_write(line + " ")
		_line.grab_focus()
	else:
		_send(line)


func _write(text: String) -> void:
	_back = 0
	_line.text = text
	_line.caret_column = text.length()
	_look_up(text)


func _look_up(text: String) -> void:
	_found = commands.suggest(text, SUGGESTIONS)
	var is_empty := text.strip_edges().is_empty()
	_buttons.modulate.a = 1.0 if is_empty else 0.0
	_buttons.process_mode = Node.PROCESS_MODE_INHERIT
	for button: Button in _buttons.find_children("*", "Button", true, false):
		button.focus_mode = Control.FOCUS_ALL if is_empty else Control.FOCUS_NONE
		button.mouse_filter = Control.MOUSE_FILTER_PASS if is_empty else Control.MOUSE_FILTER_IGNORE
	_list.visible = not is_empty
	for i in SUGGESTIONS:
		_rows[i].visible = i < _found.size()
		if i < _found.size():
			_rows[i].text = _found[i][0]
			_abouts[i].text = _found[i][1]
	_choose(-1)
	if is_empty:
		_hint.text = "%s a cheat to %s. What you switch on is kept with this game until you switch it off" % (["Tap", "switch it"] if InputActions.by_touch else ["Point at", "see what it does"])
	elif _found.is_empty():
		_hint.text = "Nothing begins like that. Type help to see all"
	else:
		_hint.text = "Tap the one you want" if InputActions.by_touch else "Tab fills in the first one  ·  up and down choose  ·  Enter does it"


func _choose(index: int) -> void:
	_chosen = index
	for i in SUGGESTIONS:
		_rows[i].set_pressed_no_signal(i == index)


func _on_line_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	var step := int(key.is_action(&"ui_down")) - int(key.is_action(&"ui_up"))
	if key.keycode == KEY_TAB and not key.shift_pressed:
		if not _found.is_empty():
			var line := _found[maxi(_chosen, 0)][0]
			_write(line + (" " if commands.needs_more(line) else ""))
	elif step != 0 and _back == 0 and not _found.is_empty():
		_choose(posmod(_chosen + step, _found.size()) if _chosen >= 0 else (0 if step > 0 else _found.size() - 1))
	elif step != 0 and not _history.is_empty():
		var before := clampi(_back - step, 0, _history.size())
		_write(_history[_history.size() - before] if before > 0 else "")
		_back = before
	else:
		return
	_line.accept_event()


func _next_step(id: StringName) -> float:
	for step in STEPS:
		if step > Session.cheats.number(id) + 0.01:
			return step
	return STEPS[0]


func _show_state() -> void:
	var cheats := Session.cheats
	for id in _chips:
		if Cheats.NUMBERS.has(id):
			_chips[id].text = "%s ×%s" % [Cheats.NUMBERS[id][0], Cheats.plain(cheats.number(id))]
			_chips[id].set_pressed_no_signal(not is_equal_approx(cheats.number(id), 1.0))
		else:
			_chips[id].text = Cheats.LASTING[id][0]
			_chips[id].set_pressed_no_signal(cheats.is_on(id))
	_everything.set_pressed_no_signal(cheats.has_everything())
	_off.disabled = not cheats.are_any()


## The keyboard of a phone covers the lower half. What was said before makes room for it.
func _make_room() -> void:
	_scroll.visible = _answers.get_child_count() > 0 and not (InputActions.by_touch and _line.has_focus())


func _fit_answers() -> void:
	_scroll.custom_minimum_size.y = minf(_answers.get_combined_minimum_size().y, MOST_ANSWER_HEIGHT)


## Shows the last answer from its first line on.
func _scroll_to_last() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if _answers.get_child_count() > 1:
		_scroll.scroll_vertical = int((_answers.get_child(-2) as Label).position.y)
