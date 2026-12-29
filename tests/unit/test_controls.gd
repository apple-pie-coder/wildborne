extends TestCase
## Other keys and buttons: swapping, remembering, and never losing one.

const FILE := "user://test_settings.cfg"


func before_each() -> void:
	InputActions.register()
	InputActions.reset()


func after_each() -> void:
	InputActions.reset()
	DirAccess.remove_absolute(FILE)


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	return event


func _pad(button: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	return event


func test_every_action_takes_another_key_and_button_and_keeps_it() -> void:
	var listed: Array[StringName] = []
	for group in InputActions.GROUPS:
		listed.append_array(InputActions.GROUPS[group])
	for action in InputActions.LABELS:
		check(action in listed or action == &"pause", "%s can be changed in the settings" % action)
	var store: Node = (load("res://scripts/platform/settings_store.gd") as GDScript).new()
	store.call("load_from", FILE)
	for i in listed.size():
		InputActions.change(listed[i], _key((KEY_F2 + i) as Key))
		if not String(listed[i]).begins_with("move_"):
			InputActions.change(listed[i], _pad((JOY_BUTTON_MISC1 + 5 + i) as JoyButton) if i < 100 else null)
	for i in listed.size():
		check(InputMap.event_is_action(_key((KEY_F2 + i) as Key), listed[i]), "%s has its new key" % listed[i])
		check(InputActions.is_changed(listed[i], false), "%s is marked as changed" % listed[i])
	store.call("save")
	check(FileAccess.file_exists(FILE), "written to the file")
	InputActions.reset()
	check(not InputActions.has_changes(), "back to the usual")
	store.call("load_from", FILE)
	for i in listed.size():
		check(InputMap.event_is_action(_key((KEY_F2 + i) as Key), listed[i]), "%s still has it after a restart" % listed[i])
	store.free()


func test_a_taken_key_swaps_places() -> void:
	equal(InputActions.change(&"jump", _key(KEY_E)), &"interact", "gathering had it")
	equal([InputActions.prompt(&"jump", false), InputActions.prompt(&"interact", false)], ["E", "Space"], "both have one")
	equal(InputActions.prompt(&"jump", true), "A", "the controller is untouched")
	equal(InputActions.change(&"jump", _key(KEY_SPACE)), &"interact", "and back")
	check(not InputActions.has_changes(), "as at first")
	# An arrow is only the second key for walking, so nothing comes in return.
	equal(InputActions.change(&"crafting", _key(KEY_UP)), &"", "nobody has to swap")
	check(not InputMap.event_is_action(_key(KEY_UP), &"move_forward"), "the arrow left walking")
	check(InputMap.event_is_action(_key(KEY_W), &"move_forward"), "which still has W")


func test_no_key_is_ever_shared_or_lost() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var actions: Array = InputActions.LABELS.keys()
	for round in 400:
		var action: StringName = actions[dice.randi() % actions.size()]
		if action == &"pause":
			continue
		var pad := dice.randf() < 0.4
		var donor: StringName = actions[dice.randi() % actions.size()]
		for event in InputMap.action_get_events(donor):
			if InputActions.is_gamepad(event) == pad and (not pad or event is InputEventJoypadButton) and InputActions.can_be_chosen(event):
				InputActions.change(action, event)
				break
	var owner: Dictionary[String, StringName] = {}
	for action: StringName in actions:
		check(InputActions.prompt(action, false) != "None", "%s has a key" % action)
		for event in InputMap.action_get_events(action):
			var text := InputActions.to_text(event)
			check(not owner.has(text), "%s belongs to %s and %s" % [text, action, owner.get(text, &"")])
			owner[text] = action


func test_nonsense_in_the_file_is_left_out() -> void:
	InputActions.adopt({"jump": PackedStringArray(["key:0", "banana", "axis:99:1", "key:70"]), "fly": PackedStringArray(["key:71"]), "map": "key:72", "crafting": PackedStringArray(["pad:3"])})
	check(InputActions.prompt(&"crafting", false) != "None", "crafting keeps a key")
	equal(InputActions.prompt(&"jump", false), "Space", "a damaged list falls back as a whole")
	InputActions.adopt({"jump": PackedStringArray(["key:0", "banana", "key:70"])})
	equal(InputActions.prompt(&"jump", false), "F", "the good part is kept")
	for event: InputEvent in [_key(KEY_ESCAPE), _key(KEY_META), _pad(JOY_BUTTON_START)]:
		check(not InputActions.can_be_chosen(event), "%s is not on offer" % InputActions.name_of(event))


func test_sticks_can_be_swapped() -> void:
	InputActions.change(&"jump", _key(KEY_F))
	InputActions.register(true)
	equal([InputActions.prompt(&"move_forward", true), InputActions.prompt(&"look_left", true)], ["Right stick", "Left stick"], "the other way round")
	equal(InputActions.prompt(&"jump", false), "F", "own keys stay")
	InputActions.register(false)
	equal(InputActions.prompt(&"move_forward", true), "Left stick", "as usual")


func test_sentences_name_the_own_keys() -> void:
	equal(InputActions.fill("Hold {sprint} to run, then {click}.", false), "Hold Shift to run, then click.", "as usual")
	InputActions.change(&"use_item", _key(KEY_F))
	InputActions.change(&"sprint", _key(KEY_Q))
	equal(InputActions.fill("Hold {sprint} to run, then {click}.", false), "Hold Q to run, then press F.", "with own keys")
	equal(InputActions.fill("{Click} here", true), "Press Right trigger here", "with a controller")
	Settings.write(&"switch_work", true)
	equal(InputActions.fill("{Hold} to aim, {let go} to throw.", false), "Press to aim, press again to throw.", "without holding")
	Settings.write(&"switch_work", false)
	for chapter in GuideBook.CHAPTERS:
		for step: Dictionary in chapter["steps"]:
			var text := InputActions.fill(step["how"], false)
			check("{" not in text and "None" not in text, "%s: %s" % [step["id"], text])
			for key in ControlsPanel.caps(step["keys"] + step["pad"], false):
				check(key != "None" and "{" not in key, "%s names its keys" % step["id"])
