class_name InputActions
extends RefCounted
## Every control in one table: keyboard, mouse and gamepad. Players can give each action
## another key and another button. Only what differs from the usual is kept.

const DEADZONE := 0.22

const LABELS: Dictionary[StringName, String] = {
	&"move_forward": "Move forward", &"move_back": "Move back", &"move_left": "Move left", &"move_right": "Move right",
	&"keep_walking": "Walk on by itself", &"jump": "Jump", &"sprint": "Sprint", &"walk": "Walk slowly", &"crouch": "Crouch",
	&"interact": "Gather, drink, open", &"use_item": "Use or aim what you hold", &"guard": "Block, and step aside",
	&"quick_next": "Next thing to hold", &"quick_previous": "Thing before that", &"drop_item": "Drop what you hold", &"lie_down": "Lie down to sleep",
	&"inventory": "Backpack", &"crafting": "Crafting", &"map": "Map", &"mark_place": "Mark this place", &"zoom_minimap": "Mini map: nearer, further, off",
	&"journal": "Journal", &"guide": "Guide", &"controls": "Controls", &"cheats": "Cheats",
	&"build_menu": "Choose what to build", &"turn_part": "Turn the part", &"take_down": "Take down, pack up", &"pause": "Pause, back",
}
## What the settings list, in this order. Pausing keeps its key, so that nobody locks themselves out.
const GROUPS: Dictionary[String, Array] = {
	"Moving": [&"move_forward", &"move_back", &"move_left", &"move_right", &"keep_walking", &"jump", &"sprint", &"walk", &"crouch"],
	"Hands": [&"interact", &"use_item", &"guard", &"quick_next", &"quick_previous", &"drop_item", &"lie_down"],
	"Building": [&"build_menu", &"turn_part", &"take_down"],
	"Screens": [&"inventory", &"crafting", &"map", &"mark_place", &"zoom_minimap", &"journal", &"guide", &"controls", &"cheats"],
}
const PAD_NAMES: Dictionary[int, String] = {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_BACK: "View", JOY_BUTTON_START: "Start",
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down", JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right",
	JOY_BUTTON_LEFT_STICK: "Press left stick", JOY_BUTTON_RIGHT_STICK: "Press right stick",
	JOY_BUTTON_LEFT_SHOULDER: "Left shoulder", JOY_BUTTON_RIGHT_SHOULDER: "Right shoulder",
	JOY_BUTTON_MISC1: "Extra button", JOY_BUTTON_PADDLE1: "Paddle 1", JOY_BUTTON_PADDLE2: "Paddle 2", JOY_BUTTON_PADDLE3: "Paddle 3", JOY_BUTTON_PADDLE4: "Paddle 4",
}
const MOUSE_NAMES: Dictionary[int, String] = {
	MOUSE_BUTTON_LEFT: "Left click", MOUSE_BUTTON_RIGHT: "Right click", MOUSE_BUTTON_MIDDLE: "Middle click",
	MOUSE_BUTTON_WHEEL_UP: "Wheel up", MOUSE_BUTTON_WHEEL_DOWN: "Wheel down", MOUSE_BUTTON_XBUTTON1: "Side button 1", MOUSE_BUTTON_XBUTTON2: "Side button 2",
}

## How the setting for the buttons on the screen reads.
enum Touch { AUTOMATIC, ON, OFF }

## What the buttons on the screen are called in sentences.
const TOUCH_NAMES: Dictionary[StringName, String] = {
	&"move_forward": "Left thumb", &"move_back": "Left thumb", &"move_left": "Left thumb", &"move_right": "Left thumb",
	&"look_left": "Right thumb", &"keep_walking": "the arrows above the stick", &"jump": "Jump", &"sprint": "the stick all the way", &"walk": "the stick a little", &"crouch": "Crouch",
	&"interact": "Hand", &"use_item": "Use", &"guard": "Block", &"drop_item": "Backpack › Drop", &"lie_down": "Menu › Lie down", &"quick_next": "the quick bar",
	&"inventory": "Backpack", &"crafting": "Crafting", &"map": "Map", &"mark_place": "Map › Mark", &"zoom_minimap": "Settings › Display",
	&"journal": "Menu › Journal", &"guide": "Menu › Guide", &"controls": "Menu › Controls", &"cheats": "Menu › Cheats",
	&"build_menu": "Build", &"turn_part": "Turn", &"take_down": "Take down", &"pause": "Menu",
}

## The player uses fingers, so prompts name the buttons on the screen.
static var by_touch: bool = false
## Actions with other keys than usual, as texts, see to_text.
static var _changed: Dictionary[StringName, PackedStringArray] = {}
static var _usual: Dictionary[StringName, PackedStringArray] = {}


## `swapped` puts walking on the right stick and looking on the left one.
static func register(swapped: bool = false) -> void:
	_usual.clear()
	var walk_x := JOY_AXIS_RIGHT_X if swapped else JOY_AXIS_LEFT_X
	var walk_y := JOY_AXIS_RIGHT_Y if swapped else JOY_AXIS_LEFT_Y
	var look_x := JOY_AXIS_LEFT_X if swapped else JOY_AXIS_RIGHT_X
	var look_y := JOY_AXIS_LEFT_Y if swapped else JOY_AXIS_RIGHT_Y
	_add(&"move_forward", [_key(KEY_W), _key(KEY_UP), _axis(walk_y, -1.0)])
	_add(&"move_back", [_key(KEY_S), _key(KEY_DOWN), _axis(walk_y, 1.0)])
	_add(&"move_left", [_key(KEY_A), _key(KEY_LEFT), _axis(walk_x, -1.0)])
	_add(&"move_right", [_key(KEY_D), _key(KEY_RIGHT), _axis(walk_x, 1.0)])
	_add(&"look_up", [_key(KEY_KP_8), _axis(look_y, -1.0)])
	_add(&"look_down", [_key(KEY_KP_2), _axis(look_y, 1.0)])
	_add(&"look_left", [_key(KEY_KP_4), _axis(look_x, -1.0)])
	_add(&"look_right", [_key(KEY_KP_6), _axis(look_x, 1.0)])
	_add(&"keep_walking", [_key(KEY_T), _button(JOY_BUTTON_DPAD_DOWN)])
	_add(&"jump", [_key(KEY_SPACE), _button(JOY_BUTTON_A)])
	_add(&"sprint", [_key(KEY_SHIFT), _button(JOY_BUTTON_LEFT_STICK)])
	_add(&"walk", [_key(KEY_ALT)])
	_add(&"crouch", [_key(KEY_C), _key(KEY_CTRL), _button(JOY_BUTTON_B)])
	_add(&"interact", [_key(KEY_E), _button(JOY_BUTTON_X)])
	_add(&"use_item", [_mouse(MOUSE_BUTTON_LEFT), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	_add(&"guard", [_mouse(MOUSE_BUTTON_RIGHT), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)])
	_add(&"inventory", [_key(KEY_TAB), _key(KEY_I), _button(JOY_BUTTON_Y)])
	_add(&"crafting", [_key(KEY_Q), _button(JOY_BUTTON_DPAD_UP)])
	_add(&"drop_item", [_key(KEY_G)])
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
	# The key below Esc has another place on some keyboards for Macs.
	_add(&"cheats", [_key(KEY_QUOTELEFT), _key(KEY_SECTION), _key(KEY_F1)])
	for i in 8:
		_add(StringName("quick_%d" % (i + 1)), [_key((KEY_1 + i) as Key)])
	for action in _changed:
		if _usual.has(action):
			_apply(action, _changed[action])


## Notes what the player just used. Returns whether that is something else than before.
static func notice(event: InputEvent) -> bool:
	var before := by_touch
	var is_mouse := event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION
	if event is InputEventMouseMotion:
		is_mouse = is_mouse and (event as InputEventMouseMotion).relative.length() > 2.0
	match int(Settings.read(&"touch")):
		Touch.OFF:
			by_touch = false
		Touch.ON:
			by_touch = not _is_pad_used(event) if is_gamepad(event) else (by_touch or is_mouse or event is InputEventKey or event is InputEventScreenTouch)
		_:
			if event is InputEventScreenTouch:
				by_touch = true
			elif is_mouse or event is InputEventKey or _is_pad_used(event):
				by_touch = false
	return by_touch != before


## A stick at rest still sends something now and then.
static func _is_pad_used(event: InputEvent) -> bool:
	return event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5)


## The mouse can stand in for a finger. Its buttons then belong to no action.
static func free_mouse(is_free: bool) -> void:
	for action in _usual:
		var texts := _texts(action)
		_apply(action, texts)
		if is_free:
			for event in InputMap.action_get_events(action):
				if event is InputEventMouseButton:
					InputMap.action_erase_event(action, event)


## The control to show in prompts, for example "E" or "X".
static func prompt(action: StringName, gamepad: bool) -> String:
	if by_touch and not gamepad:
		return TOUCH_NAMES.get(action, "None")
	for event in InputMap.action_get_events(action):
		if is_gamepad(event) == gamepad:
			return name_of(event)
	return "None"


## Puts the player's own keys into a sentence: {sprint} becomes the key for sprinting. {click}
## and {hold} are said the way this player does them.
static func fill(text: String, gamepad: bool) -> String:
	if "{" not in text:
		return text
	var use := prompt(&"use_item", gamepad)
	var is_click := use == MOUSE_NAMES[MOUSE_BUTTON_LEFT]
	if by_touch and not gamepad:
		text = text.replace("{click}", "tap Use").replace("{Click}", "Tap Use").replace("{key}", "Hand")
	text = text.replace("{key}", "the key")
	var once: bool = Settings.read(&"switch_work")
	text = text.replace("{click}", "click" if is_click else "press %s" % use).replace("{Click}", "Click" if is_click else "Press %s" % use)
	text = text.replace("{hold}", "press" if once else "hold").replace("{Hold}", "Press" if once else "Hold")
	text = text.replace("{let go}", "press again" if once else "let go")
	if "{steer}" in text:
		text = text.replace("{steer}", steering(gamepad))
	for action in LABELS:
		text = text.replace("{%s}" % action, prompt(action, gamepad))
	return text


## What one walks and paddles with, in a few words.
static func steering(gamepad: bool) -> String:
	if gamepad:
		return "the stick"
	if by_touch:
		return "your left thumb"
	return " ".join([prompt(&"move_forward", false), prompt(&"move_left", false), prompt(&"move_back", false), prompt(&"move_right", false)])


static func name_of(event: InputEvent) -> String:
	if event is InputEventKey:
		var code := (event as InputEventKey).physical_keycode
		# What is printed on this one differs from country to country.
		if code in [KEY_QUOTELEFT, KEY_SECTION]:
			return "Below Esc"
		# Shows the letter printed on the player's own keyboard.
		if DisplayServer.get_name() != "headless":
			code = DisplayServer.keyboard_get_keycode_from_physical(code)
		return OS.get_keycode_string(code)
	if event is InputEventMouseButton:
		return MOUSE_NAMES.get((event as InputEventMouseButton).button_index, "Mouse button %d" % (event as InputEventMouseButton).button_index)
	if event is InputEventJoypadButton:
		return PAD_NAMES.get((event as InputEventJoypadButton).button_index, "Button %d" % (event as InputEventJoypadButton).button_index)
	if event is InputEventJoypadMotion:
		match (event as InputEventJoypadMotion).axis:
			JOY_AXIS_TRIGGER_LEFT:
				return "Left trigger"
			JOY_AXIS_TRIGGER_RIGHT:
				return "Right trigger"
			JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y:
				return "Left stick"
			_:
				return "Right stick"
	return "None"


static func is_gamepad(event: InputEvent) -> bool:
	return event is InputEventJoypadButton or event is InputEventJoypadMotion


## Whether a player may choose this for an action.
static func can_be_chosen(event: InputEvent) -> bool:
	if event is InputEventKey:
		var code := (event as InputEventKey).physical_keycode
		return code not in [KEY_NONE, KEY_ESCAPE, KEY_META, KEY_F1, KEY_PRINT]
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).button_index not in [JOY_BUTTON_START, JOY_BUTTON_GUIDE]
	if event is InputEventJoypadMotion:
		return (event as InputEventJoypadMotion).axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] and (event as InputEventJoypadMotion).axis_value > 0.6
	return event is InputEventMouseButton


## Gives an action another key or button. Whatever had it before gets the old one in return,
## so nothing is ever left without. Returns the action that had to swap, or an empty name.
static func change(action: StringName, event: InputEvent) -> StringName:
	var wanted := to_text(event)
	var pad := is_gamepad(event)
	var mine := _texts(action)
	var place := _main(mine, pad)
	var old := mine[place] if place >= 0 else ""
	if wanted == old or wanted.is_empty():
		return &""
	var swapped: StringName = &""
	for other in _usual:
		var theirs := _texts(other)
		var at := theirs.find(wanted)
		if other == action or at < 0:
			continue
		# A second key, such as an arrow, is simply given up.
		if at == _main(theirs, pad) and not old.is_empty():
			theirs[at] = old
			swapped = other
		else:
			theirs.remove_at(at)
		_keep(other, theirs)
	# It may have been the second key of the same action.
	if wanted in mine:
		mine.remove_at(mine.find(wanted))
		place = _main(mine, pad)
	if place >= 0:
		mine[place] = wanted
	else:
		mine.append(wanted)
	_keep(action, mine)
	return swapped


static func is_changed(action: StringName, pad: bool) -> bool:
	var now := _texts(action)
	var usual := _usual[action]
	var here := _main(now, pad)
	var there := _main(usual, pad)
	return (now[here] if here >= 0 else "") != (usual[there] if there >= 0 else "")


static func has_changes() -> bool:
	return not _changed.is_empty()


static func reset() -> void:
	for action: StringName in _changed.keys():
		_changed.erase(action)
		_apply(action, _usual[action])


## For the settings file, and back from it. What makes no sense is left out.
static func changes() -> Dictionary[StringName, PackedStringArray]:
	return _changed.duplicate()


static func adopt(saved: Dictionary) -> void:
	reset()
	for action: Variant in saved:
		if not _usual.has(StringName(str(action))) or not saved[action] is PackedStringArray:
			continue
		var texts: PackedStringArray = []
		for text: String in saved[action]:
			if from_text(text) != null and text not in texts:
				texts.append(text)
		_keep(StringName(str(action)), texts)
	# A damaged file must not leave an action without any key.
	for action: StringName in _changed.keys():
		if _main(_changed[action], false) < 0 and _main(_usual[action], false) >= 0:
			reset()
			return
	_settle_clashes()


## A new action may usually sit where the player has long put another one. The new one then
## takes the place that became free, so that no key does two things.
static func _settle_clashes() -> void:
	for action: StringName in _changed.keys():
		for text in _changed[action].duplicate():
			for other in _usual:
				if other == action or _changed.has(other) or text not in _usual[other]:
					continue
				var pad := text.begins_with("pad") or text.begins_with("axis")
				var theirs := _texts(other)
				theirs.remove_at(theirs.find(text))
				var place := _main(_usual[action], pad)
				if _main(theirs, pad) < 0 and place >= 0 and not _is_taken(_usual[action][place]):
					theirs.append(_usual[action][place])
				_keep(other, theirs)
	# Whoever still has none gets one that nobody uses any more.
	for action: StringName in _changed.keys():
		for pad: bool in [false, true]:
			if _main(_changed[action], pad) >= 0 or _main(_usual[action], pad) < 0 or not _lost_by_default(action, pad):
				continue
			for other in _usual:
				var place := _main(_usual[other], pad)
				if place >= 0 and not _is_taken(_usual[other][place]):
					_keep(action, _changed[action] + PackedStringArray([_usual[other][place]]))
					break


## Its usual key belongs to something else now.
static func _lost_by_default(action: StringName, pad: bool) -> bool:
	var text := _usual[action][_main(_usual[action], pad)]
	return _usual.keys().any(func(other: StringName) -> bool: return other != action and text in _texts(other))


static func _is_taken(text: String) -> bool:
	for action in _usual:
		if text in _texts(action):
			return true
	return false


static func to_text(event: InputEvent) -> String:
	if event is InputEventKey:
		return "key:%d" % (event as InputEventKey).physical_keycode
	if event is InputEventMouseButton:
		return "mouse:%d" % (event as InputEventMouseButton).button_index
	if event is InputEventJoypadButton:
		return "pad:%d" % (event as InputEventJoypadButton).button_index
	if event is InputEventJoypadMotion:
		return "axis:%d:%d" % [(event as InputEventJoypadMotion).axis, roundi(signf((event as InputEventJoypadMotion).axis_value))]
	return ""


static func from_text(text: String) -> InputEvent:
	var parts := text.split(":")
	if parts.size() < 2 or not parts[1].is_valid_int():
		return null
	var number := parts[1].to_int()
	match parts[0]:
		"key":
			return _key(number as Key) if number > 0 else null
		"mouse":
			return _mouse(number as MouseButton) if number > 0 and number < 10 else null
		"pad":
			return _button(number as JoyButton) if number >= 0 and number < JOY_BUTTON_MAX else null
		"axis":
			if parts.size() == 3 and parts[2] in ["1", "-1"] and number >= 0 and number < JOY_AXIS_MAX:
				return _axis(number as JoyAxis, parts[2].to_float())
	return null


static func _texts(action: StringName) -> PackedStringArray:
	return (_changed[action] if _changed.has(action) else _usual[action]).duplicate()


## The place of the first key or button in a list, or -1.
static func _main(texts: PackedStringArray, pad: bool) -> int:
	for i in texts.size():
		if (texts[i].begins_with("pad") or texts[i].begins_with("axis")) == pad:
			return i
	return -1


static func _keep(action: StringName, texts: PackedStringArray) -> void:
	if texts == _usual[action]:
		_changed.erase(action)
	else:
		_changed[action] = texts
	_apply(action, texts)


static func _apply(action: StringName, texts: PackedStringArray) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action, DEADZONE)
	for text in texts:
		InputMap.action_add_event(action, from_text(text))


static func _add(action: StringName, events: Array) -> void:
	var texts: PackedStringArray = []
	for event: InputEvent in events:
		texts.append(to_text(event))
	_usual[action] = texts
	_apply(action, texts)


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
