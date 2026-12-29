class_name KeysPage
extends VBoxContainer
## The list of all actions with their key and their button. A click on one waits for the
## next press and gives it to the action.

const CAP_WIDTH := 216.0
const PATIENCE := 8.0

## Buttons by action: the one for keyboard and mouse, and the one for the controller.
var _caps: Dictionary[StringName, Array] = {}
var _note := WildTheme.label("", 19, WildTheme.EMBER)
var _reset: Button
var _waiting: StringName = &""
var _for_pad: bool = false
var _wait_left: float = 0.0


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	var head := _row("", false)
	for title: String in ["Keyboard, mouse", "Controller"]:
		var column := WildTheme.label(title, 18, WildTheme.MUTED)
		column.custom_minimum_size.x = CAP_WIDTH
		column.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.add_child(column)
	add_child(head)
	for group in InputActions.GROUPS:
		var title := WildTheme.label(group, 18, WildTheme.EMBER, WildTheme.BOLD_FONT)
		title.custom_minimum_size.y = 32
		title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		add_child(title)
		for action: StringName in InputActions.GROUPS[group]:
			var row := _row(InputActions.LABELS[action])
			_caps[action] = []
			for pad: bool in [false, true]:
				var cap := WildTheme.button("", _wait_for.bind(action, pad), false)
				cap.custom_minimum_size.x = CAP_WIDTH
				cap.clip_text = true
				# Walking on a controller is done with a stick, whichever is chosen.
				cap.disabled = pad and String(action).begins_with("move_")
				row.add_child(cap)
				_caps[action].append(cap)
			add_child(row)
	add_child(HSeparator.new())
	_reset = WildTheme.button("Back to the usual keys", func() -> void:
		stop_waiting()
		Settings.reset_keys()
		_note.text = "All keys and buttons are as they were at first.")
	add_child(_reset)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	set_process(false)
	show_keys()
	Settings.changed.connect(show_keys)


## The line that says what happened, for the panel around this page.
func note() -> Label:
	return _note


func show_keys() -> void:
	for action in _caps:
		for i in 2:
			var cap: Button = _caps[action][i]
			var is_open: bool = action == _waiting and _for_pad == (i == 1)
			cap.text = "Press one …" if is_open else InputActions.prompt(action, i == 1)
			cap.accessibility_name = "%s, %s: %s" % [InputActions.LABELS[action], "controller" if i == 1 else "keyboard", cap.text]
			cap.add_theme_color_override("font_color", WildTheme.shown(WildTheme.EMBER if is_open or InputActions.is_changed(action, i == 1) else WildTheme.TEXT))
			cap.add_theme_color_override("font_focus_color", WildTheme.EMBER if is_open or InputActions.is_changed(action, i == 1) else Color.WHITE)
	_reset.disabled = not InputActions.has_changes()


func is_waiting() -> bool:
	return _waiting != &""


func stop_waiting() -> void:
	if not is_waiting():
		return
	_waiting = &""
	set_process(false)
	show_keys()


func _wait_for(action: StringName, pad: bool) -> void:
	_waiting = action
	_for_pad = pad
	_wait_left = PATIENCE
	_note.text = "%s: press the %s you want. Esc keeps the old one." % [InputActions.LABELS[action], "button" if pad else "key or mouse button"]
	set_process(true)
	show_keys()


func _process(delta: float) -> void:
	_wait_left -= delta
	if _wait_left <= 0.0 or not is_visible_in_tree():
		_note.text = ""
		stop_waiting()


func _input(event: InputEvent) -> void:
	if not is_waiting() or not event.is_pressed() or event.is_echo():
		return
	var key := event as InputEventKey
	var button := event as InputEventJoypadButton
	if (key != null and key.physical_keycode == KEY_ESCAPE) or (button != null and button.button_index == JOY_BUTTON_START):
		get_viewport().set_input_as_handled()
		_note.text = ""
		stop_waiting()
		return
	if InputActions.is_gamepad(event) != _for_pad:
		return
	get_viewport().set_input_as_handled()
	if not InputActions.can_be_chosen(event):
		_note.text = "This one is taken by the game or by your computer."
		return
	var action := _waiting
	var name_now := InputActions.name_of(event)
	stop_waiting()
	var swapped := Settings.change_key(action, event)
	Sounds.play_flat(&"ui_accept")
	_note.text = "%s: %s." % [InputActions.LABELS[action], name_now]
	if swapped != &"":
		var other: String = InputActions.LABELS.get(swapped, "Quick slot %s" % String(swapped).trim_prefix("quick_"))
		_note.text += " %s had it before and now has %s." % [other, InputActions.prompt(swapped, _for_pad)]


func _row(text: String, with_line: bool = true) -> HBoxContainer:
	var row := HBoxContainer.new()
	var title := WildTheme.label(text, 21)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if with_line:
		title.custom_minimum_size.y = 34
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(title)
	return row
