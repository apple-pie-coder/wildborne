class_name ItemSlot
extends Control
## Shows one inventory slot and turns mouse, touch and gamepad input into requests.

signal chosen(slot: int)
signal move_requested(from: int, to: int)
signal split_requested(slot: int)
signal use_requested(slot: int)

const SIDE := 74.0
## Holding a finger on it this long means half of it.
const HOLD_SECONDS := 0.5

var index: int
var interactive: bool = false
## Whether its contents can be dragged away.
var is_movable: bool = true
## Written into the empty slot, for example what is worn there.
var caption: String = ""
var is_selected: bool = false:
	set(value):
		is_selected = value
		queue_redraw()
var is_lifted: bool = false:
	set(value):
		is_lifted = value
		queue_redraw()
var hint: String = ""

var _stack: ItemStack
var _hold := Timer.new()


func _init(p_index: int = 0, p_interactive: bool = false) -> void:
	index = p_index
	interactive = p_interactive
	custom_minimum_size = Vector2.ONE * SIDE
	focus_mode = Control.FOCUS_ALL if interactive else Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	_hold.one_shot = true
	_hold.wait_time = HOLD_SECONDS
	_hold.timeout.connect(func() -> void:
		if not get_viewport().gui_is_dragging():
			split_requested.emit(index))
	add_child(_hold)


func show_stack(stack: ItemStack) -> void:
	_stack = stack
	tooltip_text = stack.item.display_name if stack != null and interactive else ""
	accessibility_name = "%d %s" % [stack.count, stack.item.display_name] if stack != null else (caption if not caption.is_empty() else "Empty")
	accessibility_description = "Slot %d" % (index + 1)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not interactive:
		return
	var click := event as InputEventMouseButton
	if click != null and not click.pressed:
		_hold.stop()
	if click != null and click.pressed:
		match click.button_index:
			MOUSE_BUTTON_LEFT:
				grab_focus()
				if click.double_click:
					use_requested.emit(index)
				else:
					chosen.emit(index)
					if InputActions.by_touch and _stack != null and _stack.count > 1:
						_hold.start()
			MOUSE_BUTTON_RIGHT:
				grab_focus()
				split_requested.emit(index)
	elif event.is_action_pressed(&"ui_accept"):
		chosen.emit(index)
		accept_event()


func _get_drag_data(_at: Vector2) -> Variant:
	if not interactive or not is_movable or _stack == null:
		return null
	var holder := Control.new()
	var picture := TextureRect.new()
	picture.texture = _stack.item.icon
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size = Vector2.ONE * SIDE * 0.9
	picture.position = -picture.size * 0.5
	holder.add_child(picture)
	set_drag_preview(holder)
	return {"from_slot": index}


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return interactive and is_movable and data is Dictionary and (data as Dictionary).has("from_slot")


func _drop_data(_at: Vector2, data: Variant) -> void:
	move_requested.emit(int(data["from_slot"]), index)


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	var hovered := interactive and (has_focus() or get_global_rect().has_point(get_global_mouse_position()))
	var fill := Color(0.04, 0.05, 0.04, 0.66) if not hovered else Color(0.16, 0.17, 0.13, 0.80)
	var line := WildTheme.EMBER if is_selected or is_lifted or (interactive and has_focus()) else WildTheme.LINE
	draw_style_box(WildTheme.box(Color(WildTheme.EMBER, 0.22) if is_lifted else fill, 5, line, 0), area)
	if not hint.is_empty():
		draw_string(WildTheme.BODY_FONT, Vector2(7, 4 + WildTheme.scaled(15)), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, WildTheme.scaled(15), Color(WildTheme.MUTED, 0.85))
	if _stack == null:
		if not caption.is_empty():
			draw_string(WildTheme.BODY_FONT, Vector2(0, size.y * 0.5 + 6), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, Color(WildTheme.MUTED, 0.7))
		return
	if _stack.item.icon != null:
		var side := size.x * 0.76
		draw_texture_rect(_stack.item.icon, Rect2((size - Vector2.ONE * side) * 0.5, Vector2.ONE * side), false, Color(1, 1, 1, 0.45 if is_lifted else 1.0))
	if _stack.freshness() != ItemStack.Freshness.FRESH:
		# Shows from the corner that this food should be eaten soon, or not at all.
		var spot := Vector2(size.x - 11, 11)
		draw_circle(spot, 6.5, Color(0, 0, 0, 0.7), true, -1.0, true)
		draw_circle(spot, 4.5, WildTheme.EMBER if _stack.freshness() == ItemStack.Freshness.OLD else WildTheme.DANGER, true, -1.0, true)
	if _stack.count > 1:
		var text := str(_stack.count)
		var width := WildTheme.BOLD_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var at := Vector2(size.x - width - 7, size.y - 8)
		draw_string_outline(WildTheme.BOLD_FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Color(0, 0, 0, 0.75))
		draw_string(WildTheme.BOLD_FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, WildTheme.TEXT)
	if _stack.durability >= 0:
		var left := float(_stack.durability) / _stack.item.max_durability
		var bar := Rect2(8, size.y - 10, size.x - 16, 4)
		draw_rect(bar, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * left, bar.size.y)), WildTheme.MOSS if left > 0.3 else WildTheme.DANGER)
