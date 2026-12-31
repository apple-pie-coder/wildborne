extends Node
## Autoload "Settings". Player preferences, kept apart from save games.

signal changed

enum Quality { LOW, MEDIUM, HIGH, ULTRA }

const PATH := "user://settings.cfg"
const SECTION := "settings"
const KEYS_SECTION := "controls"
## The first one is as many as the screen shows.
const FRAME_RATES: PackedInt32Array = [0, 30, 60, 120]
const DEFAULTS: Dictionary[StringName, Variant] = {
	&"master": 0.9, &"music": 0.7, &"ambience": 0.8, &"effects": 0.9, &"voice": 0.9,
	&"sensitivity": 1.0, &"invert_y": false, &"field_of_view": 65.0, &"own_eyes": true,
	&"quality": Quality.HIGH, &"render_scale": 1.0, &"fullscreen": false, &"vsync": true,
	# Parts of the quality: 0 follows it, 1 to 4 are low to ultra. Shadows know 5 as none.
	&"plants": 0, &"view": 0, &"shadows": 0, &"picture_effects": 0,
	# Pictures per second, see FRAME_RATES, and fewer pixels when the device is too slow.
	&"frame_rate": 0, &"keep_smooth": false,
	&"hud_scale": 1.0, &"show_clock": true, &"show_compass": true, &"auto_update": true,
	&"show_minimap": true, &"minimap_range": 1, &"show_guide": true, &"knows_controls": false,
	# Pressed once instead of held.
	&"switch_sprint": false, &"switch_walk": false, &"switch_work": false, &"swap_sticks": false,
	&"text_size": 0, &"strong_contrast": false, &"colour_help": 0, &"colour_strength": 0.8, &"captions": false, &"centre_dot": false,
	# Buttons on the screen: by themselves, always, never. Places are what was moved from the usual ones.
	&"touch": 0, &"touch_size": 1.0, &"touch_strength": 0.8, &"touch_mirrored": false, &"touch_places": {},
	&"calm_camera": false, &"calm_light": false,
}

var _values: Dictionary[StringName, Variant] = DEFAULTS.duplicate()
var _path: String = PATH


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputActions.register()
	if OS.has_feature("mobile"):
		InputActions.by_touch = true
		_values[&"quality"] = Quality.LOW
		_values[&"render_scale"] = 0.75
		# Thirty steady pictures keep a phone cooler than sixty that it cannot hold.
		_values[&"frame_rate"] = 1
		_values[&"keep_smooth"] = true
		_values[&"hud_scale"] = readable_scale(DisplayServer.window_get_size(), DisplayServer.screen_get_dpi())
	load_from(PATH)
	InputActions.register(_values[&"swap_sticks"])
	apply()


## The interface size at which the usual small text is about two millimetres high.
static func readable_scale(window: Vector2i, dpi: int) -> float:
	var unit := minf(maxi(window.x, window.y) / 1600.0, mini(window.x, window.y) / 900.0) * 25.4 / maxf(dpi, 72.0)
	return clampf(snappedf(2.0 / (18.0 * maxf(unit, 0.01)), 0.05), 1.0, 1.6)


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


## For what changes many times a second, such as something being dragged: see save.
func put(key: StringName, value: Variant) -> void:
	_values[key] = value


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
	for pair: Array in [[&"Master", &"master"], [&"Music", &"music"], [&"Ambience", &"ambience"], [&"Effects", &"effects"], [&"Voice", &"voice"]]:
		if AudioServer.get_bus_index(pair[0]) >= 0:
			Sounds.set_volume(pair[0], clampf(_values[pair[1]], 0.0, 1.0))
	get_viewport().scaling_3d_scale = clampf(_values[&"render_scale"], 0.5, 1.0)
	if DisplayServer.get_name() == "headless":
		return
	Engine.max_fps = FRAME_RATES[clampi(_values[&"frame_rate"], 0, FRAME_RATES.size() - 1)]
	if OS.has_feature("mobile"):
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if _values[&"fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode and (_values[&"fullscreen"] or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN):
		DisplayServer.window_set_mode(mode)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if _values[&"vsync"] else DisplayServer.VSYNC_DISABLED)
