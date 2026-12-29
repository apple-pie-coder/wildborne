class_name InputActions
extends RefCounted
## Every control in one table: keyboard, mouse and gamepad. Registered at start,
## so rebinding and touch controls can later change the same actions.

const DEADZONE := 0.22

const LABELS: Dictionary[StringName, String] = {
	&"move_forward": "Move forward", &"move_back": "Move back", &"move_left": "Move left", &"move_right": "Move right",
	&"jump": "Jump", &"sprint": "Sprint", &"walk": "Walk slowly", &"crouch": "Crouch", &"interact": "Gather or interact",
	&"use_item": "Use held item", &"inventory": "Backpack", &"crafting": "Crafting", &"drop_item": "Drop held item", &"pause": "Pause",
	&"map": "Map", &"mark_place": "Mark this place", &"controls": "Controls", &"lie_down": "Lie down", &"guide": "Guide", &"journal": "Journal", &"zoom_minimap": "Mini map",
	&"build_menu": "Choose what to build", &"turn_part": "Turn the part", &"take_down": "Take a part down",
	&"quick_next": "Next quick slot", &"quick_previous": "Previous quick slot",
}


static func register() -> void:
	_add(&"move_forward", [_key(KEY_W), _key(KEY_UP), _axis(JOY_AXIS_LEFT_Y, -1.0)])
	_add(&"move_back", [_key(KEY_S), _key(KEY_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0)])
	_add(&"move_left", [_key(KEY_A), _key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_add(&"move_right", [_key(KEY_D), _key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)])
	_add(&"look_up", [_axis(JOY_AXIS_RIGHT_Y, -1.0)])
	_add(&"look_down", [_axis(JOY_AXIS_RIGHT_Y, 1.0)])
	_add(&"look_left", [_axis(JOY_AXIS_RIGHT_X, -1.0)])
	_add(&"look_right", [_axis(JOY_AXIS_RIGHT_X, 1.0)])
	_add(&"jump", [_key(KEY_SPACE), _button(JOY_BUTTON_A)])
	_add(&"sprint", [_key(KEY_SHIFT), _button(JOY_BUTTON_LEFT_STICK)])
	_add(&"walk", [_key(KEY_ALT)])
	_add(&"crouch", [_key(KEY_C), _key(KEY_CTRL), _button(JOY_BUTTON_B)])
	_add(&"interact", [_key(KEY_E), _button(JOY_BUTTON_X)])
	_add(&"use_item", [_mouse(MOUSE_BUTTON_LEFT), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	_add(&"inventory", [_key(KEY_TAB), _key(KEY_I), _button(JOY_BUTTON_Y)])
	_add(&"crafting", [_key(KEY_Q), _button(JOY_BUTTON_DPAD_UP)])
	_add(&"drop_item", [_key(KEY_G), _button(JOY_BUTTON_DPAD_DOWN)])
	_add(&"map", [_key(KEY_M), _button(JOY_BUTTON_BACK)])
	_add(&"mark_place", [_key(KEY_N)])
	_add(&"controls", [_key(KEY_H)])
	_add(&"guide", [_key(KEY_J)])
	_add(&"journal", [_key(KEY_K)])
	_add(&"lie_down", [_key(KEY_Z)])
	_add(&"zoom_minimap", [_key(KEY_V)])
	_add(&"build_menu", [_key(KEY_B), _button(JOY_BUTTON_DPAD_LEFT)])
	_add(&"turn_part", [_key(KEY_R), _button(JOY_BUTTON_DPAD_RIGHT)])
	_add(&"take_down", [_key(KEY_X), _button(JOY_BUTTON_RIGHT_STICK)])
	_add(&"pause", [_key(KEY_ESCAPE), _button(JOY_BUTTON_START)])
	_add(&"quick_next", [_mouse(MOUSE_BUTTON_WHEEL_DOWN), _button(JOY_BUTTON_RIGHT_SHOULDER)])
	_add(&"quick_previous", [_mouse(MOUSE_BUTTON_WHEEL_UP), _button(JOY_BUTTON_LEFT_SHOULDER)])
	if OS.is_debug_build():
		_add(&"debug_console", [_key(KEY_F1)])
	for i in 8:
		_add(StringName("quick_%d" % (i + 1)), [_key(KEY_1 + i)])


## The control to show in prompts, for example "E" or "X button".
static func prompt(action: StringName, gamepad: bool) -> String:
	for event in InputMap.action_get_events(action):
		if gamepad and event is InputEventJoypadButton:
			return {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down", JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right", JOY_BUTTON_RIGHT_STICK: "Right stick", JOY_BUTTON_BACK: "View"}.get((event as InputEventJoypadButton).button_index, "Pad")
		if not gamepad and event is InputEventKey:
			var code := (event as InputEventKey).physical_keycode
			# Shows the letter printed on the player's own keyboard.
			if DisplayServer.get_name() != "headless":
				code = DisplayServer.keyboard_get_keycode_from_physical(code)
			return OS.get_keycode_string(code)
		if gamepad and event is InputEventJoypadMotion and (event as InputEventJoypadMotion).axis == JOY_AXIS_TRIGGER_RIGHT:
			return "Right trigger"
		if not gamepad and event is InputEventMouseButton:
			return {MOUSE_BUTTON_LEFT: "Left click", MOUSE_BUTTON_RIGHT: "Right click"}.get((event as InputEventMouseButton).button_index, "Wheel")
	return "?"


static func _add(action: StringName, events: Array) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action, DEADZONE)
	for event: InputEvent in events:
		InputMap.action_add_event(action, event)


static func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	# Physical keys keep WASD in the same place on every keyboard layout.
	event.physical_keycode = code
	return event


static func _button(index: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	return event


static func _axis(axis: JoyAxis, direction: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = direction
	return event


static func _mouse(index: MouseButton) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = index
	return event
