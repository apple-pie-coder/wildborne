extends Node
## Autoload "Settings". Player preferences, kept apart from save games.

signal changed

enum Quality { LOW, MEDIUM, HIGH, ULTRA }

const PATH := "user://settings.cfg"
const SECTION := "settings"
const KEYS_SECTION := "controls"
const DEFAULTS: Dictionary[StringName, Variant] = {
	&"master": 0.9, &"music": 0.7, &"ambience": 0.8, &"effects": 0.9,
	&"sensitivity": 1.0, &"invert_y": false, &"field_of_view": 65.0,
	&"quality": Quality.HIGH, &"render_scale": 1.0, &"fullscreen": false, &"vsync": true,
	&"hud_scale": 1.0, &"show_clock": true, &"show_compass": true, &"auto_update": true,
	&"show_minimap": true, &"minimap_range": 1, &"show_guide": true, &"knows_controls": false,
	# Pressed once instead of held.
	&"switch_sprint": false, &"switch_walk": false, &"switch_work": false, &"swap_sticks": false,
	&"text_size": 0, &"strong_contrast": false, &"colour_help": 0, &"colour_strength": 0.8, &"captions": false, &"centre_dot": false,
	&"calm_camera": false, &"calm_light": false,
}

var _values: Dictionary[StringName, Variant] = DEFAULTS.duplicate()
var _path: String = PATH


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputActions.register()
	if OS.has_feature("mobile"):
		_values[&"quality"] = Quality.LOW
		_values[&"render_scale"] = 0.75
	load_from(PATH)
	InputActions.register(_values[&"swap_sticks"])
	apply()


func read(key: StringName) -> Variant:
	return _values[key]


func write(key: StringName, value: Variant) -> void:
	if not DEFAULTS.has(key) or typeof(value) != typeof(DEFAULTS[key]):
		push_error("'%s' is not a setting or has the wrong type" % key)
		return
	if _values[key] == value:
		return
	_values[key] = value
	if key == &"swap_sticks":
		InputActions.register(value)
	apply()
	save()
	changed.emit()


func load_from(path: String) -> void:
	_path = path
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	for key in DEFAULTS:
		var value: Variant = file.get_value(SECTION, key, _values[key])
		if typeof(value) == typeof(DEFAULTS[key]):
			_values[key] = value
	var keys := {}
	if file.has_section(KEYS_SECTION):
		for action in file.get_section_keys(KEYS_SECTION):
			keys[action] = file.get_value(KEYS_SECTION, action)
	InputActions.adopt(keys)


## Another key or button for an action. Returns the action that swapped with it.
func change_key(action: StringName, event: InputEvent) -> StringName:
	var swapped := InputActions.change(action, event)
	save()
	changed.emit()
	return swapped


func reset_keys() -> void:
	InputActions.reset()
	save()
	changed.emit()


func save() -> void:
	var file := ConfigFile.new()
	for key in _values:
		file.set_value(SECTION, key, _values[key])
	var keys := InputActions.changes()
	for action in keys:
		file.set_value(KEYS_SECTION, action, keys[action])
	if file.save(_path) != OK:
		push_warning("Settings could not be saved")


func apply() -> void:
	for pair: Array in [[&"Master", &"master"], [&"Music", &"music"], [&"Ambience", &"ambience"], [&"Effects", &"effects"]]:
		if AudioServer.get_bus_index(pair[0]) >= 0:
			Sounds.set_volume(pair[0], clampf(_values[pair[1]], 0.0, 1.0))
	get_viewport().scaling_3d_scale = clampf(_values[&"render_scale"], 0.5, 1.0)
	if DisplayServer.get_name() == "headless" or OS.has_feature("mobile"):
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if _values[&"fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode and (_values[&"fullscreen"] or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN):
		DisplayServer.window_set_mode(mode)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if _values[&"vsync"] else DisplayServer.VSYNC_DISABLED)
