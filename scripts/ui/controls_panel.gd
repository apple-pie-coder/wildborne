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
		["Level the ground with a spade", ["{Hold}", "@use_item"], ["{Hold}", "@use_item"]],
		["Choose what to hold", ["@quick_1", "–", "@quick_8"], ["@quick_next"]],
		["The one before", ["@quick_previous"], ["@quick_previous"]],
		["Lie down to sleep", ["@lie_down"], ["Start, Lie down"]],
		["Drop what you hold", ["@drop_item"], ["@inventory", "and", "Drop"]],
		["Take apart what you set up", ["@take_down"], ["@take_down"]],
	]},
	{"title": "Hunting, fighting, fishing", "rows": [
		["Aim, {let go} to shoot", ["{Hold}", "@use_item"], ["{Hold}", "@use_item"]],
		["Thrust the spear", ["@use_item"], ["@use_item"]],
		["Block with a shield or a weapon", ["{Hold}", "@guard"], ["{Hold}", "@guard"]],
		["Step aside while blocking", ["@guard", "and", "@jump"], ["@guard", "and", "@jump"]],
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
		["Cheats", ["@cheats"], ["Start, Cheats"]],
		["Pause, back", ["@pause"], ["Start"]],
	]},
	{"title": "Building, with a mallet", "rows": [
		["Choose a part", ["@build_menu"], ["@build_menu"]],
		["Put it up", ["@use_item"], ["@use_item"]],
		["Turn it", ["@turn_part"], ["@turn_part"]],
		["Take down what you look at", ["@take_down"], ["@take_down"]],
	]},
	{"title": "Building a fire, a well, a bed", "rows": [
		["Choose it, then a place", ["@crafting"], ["@crafting"]],
		["Turn it", ["@turn_part"], ["@turn_part"]],
		["Build it there", ["@use_item"], ["@use_item"]],
		["Stop, go on later", ["@interact"], ["@interact"]],
	]},
	{"title": "On the water", "rows": [
		["Climb out, climb aboard", ["@interact"], ["@interact"]],
		["Take the paddle, put it away", ["@interact"], ["@interact"]],
		["Paddle and turn", ["@move_forward", "@move_left", "@move_back", "@move_right"], ["@move_forward"]],
		["Dive, go deeper", ["@crouch"], ["@crouch"]],
		["Come up", ["@jump"], ["@jump"]],
		["Swim faster under water", ["@sprint"], ["@sprint"]],
	]},
	{"title": "Animals and riding", "rows": [
		["Feed one from the hand, look after it", ["@interact"], ["@interact"]],
		["Cut grass, with a knife", ["{Hold}", "@interact"], ["{Hold}", "@interact"]],
		["Get on a horse, get off", ["@interact"], ["@interact"]],
		["Look after a horse with a halter", ["@crouch", "then", "@interact"], ["@crouch", "then", "@interact"]],
		["Gallop", ["@sprint"], ["@sprint"]],
	]},
]
## The same for fingers: what it does and the button, or how the finger moves.
const TOUCH_GROUPS: Array[Dictionary] = [
	{"title": "Moving", "rows": [
		["Move", ["Left thumb"]], ["Look around", ["Right thumb"]],
		["Sprint", ["Stick all the way"]], ["Walk on by itself", ["Stick up to the arrows"]],
		["Jump", ["@jump"]], ["Crouch", ["@crouch"]],
	]},
	{"title": "Hands", "rows": [
		["Gather, chop, drink, open", ["Hold", "@interact"]], ["Use what you hold", ["@use_item"]], ["Level the ground with a spade", ["Hold", "@use_item"]],
		["Aim, let go to shoot", ["Hold", "@use_item", "and move"]],
		["Block an attack", ["Hold", "@guard"]], ["Step aside while blocking", ["@guard", "then", "@jump"]], ["Strike while blocking", ["@guard", "then", "@use_item"]], ["Choose what to hold", ["Quick bar"]],
		["Take apart what you set up", ["@take_down"]], ["Lie down to sleep", ["@pause", "Lie down"]],
	]},
	{"title": "Screens", "rows": [
		["Backpack", ["@inventory"]], ["Crafting", ["@crafting"]], ["Map", ["@map", "or", "Mini map"]],
		["Journal, guide, settings", ["@pause"]],
	]},
	{"title": "In the backpack and on the map", "rows": [
		["Move something", ["Drag"]], ["Use it", ["Tap twice"]], ["Take half", ["Hold for a moment"]], ["Map nearer, further", ["Two fingers"]],
	]},
	{"title": "Building, with a mallet", "rows": [
		["Choose a part", ["@build_menu"]], ["Put it up", ["@use_item"]], ["Turn it", ["@turn_part"]], ["Take down what you look at", ["@take_down"]],
	]},
	{"title": "Building a fire, a well, a bed", "rows": [
		["Choose it, then a place", ["@crafting"]], ["Turn it", ["@turn_part"]], ["Build it there", ["@use_item"]], ["Stop, go on later", ["@interact"]],
	]},
	{"title": "On the water", "rows": [
		["Climb out, climb aboard", ["@interact"]], ["Take the paddle, put it away", ["@interact"]], ["Paddle and turn", ["Left thumb"]],
		["Dive, go deeper", ["@crouch"]], ["Come up", ["@jump"]],
	]},
	{"title": "Animals and riding", "rows": [
		["Feed one from the hand, look after it", ["@interact"]], ["Cut grass, with a knife", ["Hold", "@interact"]], ["Get on a horse, get off", ["@interact"]],
		["Look after a horse with a halter", ["@crouch", "then", "@interact"]], ["Gallop", ["Stick all the way"]],
	]},
]
const COLUMN := 430.0
## Less room than this is not worth scrolling in.
const LEAST_HEIGHT := 360.0
const AROUND := 232.0
## Words beside the caps, not keys.
const QUIET: PackedStringArray = ["–", "Hold", "Press", "Tilt", "and move", "and", "then", "or"]

var _page := Page.KEYBOARD
var _tabs: Array[Button] = []
var _pages: Array[Control] = []
var _back: Button
var _change := WildTheme.button("", func() -> void: change_wanted.emit())
var _stage := MarginContainer.new()
var _scroll := ScrollContainer.new()


func _ready() -> void:
	theme = WildTheme.build()
	var column := VBoxContainer.new()
	add_child(column)
	column.add_child(WildTheme.heading("Controls"))
	var tabs := HBoxContainer.new()
	column.add_child(tabs)
	for page: Page in [Page.KEYBOARD, Page.CONTROLLER, Page.FIRST_DAY]:
		var tab := WildTheme.button("", func() -> void: show_page(page), false)
		tab.toggle_mode = true
		tabs.add_child(tab)
		_tabs.append(tab)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	_stage.add_theme_constant_override("margin_right", 20)
	_scroll.add_child(_stage)
	_fill()
	var tools := HBoxContainer.new()
	column.add_child(tools)
	_back = WildTheme.button("Back", func() -> void: closed.emit())
	tools.add_child(_back)
	tools.add_child(_change)
	show_page(Page.KEYBOARD)


## Every page is made anew, because keys and the size of the text can change.
func _fill() -> void:
	for page in _pages:
		_stage.remove_child(page)
		page.queue_free()
	_pages.clear()
	for i in _tabs.size():
		_tabs[i].text = ["Fingers" if InputActions.by_touch else "Keyboard and mouse", "Controller", "Your first day"][i]
	_change.text = "Move the buttons" if InputActions.by_touch else "Change keys and buttons"
	_stage.custom_minimum_size = Vector2.ZERO
	for page: Control in [_make_list(false), _make_list(true), _make_first_day()]:
		_stage.add_child(page)
		_pages.append(page)
	# One on top of the other, so the panel keeps its size.
	for page in _pages:
		_stage.custom_minimum_size = _stage.custom_minimum_size.max(page.get_combined_minimum_size())
	_scroll.custom_minimum_size = Vector2(_stage.custom_minimum_size.x + 20.0, minf(_stage.custom_minimum_size.y, maxf(get_viewport_rect().size.y - AROUND, LEAST_HEIGHT)))
	_scroll.scroll_vertical = 0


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


## The same as controls to add to a row. Buttons on the screen show their picture.
static func make_caps(keys: Array, gamepad: bool, text_size: int = 18) -> Array[Control]:
	var made: Array[Control] = []
	var seen: PackedStringArray = []
	var names := caps(keys, gamepad)
	for i in keys.size():
		var by_finger := InputActions.by_touch and not gamepad
		var action := StringName((keys[i] as String).trim_prefix("@"))
		var title := InputActions.prompt(&"look_left", false) if by_finger and names[i] == "Mouse" else names[i]
		if by_finger and title in seen:
			continue
		seen.append(title)
		if title in QUIET:
			made.append(WildTheme.label(title, text_size, WildTheme.MUTED))
		elif by_finger and TouchControls.ICONS.has(action):
			made.append(WildTheme.picture_cap(TouchControls.ICONS[action], title, text_size))
		else:
			made.append(WildTheme.key_cap(title, text_size))
	return made


func _make_list(gamepad: bool) -> Control:
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 48)
	var by_finger := InputActions.by_touch and not gamepad
	var groups := TOUCH_GROUPS if by_finger else GROUPS
	for side: Array in [[0, 1, 5], [2, 3, 4]]:
		var column := VBoxContainer.new()
		column.custom_minimum_size.x = COLUMN
		column.add_theme_constant_override("separation", 7)
		both.add_child(column)
		for index: int in side:
			var title := WildTheme.label(groups[index]["title"], 18, WildTheme.EMBER, WildTheme.BOLD_FONT)
			title.custom_minimum_size.y = 34
			title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			column.add_child(title)
			for row: Array in groups[index]["rows"]:
				column.add_child(_make_row(InputActions.fill(row[0], gamepad), make_caps(row[2] if gamepad else row[1], gamepad)))
	return both


func _make_row(text: String, keys: Array[Control]) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	var title := WildTheme.label(text, 21)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	for key in keys:
		row.add_child(key)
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
		["Make a fire before dark", "Choose the campfire there, look at level ground and %s: you build it on the spot. Press %s at the fire, add wood and light it." % [InputActions.fill("{click}", false), take]],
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
