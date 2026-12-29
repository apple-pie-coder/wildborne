class_name ControlsPanel
extends PanelContainer
## Every key and button in one place, and what to do on the first day.

signal closed
signal change_wanted

enum Page { KEYBOARD, CONTROLLER, FIRST_DAY }

## Rows of what it does, the keyboard and mouse, and the controller. A name that begins
## with @ is an action and shows the key it really has.
const GROUPS: Array[Dictionary] = [
	{"title": "Moving", "rows": [
		["Move", ["@move_forward", "@move_left", "@move_back", "@move_right"], ["@move_forward"]],
		["Walk on by itself", ["@keep_walking"], ["@keep_walking"]],
		["Look around", ["Mouse"], ["@look_left"]],
		["Sprint", ["@sprint"], ["@sprint"]],
		["Walk slowly", ["@walk"], ["Tilt", "@move_forward"]],
		["Jump", ["@jump"], ["@jump"]],
		["Crouch", ["@crouch"], ["@crouch"]],
	]},
	{"title": "Hands", "rows": [
		["Gather, chop, drink, open", ["@interact"], ["@interact"]],
		["Use what you hold", ["@use_item"], ["@use_item"]],
		["Choose what to hold", ["@quick_1", "–", "@quick_8"], ["@quick_next"]],
		["The one before", ["@quick_previous"], ["@quick_previous"]],
		["Lie down to sleep", ["@lie_down"], ["Start, Lie down"]],
		["Drop what you hold", ["@drop_item"], ["@drop_item"]],
		["Pack up what you set down", ["@take_down"], ["@take_down"]],
	]},
	{"title": "Hunting and fishing", "rows": [
		["Aim, {let go} to shoot", ["{Hold}", "@use_item"], ["{Hold}", "@use_item"]],
		["Thrust the spear", ["@use_item"], ["@use_item"]],
		["Cast, pull when it bites", ["@use_item"], ["@use_item"]],
	]},
	{"title": "Screens", "rows": [
		["Backpack", ["@inventory"], ["@inventory"]],
		["Crafting", ["@crafting"], ["@crafting"]],
		["Map", ["@map"], ["@map"]],
		["Mark this place", ["@mark_place"], ["On the map"]],
		["Mini map: nearer, further, off", ["@zoom_minimap"], ["Settings"]],
		["Journal: skills, pages, places", ["@journal"], ["Start, Journal"]],
		["Guide, step by step", ["@guide"], ["Start, Guide"]],
		["These controls", ["@controls"], ["Start, Controls"]],
		["Pause, back", ["@pause"], ["Start"]],
	]},
	{"title": "Building, with a mallet", "rows": [
		["Choose a part", ["@build_menu"], ["@build_menu"]],
		["Put it up", ["@use_item"], ["@use_item"]],
		["Turn it", ["@turn_part"], ["@turn_part"]],
		["Take down what you look at", ["@take_down"], ["@take_down"]],
	]},
]
const COLUMN := 430.0
## Words beside the caps, not keys.
const QUIET: PackedStringArray = ["–", "Hold", "Press", "Tilt"]

var _page := Page.KEYBOARD
var _tabs: Array[Button] = []
var _pages: Array[Control] = []
var _back: Button
var _stage := MarginContainer.new()


func _ready() -> void:
	theme = WildTheme.build()
	var column := VBoxContainer.new()
	add_child(column)
	column.add_child(WildTheme.heading("Controls"))
	var tabs := HBoxContainer.new()
	column.add_child(tabs)
	for page: Page in [Page.KEYBOARD, Page.CONTROLLER, Page.FIRST_DAY]:
		var tab := WildTheme.button(["Keyboard and mouse", "Controller", "Your first day"][page], func() -> void: show_page(page), false)
		tab.toggle_mode = true
		tabs.add_child(tab)
		_tabs.append(tab)
	column.add_child(_stage)
	_fill()
	var tools := HBoxContainer.new()
	column.add_child(tools)
	_back = WildTheme.button("Back", func() -> void: closed.emit())
	tools.add_child(_back)
	tools.add_child(WildTheme.button("Change keys and buttons", func() -> void: change_wanted.emit()))
	show_page(Page.KEYBOARD)


## Every page is made anew, because keys and the size of the text can change.
func _fill() -> void:
	for page in _pages:
		_stage.remove_child(page)
		page.queue_free()
	_pages.clear()
	_stage.custom_minimum_size = Vector2.ZERO
	for page: Control in [_make_list(false), _make_list(true), _make_first_day()]:
		_stage.add_child(page)
		_pages.append(page)
	# One on top of the other, so the panel keeps its size.
	for page in _pages:
		_stage.custom_minimum_size = _stage.custom_minimum_size.max(page.get_combined_minimum_size())


func open(gamepad: bool = false) -> void:
	visible = true
	_fill()
	show_page(Page.CONTROLLER if gamepad else Page.KEYBOARD)
	_back.grab_focus()


func show_page(page: Page) -> void:
	_page = page
	for i in _pages.size():
		_pages[i].visible = i == page
		_tabs[i].set_pressed_no_signal(i == page)


## The keys of one row as they are written on the caps.
static func caps(keys: Array, gamepad: bool) -> PackedStringArray:
	var names: PackedStringArray = []
	for key: String in keys:
		names.append(InputActions.prompt(StringName(key.trim_prefix("@")), gamepad) if key.begins_with("@") else InputActions.fill(key, gamepad))
	return names


func _make_list(gamepad: bool) -> Control:
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 48)
	for side: Array in [[0, 1], [2, 3, 4]]:
		var column := VBoxContainer.new()
		column.custom_minimum_size.x = COLUMN
		column.add_theme_constant_override("separation", 7)
		both.add_child(column)
		for index: int in side:
			var title := WildTheme.label(GROUPS[index]["title"], 18, WildTheme.EMBER, WildTheme.BOLD_FONT)
			title.custom_minimum_size.y = 34
			title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			column.add_child(title)
			for row: Array in GROUPS[index]["rows"]:
				column.add_child(_make_row(InputActions.fill(row[0], gamepad), caps(row[2] if gamepad else row[1], gamepad)))
	return both


func _make_row(text: String, keys: PackedStringArray) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	var title := WildTheme.label(text, 21)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	for key in keys:
		row.add_child(WildTheme.label(key, 18, WildTheme.MUTED) if key in QUIET else WildTheme.key_cap(key))
	return row


func _make_first_day() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	var take := InputActions.prompt(&"interact", false)
	var make := InputActions.prompt(&"crafting", false)
	for step: Array in [
		["Look for berries, nettles, stones and fallen branches", "Walk up to one and hold %s. The nettles give fibre as well as leaves." % take],
		["Drink at the lake", "Stand at the edge, look at the water and press %s." % take],
		["Make tools", "Press %s. What you can make already is at the top. Begin with cord and stone tools." % make],
		["Make a fire before dark", "Make a campfire, take it in your hand and %s to set it up. Press %s at the fire, add wood and light it." % [InputActions.fill("{click}", false), take]],
		["Cook and stay warm", "The screen of the fire has the recipes too. The rings at the bottom left show health, food, water, warmth and rest."],
		["Sleep", "Press %s to lie down anywhere. A reed mat beside a fire is far more restful: set it up and press %s. The game saves by itself." % [InputActions.prompt(&"lie_down", false), take]],
	]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		column.add_child(row)
		var number := WildTheme.heading(str(column.get_child_count()), 30)
		number.add_theme_color_override("font_color", WildTheme.EMBER)
		number.custom_minimum_size.x = 26
		number.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		row.add_child(number)
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", 0)
		row.add_child(words)
		words.add_child(WildTheme.label(step[0], 22, WildTheme.TEXT, WildTheme.BOLD_FONT))
		var more := WildTheme.label(step[1], 20, WildTheme.MUTED)
		more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		more.custom_minimum_size.x = COLUMN * 2.0
		words.add_child(more)
	return column
