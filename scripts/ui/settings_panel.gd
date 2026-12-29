class_name SettingsPanel
extends PanelContainer
## Every row changes a real setting straight away.

signal closed

var _rows := VBoxContainer.new()
var _back: Button
var _toggles: Dictionary[StringName, CheckButton] = {}


func _ready() -> void:
	theme = WildTheme.build()
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 640
	add_child(column)
	column.add_child(WildTheme.heading("Settings"))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 540
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 8)
	# Keeps the values clear of the scroll bar.
	var room := MarginContainer.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.add_theme_constant_override("margin_right", 20)
	room.add_child(_rows)
	scroll.add_child(room)
	_section("Sound")
	_slider("Overall volume", &"master", 0.0, 1.0, 0.05, true)
	_slider("Nature", &"ambience", 0.0, 1.0, 0.05, true)
	_slider("Effects", &"effects", 0.0, 1.0, 0.05, true)
	_section("Camera")
	_slider("Look sensitivity", &"sensitivity", 0.2, 3.0, 0.05, true)
	_slider("Field of view", &"field_of_view", 50.0, 90.0, 1.0)
	_toggle("Invert vertical look", &"invert_y")
	_section("Picture")
	_choice("Quality", &"quality", ["Low", "Medium", "High", "Ultra"])
	_slider("Render scale", &"render_scale", 0.5, 1.0, 0.05, true)
	if not OS.has_feature("mobile"):
		_toggle("Full screen", &"fullscreen")
		_toggle("Vertical sync", &"vsync")
	_section("Display")
	_slider("Interface size", &"hud_scale", 0.8, 1.4, 0.05, true)
	_toggle("Show the clock", &"show_clock")
	_toggle("Show the compass", &"show_compass")
	_toggle("Show the mini map", &"show_minimap")
	_toggle("Show the guide", &"show_guide")
	if Updates.is_supported():
		_section("Updates")
		_toggle("Install new versions by itself", &"auto_update")
	_back = WildTheme.button("Back", func() -> void: closed.emit())
	column.add_child(_back)


func open() -> void:
	visible = true
	# Some switch themselves off while playing.
	for key in _toggles:
		_toggles[key].set_pressed_no_signal(Settings.read(key))
	_back.grab_focus()


func _section(text: String) -> void:
	var title := WildTheme.label(text, 18, WildTheme.EMBER, WildTheme.BOLD_FONT)
	title.custom_minimum_size.y = 36
	title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_rows.add_child(title)


func _row(text: String, control: Control) -> void:
	var row := HBoxContainer.new()
	var title := WildTheme.label(text)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	row.add_child(control)
	_rows.add_child(row)


func _slider(text: String, key: StringName, low: float, high: float, step: float, percent: bool = false) -> void:
	var box := HBoxContainer.new()
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.custom_minimum_size = Vector2(240, 30)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value = Settings.read(key)
	var shown := WildTheme.label("", 20, WildTheme.MUTED)
	shown.custom_minimum_size.x = 62
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var describe := func(value: float) -> String: return "%d%%" % roundi(value * 100.0) if percent else str(roundi(value))
	shown.text = describe.call(slider.value)
	slider.value_changed.connect(func(value: float) -> void:
		shown.text = describe.call(value)
		Settings.write(key, value))
	box.add_child(slider)
	box.add_child(shown)
	_row(text, box)


func _toggle(text: String, key: StringName) -> void:
	var toggle := CheckButton.new()
	toggle.button_pressed = Settings.read(key)
	toggle.toggled.connect(func(on: bool) -> void:
		Sounds.play_flat(&"ui_accept")
		Settings.write(key, on))
	_toggles[key] = toggle
	_row(text, toggle)


func _choice(text: String, key: StringName, names: PackedStringArray) -> void:
	var choice := OptionButton.new()
	for title in names:
		choice.add_item(title)
	choice.selected = Settings.read(key)
	choice.custom_minimum_size.x = 180
	choice.item_selected.connect(func(index: int) -> void: Settings.write(key, index))
	_row(text, choice)
