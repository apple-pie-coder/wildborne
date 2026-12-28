class_name CraftingPanel
extends ScreenCentre
## Recipes on the left, the chosen one in the middle, work and what is ready on the right.
## Works for bare hands and for any station.

signal backpack_wanted
signal closed

const GROUP_NAMES: Dictionary[RecipeDefinition.Group, String] = {
	RecipeDefinition.Group.TOOLS: "Tools", RecipeDefinition.Group.FIRE: "Fire and light", RecipeDefinition.Group.CLOTHING: "Clothing",
	RecipeDefinition.Group.MATERIALS: "Materials", RecipeDefinition.Group.FOOD: "Cooking", RecipeDefinition.Group.FURNITURE: "Furniture",
}
const HEIGHT := 610.0
const LEAST_HEIGHT := 440.0
## Title, frame and edges around the columns.
const AROUND := 130.0

var _player: Player
var _station: Station
var _queue: CraftingQueue
var _chosen: RecipeDefinition
var _amount: int = 1
var _rows: Array[RecipeRow] = []
var _title := WildTheme.heading("", 32)
var _list := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _picture := TextureRect.new()
var _name := WildTheme.heading("", 28)
var _text := WildTheme.label("", 19, WildTheme.MUTED)
var _facts := WildTheme.label("", 18, WildTheme.EMBER)
var _needs := VBoxContainer.new()
var _amount_text := WildTheme.label("1", 24, WildTheme.TEXT, WildTheme.BOLD_FONT)
var _make: Button
var _problem := WildTheme.label("", 18, WildTheme.EMBER)
var _jobs := VBoxContainer.new()
var _jobs_note := WildTheme.label("", 18, WildTheme.MUTED)
var _box := StationBox.new()
var _backpack: Button


func setup(player: Player, stations: StationField) -> void:
	_player = player
	_build()
	_box.setup(player, stations)
	_box.removed.connect(closed.emit)
	_player.inventory.changed.connect(_refresh)
	get_parent_control().resized.connect(_use_height)


## Opens for a station, or for bare hands when it is null.
func open(station: Station) -> void:
	_station = station
	_use_queue(station.state.queue if station != null else _player.crafting)
	visible = true
	_title.text = station.state.definition.display_name if station != null else "Crafting"
	_backpack.visible = station == null
	_box.show_station(station)
	_fill_list(station.state.definition.id if station != null else &"")
	_use_height()
	_refresh_jobs()
	_rows[0].grab_focus()
	_scroll.scroll_vertical = 0


## Lists get shorter before anything has to be drawn smaller.
func _use_height() -> void:
	var height := clampf(get_parent_control().size.y - AROUND, LEAST_HEIGHT, HEIGHT)
	# A bench with three recipes does not need the whole window.
	if _station != null and not _station.state.definition.burns:
		height = clampf(_list.get_combined_minimum_size().y, LEAST_HEIGHT, height)
	_scroll.custom_minimum_size.y = height
	_picture.custom_minimum_size = Vector2.ONE * (128.0 if height > 540.0 else 72.0)


func close() -> void:
	visible = false
	_box.show_station(null)


func _use_queue(queue: CraftingQueue) -> void:
	if _queue != null and _queue.changed.is_connected(_refresh_jobs):
		_queue.changed.disconnect(_refresh_jobs)
	_queue = queue
	_queue.changed.connect(_refresh_jobs)


func _build() -> void:
	var frame := PanelContainer.new()
	add_child(frame)
	var page := VBoxContainer.new()
	frame.add_child(page)
	var top := HBoxContainer.new()
	page.add_child(top)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	_backpack = WildTheme.button("Backpack", func() -> void: backpack_wanted.emit(), false)
	top.add_child(_backpack)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 30)
	page.add_child(columns)
	_scroll.custom_minimum_size = Vector2(330, HEIGHT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	columns.add_child(_scroll)
	var padding := MarginContainer.new()
	padding.add_theme_constant_override("margin_right", 14)
	padding.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(padding)
	_list.add_theme_constant_override("separation", 5)
	padding.add_child(_list)
	_build_details(columns)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 320
	columns.add_child(right)
	right.add_child(_box)
	right.add_child(WildTheme.label("In work", 18, WildTheme.MUTED))
	_jobs_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_jobs_note.custom_minimum_size.x = 320
	right.add_child(_jobs_note)
	var jobs := ScrollContainer.new()
	jobs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	jobs.follow_focus = true
	jobs.custom_minimum_size.y = 100
	jobs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_jobs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jobs.add_child(_jobs)
	right.add_child(jobs)


func _build_details(columns: HBoxContainer) -> void:
	var middle := VBoxContainer.new()
	middle.custom_minimum_size.x = 340
	columns.add_child(middle)
	_picture.custom_minimum_size = Vector2(128, 128)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	middle.add_child(_picture)
	middle.add_child(_name)
	for text: Label in [_facts, _text, _problem]:
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = 340
	middle.add_child(_facts)
	middle.add_child(_text)
	_needs.add_theme_constant_override("separation", 4)
	_needs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_child(_needs)
	middle.add_child(_problem)
	var bottom := HBoxContainer.new()
	middle.add_child(bottom)
	var less := WildTheme.button("−", func() -> void: _change_amount(-1), false)
	var more := WildTheme.button("+", func() -> void: _change_amount(1), false)
	_amount_text.custom_minimum_size.x = 40
	_amount_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for part: Control in [less, _amount_text, more]:
		bottom.add_child(part)
	for button: Button in [less, more]:
		button.custom_minimum_size.x = 48
	_make = WildTheme.button("Make", _start)
	_make.alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom.add_child(_make)


func _fill_list(station: StringName) -> void:
	for child in _list.get_children():
		child.free()
	_rows.clear()
	var group := -1
	var choice := ButtonGroup.new()
	for recipe in Session.recipes.for_station(station):
		if recipe.group != group:
			group = recipe.group
			_list.add_child(WildTheme.label(GROUP_NAMES[recipe.group], 18, WildTheme.MUTED))
		var row := RecipeRow.new(recipe, Session.recipes.picture_item(recipe))
		row.button_group = choice
		row.focus_entered.connect(func() -> void: _choose(row))
		row.pressed.connect(func() -> void: _choose(row))
		# A second press on the same recipe, or a double click, makes it at once.
		row.gui_input.connect(func(event: InputEvent) -> void:
			var click := event as InputEventMouseButton
			if (click != null and click.double_click and click.button_index == MOUSE_BUTTON_LEFT) or event.is_action_pressed(&"ui_accept"):
				_start())
		_list.add_child(row)
		_rows.append(row)


func _choose(row: RecipeRow) -> void:
	row.set_pressed_no_signal(true)
	if _chosen != row.recipe:
		_chosen = row.recipe
		_amount = 1
		Sounds.play_flat(&"ui_move", -6.0)
	_refresh()


func _change_amount(by: int) -> void:
	_amount = clampi(_amount + by, 1, maxi(_queue.possible(_chosen, _player.inventory), 1))
	_refresh()


func _start() -> void:
	var problem := _queue.add(_chosen, _amount, _player.inventory)
	Sounds.play_flat(&"ui_accept" if problem.is_empty() else &"ui_back")
	if problem.is_empty():
		_amount = 1
		_refresh()


func _refresh() -> void:
	if not visible or _chosen == null:
		return
	var pack := _player.inventory
	for row in _rows:
		row.show_state(_queue.possible(row.recipe, pack), row.recipe.tool == &"" or pack.find_tool(row.recipe.tool) != Inventory.NO_SLOT)
	var item := Session.recipes.picture_item(_chosen)
	_amount = clampi(_amount, 1, maxi(_queue.possible(_chosen, pack), 1))
	_picture.texture = item.icon
	var given := _chosen.results[item.id]
	_name.text = item.display_name + (" ×%d" % given if given > 1 else "")
	_text.text = item.description
	_facts.text = ItemFacts.effects(item)
	_facts.visible = not _facts.text.is_empty()
	for child in _needs.get_children():
		child.free()
	for id in _chosen.ingredients:
		var needed := _chosen.ingredients[id] * _amount
		_needs.add_child(need_line(Session.catalogue.find(id), pack.count_of(id), needed))
	if _chosen.tool != &"":
		var has_tool := pack.find_tool(_chosen.tool) != Inventory.NO_SLOT
		_needs.add_child(WildTheme.label("With %s %s" % ["an" if String(_chosen.tool)[0] in "aeiou" else "a", _chosen.tool], 19, WildTheme.TEXT if has_tool else WildTheme.EMBER))
	_needs.add_child(WildTheme.label("Takes %d min" % roundi(_chosen.minutes * _amount), 19, WildTheme.MUTED))
	_amount_text.text = str(_amount)
	var problem := _queue.problem_with(_chosen, _amount, pack)
	_problem.text = problem
	_make.disabled = not problem.is_empty()


static func need_line(item: ItemDefinition, have: int, needed: int) -> HBoxContainer:
	var line := HBoxContainer.new()
	var icon := TextureRect.new()
	icon.texture = item.icon
	icon.custom_minimum_size = Vector2(32, 32)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	line.add_child(icon)
	var title := WildTheme.label(item.display_name, 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	line.add_child(WildTheme.label("%d / %d" % [have, needed], 20, WildTheme.MOSS if have >= needed else WildTheme.DANGER, WildTheme.BOLD_FONT))
	return line


func _refresh_jobs() -> void:
	if not visible:
		return
	var had_focus := _jobs.get_viewport().gui_get_focus_owner() != null and _jobs.is_ancestor_of(_jobs.get_viewport().gui_get_focus_owner())
	for child in _jobs.get_children():
		_jobs.remove_child(child)
		child.queue_free()
	for i in _queue.jobs.size():
		var row := JobRow.new(_queue.jobs[i], Session.recipes.picture_item(_queue.jobs[i].recipe))
		row.cancelled.connect(func() -> void: _cancel(row.job))
		_jobs.add_child(row)
	if had_focus:
		_make.grab_focus()
	if not _queue.waiting_for.is_empty():
		_jobs_note.text = _queue.waiting_for
	elif _queue.jobs.is_empty():
		_jobs_note.text = "Nothing yet"
	elif _station != null:
		_jobs_note.text = "Cooks while the fire burns" if _station.state.definition.burns else "Goes on while you are away"
	else:
		_jobs_note.text = "Goes on while you walk"
	_jobs_note.add_theme_color_override("font_color", WildTheme.EMBER if not _queue.waiting_for.is_empty() else WildTheme.MUTED)
	_refresh()


func _cancel(job: CraftingQueue.Job) -> void:
	for stack in _queue.cancel(_queue.jobs.find(job)):
		_player.actions.give(stack.item, stack.count, stack.durability)
	Sounds.play_flat(&"ui_back")
