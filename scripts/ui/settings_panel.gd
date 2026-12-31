class_name SettingsPanel
extends PanelContainer
## Every row changes a real setting straight away.

signal closed

enum Page { SOUND, PICTURE, DISPLAY, CONTROLS, TOUCH, KEYS, HELP }

const TITLES: Dictionary[Page, String] = {
	Page.SOUND: "Sound", Page.PICTURE: "Picture", Page.DISPLAY: "Display", Page.CONTROLS: "Controls", Page.TOUCH: "Fingers", Page.KEYS: "Keys", Page.HELP: "Easier to use",
}
const WIDTH := 880.0
const HEIGHT := 520.0
const LEAST_HEIGHT := 330.0
## What stands above and below the pages.
const AROUND := 262.0

var keys := KeysPage.new()

var _page := Page.SOUND
var _pages: Dictionary[Page, ScrollContainer] = {}
var _tabs: Dictionary[Page, Button] = {}
var _stage := Control.new()
var _arranger: TouchArranger
var _rows: VBoxContainer
var _back: Button
var _toggles: Dictionary[StringName, CheckButton] = {}
var _choices: Dictionary[StringName, OptionButton] = {}


func _ready() -> void:
	theme = WildTheme.build()
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = WIDTH
	add_child(column)
	column.add_child(WildTheme.heading("Settings"))
	var tabs := HFlowContainer.new()
	column.add_child(tabs)
	_stage.custom_minimum_size = Vector2(WIDTH, HEIGHT)
	column.add_child(_stage)
	for page: Page in TITLES:
		var tab := WildTheme.button(TITLES[page], func() -> void: show_page(page), false)
		tab.toggle_mode = true
		tabs.add_child(tab)
		_tabs[page] = tab
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = true
		_stage.add_child(scroll)
		scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_pages[page] = scroll
		# Keeps the values clear of the scroll bar.
		var room := MarginContainer.new()
		room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		room.add_theme_constant_override("margin_right", 20)
		scroll.add_child(room)
		_rows = VBoxContainer.new()
		_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_rows.add_theme_constant_override("separation", 12)
		room.add_child(_rows)
		_fill(page)
	column.add_child(keys.note())
	keys.note().custom_minimum_size.y = 26
	_back = WildTheme.button("Back", func() -> void: closed.emit())
	column.add_child(_back)
	show_page(Page.SOUND)


func _fill(page: Page) -> void:
	match page:
		Page.SOUND:
			_slider("Overall volume", &"master", 0.0, 1.0, 0.05, true)
			_slider("Music", &"music", 0.0, 1.0, 0.05, true)
			_slider("Nature", &"ambience", 0.0, 1.0, 0.05, true)
			_slider("Effects", &"effects", 0.0, 1.0, 0.05, true)
			_slider("Voice of the survivor", &"voice", 0.0, 1.0, 0.05, true)
			_toggle("Describe sounds in words", &"captions", "Shows what can be heard and where it comes from, such as a wolf behind you.")
		Page.PICTURE:
			_choice("Quality", &"quality", ["Low", "Medium", "High", "Ultra"], "For everything that has no choice of its own below.")
			_choice("Plants", &"plants", ["As above", "Low", "Medium", "High", "Ultra"], "How thick the grass stands.")
			_choice("View", &"view", ["As above", "Low", "Medium", "High", "Ultra"], "How far off trees and rocks show all their detail.")
			_choice("Shadows", &"shadows", ["As above", "Low", "Medium", "High", "Ultra", "None"])
			_choice("Effects", &"picture_effects", ["As above", "Low", "Medium", "High", "Ultra"], "Fur, glow and soft shade in corners.")
			_section("If it does not run smoothly")
			_slider("Render scale", &"render_scale", 0.5, 1.0, 0.05, true)
			_toggle("Keep it smooth by itself", &"keep_smooth", "Draws the world less finely while the device cannot keep up.")
			_choice("Pictures per second", &"frame_rate", ["As the screen", "At most 30", "At most 60", "At most 120"], "Fewer save the battery and keep the device cooler.")
			_section("Picture")
			_slider("Field of view", &"field_of_view", 50.0, 90.0, 1.0)
			_toggle("Through your own eyes in a house", &"own_eyes", "Switched off, the view stays behind you, between the walls.")
			if not OS.has_feature("mobile"):
				_toggle("Full screen", &"fullscreen")
				_toggle("Vertical sync", &"vsync")
		Page.DISPLAY:
			_slider("Interface size", &"hud_scale", 0.8, 1.6, 0.05, true)
			_toggle("Show the clock", &"show_clock")
			_toggle("Show the compass", &"show_compass")
			_toggle("Show the mini map", &"show_minimap")
			_toggle("Show the guide", &"show_guide")
			if Updates.is_supported():
				_toggle("Install new versions by itself" if Updates.installs else "Say when a new version is out", &"auto_update")
		Page.CONTROLS:
			_slider("Look sensitivity", &"sensitivity", 0.2, 3.0, 0.05, true)
			_toggle("Invert vertical look", &"invert_y")
			_toggle("Swap the sticks of the controller", &"swap_sticks", "Walk with the right stick and look with the left one.")
			_section("Press once instead of holding")
			_toggle("Work and aim", &"switch_work", "Press once and the work goes on until it is done, you press again or walk away. With a bow or spear, the second press lets go.")
			_toggle("Sprint", &"switch_sprint", "Until you stand still or press again.")
			_toggle("Walk slowly", &"switch_walk")
		Page.TOUCH:
			_choice("Buttons on the screen", &"touch", ["When you touch it", "Always", "Never"],
					"" if OS.has_feature("mobile") else "With Always, the mouse works like a finger on a computer.")
			_slider("Size of the buttons", &"touch_size", 0.7, 1.4, 0.05, true)
			_slider("How clearly they show", &"touch_strength", 0.25, 1.0, 0.05, true)
			_toggle("Left-handed", &"touch_mirrored", "The stick under the right thumb, the buttons under the left one.")
			var move := WildTheme.button("Move the buttons", arrange_buttons, false)
			move.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			_rows.add_child(move)
		Page.KEYS:
			_rows.add_child(keys)
		Page.HELP:
			_choice("Size of the text", &"text_size", ["Usual", "Bigger", "Biggest"])
			_toggle("Strong contrast", &"strong_contrast", "Solid panels, brighter text and a thicker frame around what is chosen.")
			_choice("Help with colours", &"colour_help", ["Off", "Red is hard to see", "Green is hard to see", "Blue is hard to see"], "Shifts colours that look alike, in the world as well: ripe berries, maps, signs.")
			_slider("How much help with colours", &"colour_strength", 0.2, 1.0, 0.05, true)
			_toggle("Calm camera", &"calm_camera", "The view neither widens while sprinting nor closes in while aiming.")
			_toggle("A dot in the middle of the picture", &"centre_dot", "Something steady to look at helps against motion sickness.")
			_toggle("No flashes", &"calm_light", "Lightning is only heard, and no light flickers.")


func arrange_buttons() -> void:
	_arranger = TouchArranger.new()
	_arranger.closed.connect(func() -> void:
		_arranger = null
		_tabs[_page].grab_focus())
	add_child(_arranger)


## One step back that stays within the settings. False when there is none.
func step_back() -> bool:
	if _arranger == null:
		return false
	_arranger.close()
	return true


func open() -> void:
	visible = true
	_stage.custom_minimum_size.y = clampf(get_viewport_rect().size.y - AROUND, LEAST_HEIGHT, HEIGHT)
	# Some switch themselves off while playing.
	for key in _toggles:
		_toggles[key].set_pressed_no_signal(Settings.read(key))
	for key in _choices:
		_choices[key].selected = Settings.read(key)
	show_page(_page)


func show_page(page: Page) -> void:
	keys.stop_waiting()
	keys.note().text = ""
	_page = page
	for each in _pages:
		_pages[each].visible = each == page
		_tabs[each].set_pressed_no_signal(each == page)
	if is_visible_in_tree():
		_tabs[page].grab_focus()


func _section(text: String) -> void:
	var title := WildTheme.label(text, 18, WildTheme.EMBER, WildTheme.BOLD_FONT)
	title.custom_minimum_size.y = 40
	title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_rows.add_child(title)


func _row(text: String, control: Control, why: String = "") -> void:
	var row := HBoxContainer.new()
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", 0)
	words.add_child(WildTheme.label(text))
	if not why.is_empty():
		var more := WildTheme.label(why, 18, WildTheme.MUTED)
		more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		more.custom_minimum_size.x = 320
		words.add_child(more)
	row.add_child(words)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	control.accessibility_name = text
	control.accessibility_description = why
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
	slider.accessibility_name = text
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


func _toggle(text: String, key: StringName, why: String = "") -> void:
	var toggle := CheckButton.new()
	toggle.button_pressed = Settings.read(key)
	toggle.toggled.connect(func(on: bool) -> void:
		Sounds.play_flat(&"ui_accept")
		Settings.write(key, on))
	_toggles[key] = toggle
	_row(text, toggle, why)


func _choice(text: String, key: StringName, names: PackedStringArray, why: String = "") -> void:
	var choice := OptionButton.new()
	for title in names:
		choice.add_item(title)
	choice.selected = Settings.read(key)
	choice.custom_minimum_size.x = 180
	_choices[key] = choice
	choice.item_selected.connect(func(index: int) -> void: Settings.write(key, index))
	_row(text, choice, why)
