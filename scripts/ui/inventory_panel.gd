class_name InventoryPanel
extends CenterContainer
## The backpack: a grid on the left, details and actions on the right.

const COLUMNS := 8

var _player: Player
var _slots: Array[ItemSlot] = []
var _picked: int = Inventory.NO_SLOT
var _weight := WildTheme.label("", 20, WildTheme.MUTED)
var _picture := TextureRect.new()
var _title := WildTheme.heading("", 28)
var _facts := WildTheme.label("", 19, WildTheme.EMBER)
var _text := WildTheme.label("", 20, WildTheme.MUTED)
var _use: Button
var _split: Button
var _drop: Button


func setup(player: Player) -> void:
	_player = player
	_player.inventory.changed.connect(_refresh)
	_build()
	_refresh()


func open() -> void:
	_picked = Inventory.NO_SLOT
	visible = true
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
	top.add_child(WildTheme.button("Sort", func() -> void: _player.inventory.sort_from(Player.QUICK_SLOTS), false))
	left.add_child(WildTheme.label("Quick bar", 18, WildTheme.MUTED))
	left.add_child(_make_grid(0, Player.QUICK_SLOTS))
	left.add_child(WildTheme.label("Pack", 18, WildTheme.MUTED))
	left.add_child(_make_grid(Player.QUICK_SLOTS, Player.SLOTS))
	left.add_child(WildTheme.label("Drag to move · Right-click to split · Double-click to use", 17, Color(WildTheme.MUTED, 0.75)))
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
	_use = WildTheme.button("Use", func() -> void: _player.actions.use_slot(_picked))
	_split = WildTheme.button("Split in half", func() -> void: _split_slot(_picked))
	_drop = WildTheme.button("Drop", func() -> void: _player.actions.drop_slot(_picked))
	for action: Button in [_use, _split, _drop]:
		right.add_child(action)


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
		slot.use_requested.connect(func(at: int) -> void: _player.actions.use_slot(at))
		grid.add_child(slot)
		_slots.append(slot)
	return grid


## Choosing a filled slot and then another one moves the items, which is how it
## works with a gamepad or by touch.
func _on_chosen(slot: int) -> void:
	if _picked != Inventory.NO_SLOT and _picked != slot and _player.inventory.stack_at(_picked) != null \
			and (Input.is_action_pressed(&"ui_accept") or _player.inventory.stack_at(slot) == null):
		_move(_picked, slot)
		return
	_picked = slot
	Sounds.play_flat(&"ui_move")
	_refresh()


func _move(from: int, to: int) -> void:
	if _player.inventory.move(from, to):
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
	var load_kg := _player.inventory.total_weight()
	var limit := _player.movement.carry_limit_kg
	_weight.text = "%.1f / %.0f kg" % [load_kg, limit]
	_weight.add_theme_color_override("font_color", WildTheme.DANGER if load_kg > limit else WildTheme.MUTED)
	var stack := _player.inventory.stack_at(_picked)
	_picture.texture = stack.item.icon if stack != null else null
	_title.text = stack.item.display_name if stack != null else "Nothing selected"
	_text.text = stack.item.description if stack != null else "Choose something in your pack to see what it is good for."
	_facts.text = _describe(stack) if stack != null else ""
	_use.visible = stack != null and stack.item.is_consumable()
	_split.visible = stack != null and stack.count > 1
	_drop.visible = stack != null


func _describe(stack: ItemStack) -> String:
	var facts: PackedStringArray = ["%.2f kg" % stack.weight()]
	if stack.durability >= 0:
		facts.append("%d of %d uses left" % [stack.durability, stack.item.max_durability])
	for effect: Array in [["Health", stack.item.restores_health], ["Hunger", stack.item.restores_hunger], ["Thirst", stack.item.restores_thirst], ["Stamina", stack.item.restores_stamina]]:
		if effect[1] > 0.0:
			facts.append("+%d %s" % [effect[1], effect[0]])
	return " · ".join(facts)
