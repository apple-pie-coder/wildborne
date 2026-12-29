class_name StoragePanel
extends ScreenCentre
## A chest above and the backpack below. Things move by dragging, by a double click, or
## by choosing something and then a place.

signal closed

const COLUMNS := 8
## Slots from here on belong to the chest.
const CHEST := 1000
const TITLE_SIZE := 32
const SMALLEST_TITLE := 19

var station: Station

var _player: Player
var _stations: StationField
var _title := WildTheme.heading("", TITLE_SIZE)
## Takes the place of the title while the chest gets a name.
var _rename := LineEdit.new()
var _rename_button: Button
var _is_naming: bool = false
var _pack_slots: Array[ItemSlot] = []
var _chest_slots: Array[ItemSlot] = []
var _chest_grid := GridContainer.new()
var _picked: int = Inventory.NO_SLOT
var _name := WildTheme.label("", 21)
var _facts := WildTheme.label("", 18, WildTheme.MUTED)
var _weight := WildTheme.label("", 18, WildTheme.MUTED)
var _apart: Button
var _take_all: Button
var _match: Button


func setup(player: Player, stations: StationField) -> void:
	_player = player
	_stations = stations
	_build()
	_player.inventory.changed.connect(_refresh)


func open(shown: Station) -> void:
	close()
	station = shown
	station.state.changed.connect(_refresh)
	for slot in _chest_slots:
		slot.free()
	_chest_slots.clear()
	for i in station.state.storage.size():
		_chest_slots.append(_make_slot(CHEST + i, _chest_grid))
	_picked = Inventory.NO_SLOT
	_end_naming(false)
	visible = true
	_refresh()
	_chest_slots[0].grab_focus()


func close() -> void:
	if _is_naming:
		_end_naming(true)
	visible = false
	if is_instance_valid(station) and station.state.changed.is_connected(_refresh):
		station.state.changed.disconnect(_refresh)
	station = null


func _build() -> void:
	var frame := PanelContainer.new()
	add_child(frame)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	frame.add_child(page)
	var top := HBoxContainer.new()
	page.add_child(top)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.resized.connect(_fit_title)
	top.add_child(_title)
	_rename.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rename.max_length = StationState.LONGEST_NAME
	_rename.placeholder_text = "What is in it?"
	_rename.accessibility_name = "Name of the chest"
	_rename.visible = false
	_rename.text_submitted.connect(func(_text: String) -> void:
		_end_naming(true)
		_rename_button.grab_focus())
	_rename.focus_exited.connect(_end_naming.bind(true))
	top.add_child(_rename)
	_rename_button = WildTheme.button("Name it", _begin_naming, false)
	top.add_child(_rename_button)
	_apart = WildTheme.button("Pack up", _pack_up, false)
	_take_all = WildTheme.button("Take all", _take_everything, false)
	top.add_child(WildTheme.button("Sort", func() -> void: station.state.storage.sort_from(0), false))
	top.add_child(WildTheme.button("Close", func() -> void: closed.emit(), false))
	_prepare(_chest_grid)
	page.add_child(_chest_grid)
	var middle := HBoxContainer.new()
	page.add_child(middle)
	var title := WildTheme.heading("Backpack", 26)
	middle.add_child(title)
	_weight.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weight.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	middle.add_child(_weight)
	middle.add_child(_take_all)
	_match = WildTheme.button("Add to what is there", _add_matching, false)
	_match.tooltip_text = "Puts in everything the chest already holds some of"
	middle.add_child(_match)
	var pack := GridContainer.new()
	_prepare(pack)
	page.add_child(pack)
	for i in Player.SLOTS:
		var slot := _make_slot(i, pack)
		slot.hint = str(i + 1) if i < Player.QUICK_SLOTS else ""
		_pack_slots.append(slot)
	var bottom := HBoxContainer.new()
	page.add_child(bottom)
	_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bottom.add_child(_name)
	_facts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_facts.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bottom.add_child(_facts)
	bottom.add_child(_apart)
	# The window keeps its size when the button makes room for what is chosen.
	bottom.custom_minimum_size.y = _apart.get_combined_minimum_size().y


## A long name gets smaller letters instead of a wider window.
func _fit_title() -> void:
	var font := _title.get_theme_font(&"font")
	var points := TITLE_SIZE
	while points > SMALLEST_TITLE and font.get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, WildTheme.scaled(points)).x > _title.size.x:
		points -= 1
	WildTheme.resize_text(_title, points)


func _begin_naming() -> void:
	_is_naming = true
	_title.visible = false
	_rename_button.visible = false
	_rename.visible = true
	_rename.text = station.state.label
	_rename.grab_focus()
	_rename.edit()
	_rename.select_all()


## Goes back to the title, and keeps what was typed if `keeps`. An empty name brings the old
## one back.
func _end_naming(keeps: bool) -> void:
	if _is_naming and keeps and is_instance_valid(station):
		station.state.label = _rename.text
	_is_naming = false
	_rename.visible = false
	_title.visible = true
	_rename_button.visible = true
	_refresh()


func is_naming() -> bool:
	return _is_naming


func _prepare(grid: GridContainer) -> void:
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)


func _make_slot(index: int, grid: GridContainer) -> ItemSlot:
	var slot := ItemSlot.new(index, true)
	slot.custom_minimum_size = Vector2.ONE * 64.0
	slot.chosen.connect(_on_chosen)
	slot.move_requested.connect(_move)
	slot.use_requested.connect(_send)
	slot.split_requested.connect(func(at: int) -> void: _send(at, true))
	grid.add_child(slot)
	return slot


func _side(slot: int) -> Inventory:
	return station.state.storage if slot >= CHEST else _player.inventory


func _stack_in(slot: int) -> ItemStack:
	return _side(slot).stack_at(slot % CHEST) if slot != Inventory.NO_SLOT else null


func _on_chosen(slot: int) -> void:
	# Choosing the same thing twice sends it over, for gamepad and touch.
	if _picked == slot and _stack_in(slot) != null and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_send(slot)
		return
	if _picked != Inventory.NO_SLOT and _picked != slot and _stack_in(_picked) != null and _stack_in(slot) == null:
		_move(_picked, slot)
		return
	_picked = slot
	Sounds.play_flat(&"ui_move")
	_refresh()


func _move(from: int, to: int) -> void:
	var moved := false
	if _side(from) == _side(to):
		moved = _side(from).move(from % CHEST, to % CHEST)
	else:
		moved = _side(from).move_to(from % CHEST, _side(to), to % CHEST)
	if moved:
		Sounds.play_flat(&"ui_accept")
	_picked = to
	_refresh()


## To the other side, wherever there is room. `half` leaves the rest behind.
func _send(slot: int, half: bool = false) -> void:
	var stack := _stack_in(slot)
	if stack == null:
		return
	var other := _player.inventory if slot >= CHEST else station.state.storage
	var amount := ceili(stack.count * 0.5) if half else stack.count
	if _side(slot).send_to(slot % CHEST, other, amount) > 0:
		Sounds.play_flat(&"pickup")
	else:
		_player.actions.notified.emit("There is no room for it")
	_picked = Inventory.NO_SLOT
	_refresh()


func _take_everything() -> void:
	var storage := station.state.storage
	for slot in storage.size():
		if storage.stack_at(slot) != null:
			storage.send_to(slot, _player.inventory, storage.stack_at(slot).count)
	if not storage.is_empty():
		_player.actions.notified.emit("Your pack is full")


## The quick bar stays as it is.
func _add_matching() -> void:
	var storage := station.state.storage
	for slot in range(Player.QUICK_SLOTS, _player.inventory.size()):
		var stack := _player.inventory.stack_at(slot)
		if stack != null and storage.count_of(stack.item.id) > 0:
			_player.inventory.send_to(slot, storage, stack.count)


func _pack_up() -> void:
	if _stations.pack_up(station, _player):
		closed.emit()


func _refresh() -> void:
	if not visible or not is_instance_valid(station):
		return
	_title.text = station.state.label if not station.state.label.is_empty() else station.state.definition.display_name
	_fit_title()
	_rename_button.text = "Rename" if not station.state.label.is_empty() else "Name it"
	for slot in _pack_slots + _chest_slots:
		slot.show_stack(_stack_in(slot.index))
		slot.is_selected = slot.index == _picked
	var stack := _stack_in(_picked)
	_name.text = stack.item.display_name if stack != null else ("Tap twice to move it, hold for half" if InputActions.by_touch else "Double-click to move, right-click for half")
	_name.add_theme_color_override("font_color", WildTheme.shown(WildTheme.TEXT if stack != null else WildTheme.MUTED))
	WildTheme.resize_text(_name, 21 if stack != null else 18)
	_facts.text = ItemFacts.of_stack(stack) if stack != null else ""
	var load_kg := _player.burden_kg()
	_weight.text = "%.1f / %.0f kg" % [load_kg, _player.movement.carry_limit_kg]
	_weight.add_theme_color_override("font_color", WildTheme.shown(WildTheme.DANGER if load_kg > _player.movement.carry_limit_kg else WildTheme.MUTED))
	_apart.visible = stack == null
	_apart.disabled = not station.state.is_empty()
	_apart.text = "Pack up" if station.state.is_empty() else "Empty it to pack it up"
	_take_all.disabled = station.state.storage.is_empty()
