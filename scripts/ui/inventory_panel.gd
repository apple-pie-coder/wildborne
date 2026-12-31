class_name InventoryPanel
extends ScreenCentre
## The backpack: worn things and a grid on the left, details and actions on the right.

signal crafting_wanted
signal closed

const COLUMNS := 8
## Slots from here on are places on the body.
const WORN := PlayerActions.WORN

var _player: Player
var _slots: Array[ItemSlot] = []
var _worn: Array[ItemSlot] = []
var _picked: int = Inventory.NO_SLOT
var _help := WildTheme.label("", 17, Color(WildTheme.MUTED, 0.75))
var _weight := WildTheme.label("", 20, WildTheme.MUTED)
var _picture := TextureRect.new()
var _title := WildTheme.heading("", 28)
var _facts := WildTheme.label("", 19, WildTheme.EMBER)
var _text := WildTheme.label("", 20, WildTheme.MUTED)
var _use: Button
var _mend: Button
var _split: Button
var _drop: Button


func setup(player: Player) -> void:
	_player = player
	_player.inventory.changed.connect(_refresh)
	_player.equipment.changed.connect(_refresh)
	_player.equipment.condition_changed.connect(_refresh)
	_build()
	_refresh()


func open() -> void:
	_picked = Inventory.NO_SLOT
	visible = true
	_help.text = "Drag to move · Tap twice to use · Hold for a moment to take half" if InputActions.by_touch else "Drag to move · Right-click to split · Double-click to use"
	_refresh()
	_slots[_player.held_slot].grab_focus()


func _build() -> void:
	var frame := PanelContainer.new()
	add_child(frame)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 32)
	frame.add_child(columns)
	var left := VBoxContainer.new()
	columns.add_child(left)
	var top := HBoxContainer.new()
	left.add_child(top)
	var title := WildTheme.heading("Backpack", 32)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_weight.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_weight)
	top.add_child(WildTheme.button("Crafting", func() -> void: crafting_wanted.emit(), false))
	top.add_child(WildTheme.button("Sort", func() -> void: _player.inventory.sort_from(Player.QUICK_SLOTS), false))
	top.add_child(WildTheme.button("Close", func() -> void: closed.emit(), false))
	left.add_child(WildTheme.label("Quick bar", 18, WildTheme.MUTED))
	left.add_child(_make_grid(0, Player.QUICK_SLOTS))
	left.add_child(WildTheme.label("Pack", 18, WildTheme.MUTED))
	left.add_child(_make_grid(Player.QUICK_SLOTS, Player.SLOTS))
	left.add_child(WildTheme.label("Worn", 18, WildTheme.MUTED))
	left.add_child(_make_worn_row())
	left.add_child(_help)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 290
	columns.add_child(right)
	_picture.custom_minimum_size = Vector2(150, 150)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	right.add_child(_picture)
	right.add_child(_title)
	right.add_child(_facts)
	for text: Label in [_text, _facts]:
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = 290
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_text)
	_use = WildTheme.button("Use", func() -> void: _use_slot(_picked))
	_split = WildTheme.button("Split in half", func() -> void: _split_slot(_picked))
	_drop = WildTheme.button("Drop", func() -> void: _player.actions.drop_slot(_picked))
	_mend = WildTheme.button("", _mend_picked)
	for action: Button in [_use, _mend, _split, _drop]:
		right.add_child(action)


## New uses for a worn tool. The hands are free only when the pack is closed.
func _mend_picked() -> void:
	if _player.actions.mend_slot(_picked):
		closed.emit()


## What mending takes, what is missing, and how good the tool will be.
func _show_mending(stack: ItemStack) -> void:
	_mend.visible = stack != null and not stack.item.mends_with.is_empty() and stack.durability < stack.item.max_durability
	if not _mend.visible:
		return
	var needs: PackedStringArray = []
	for id in stack.item.mends_with:
		needs.append("%d %s" % [stack.item.mends_with[id], Session.catalogue.find(id).display_name.to_lower()])
	_mend.text = "Mend"
	_mend.disabled = not _player.actions.mending_problem(_picked).is_empty()
	var after := _player.actions.uses_after_mending(stack)
	var result := "%d uses" % after if not stack.item.wears_thin() else "%d %%" % roundi(after * 100.0 / stack.item.max_durability)
	_text.text += "\n\nMending takes %s and brings it to %s%s" % [" and ".join(needs), result, "." if _player.actions.is_at_bench() else ". At a workbench it would be as good as new."]
	if _mend.disabled:
		_text.text += " " + _player.actions.mending_problem(_picked) + "."


func _make_grid(first: int, last: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for i in range(first, last):
		var slot := ItemSlot.new(i, true)
		slot.hint = str(i + 1) if i < Player.QUICK_SLOTS else ""
		slot.chosen.connect(_on_chosen)
		slot.move_requested.connect(_move)
		slot.split_requested.connect(_split_slot)
		slot.use_requested.connect(_use_slot)
		grid.add_child(slot)
		_slots.append(slot)
	return grid


func _make_worn_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for place in Equipment.SLOTS:
		var slot := ItemSlot.new(WORN + place, true)
		slot.caption = Equipment.SLOT_NAMES[place]
		slot.chosen.connect(_on_chosen)
		slot.move_requested.connect(_move)
		slot.use_requested.connect(_use_slot)
		row.add_child(slot)
		_worn.append(slot)
	return row


func _stack_in(slot: int) -> ItemStack:
	return _player.actions.stack_in(slot)


## Eats, puts on, takes off or sets up what lies in a slot.
func _use_slot(slot: int) -> void:
	if slot >= WORN:
		if _player.equipment.worn_at(slot - WORN) != null and not _player.equipment.take_off(slot - WORN, _player.inventory):
			_player.actions.notified.emit("Your pack is full")
		return
	var stack := _player.inventory.stack_at(slot)
	var sets_up := stack != null and stack.item.places != null
	if _player.actions.use_slot(slot) and sets_up:
		closed.emit()


## Choosing a filled slot and then another one moves the items, which is how it
## works with a gamepad or by touch.
func _on_chosen(slot: int) -> void:
	if _picked != Inventory.NO_SLOT and _picked != slot and _stack_in(_picked) != null \
			and (Input.is_action_pressed(&"ui_accept") or _stack_in(slot) == null):
		_move(_picked, slot)
		return
	_picked = slot
	Sounds.play_flat(&"ui_move")
	_refresh()


func _move(from: int, to: int) -> void:
	if from >= WORN and to < WORN:
		_use_slot(from)
	elif to >= WORN:
		var stack := _stack_in(from)
		if from < WORN and stack != null and stack.item.wear_slot == to - WORN:
			_player.equipment.put_on(_player.inventory, from)
	elif _player.inventory.move(from, to):
		Sounds.play_flat(&"ui_accept")
	_picked = to
	_refresh()


func _split_slot(slot: int) -> void:
	var stack := _player.inventory.stack_at(slot)
	if stack != null and stack.count > 1:
		@warning_ignore("integer_division")
		if _player.inventory.split(slot, stack.count / 2):
			Sounds.play_flat(&"ui_accept")


func _refresh() -> void:
	if _slots.is_empty() or not visible:
		return
	for slot in _slots:
		slot.show_stack(_player.inventory.stack_at(slot.index))
		slot.is_selected = slot.index == _picked
	for slot in _worn:
		slot.show_stack(_stack_in(slot.index))
		slot.is_selected = slot.index == _picked
	var load_kg := _player.inventory.total_weight() + _player.equipment.total_weight()
	var limit := _player.movement.carry_limit_kg + _player.equipment.carry_bonus_kg()
	_weight.text = "%.1f / %.0f kg" % [load_kg, limit]
	_weight.add_theme_color_override("font_color", WildTheme.shown(WildTheme.DANGER if load_kg > limit else WildTheme.MUTED))
	var stack := _stack_in(_picked)
	_picture.texture = stack.item.icon if stack != null else null
	_title.text = stack.item.display_name if stack != null else "Nothing selected"
	_text.text = stack.item.description if stack != null else "Choose something in your pack to see what it is good for."
	_facts.text = ItemFacts.of_stack(stack) if stack != null else ""
	_use.visible = stack != null and (stack.item.is_consumable() or stack.item.is_clothing() or stack.item.places != null)
	if _use.visible:
		_use.text = ("Take off" if _picked >= WORN else "Put on") if stack.item.is_clothing() else ("Set up" if stack.item.places != null else "Use")
	_show_mending(stack)
	_split.visible = stack != null and stack.count > 1
	_drop.visible = stack != null and _picked < WORN
