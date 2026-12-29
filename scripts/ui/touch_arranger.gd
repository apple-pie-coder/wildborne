class_name TouchArranger
extends CanvasLayer
## Lets the player push the buttons on the screen to where the thumbs are.

signal closed

var _buttons := TouchControls.new()
var _shade := ColorRect.new()
var _bar := PanelContainer.new()
var _done: Button
var _taken: StringName = &""


func _init() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_shade.color = Color(0.05, 0.07, 0.06, 0.93)
	_shade.gui_input.connect(_on_input)
	_shade.focus_mode = Control.FOCUS_NONE
	add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_buttons.is_arranging = true
	add_child(_buttons)
	_buttons.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bar.theme = WildTheme.build()
	add_child(_bar)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 380
	_bar.add_child(column)
	column.add_child(WildTheme.heading("Move the buttons", 30))
	var text := WildTheme.label("Drag each one to where your thumb reaches it.", 19, WildTheme.MUTED)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = 380
	column.add_child(text)
	var row := HBoxContainer.new()
	column.add_child(row)
	_done = WildTheme.button("Done", close, false)
	row.add_child(_done)
	row.add_child(WildTheme.button("All back to the usual places", func() -> void:
		Settings.write(&"touch_places", {})
		_buttons.queue_redraw(), false))
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.grow_vertical = Control.GROW_DIRECTION_BOTH
	_bar.position.x -= _buttons.size.x * 0.12
	_done.grab_focus()


func close() -> void:
	closed.emit()
	queue_free()


## The mouse, or the finger that stands in for it.
func _on_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		_taken = _buttons.button_at(click.position) if click.pressed else &""
		if not click.pressed:
			Settings.save()
	var motion := event as InputEventMouseMotion
	if motion != null and _taken != &"":
		push(_taken, motion.relative)


func push(button: StringName, by: Vector2) -> void:
	# From where it is seen: at an edge it does not run away unseen.
	var before := _buttons.place_of(button)
	var places := (Settings.read(&"touch_places") as Dictionary).duplicate()
	var moved: Vector2 = places.get(String(button), Vector2.ZERO)
	places[String(button)] = moved + by
	Settings.put(&"touch_places", places)
	var after := _buttons.place_of(button)
	places[String(button)] = moved + Vector2(after.x - before.x, after.y - before.y)
	Settings.put(&"touch_places", places)
	_buttons.queue_redraw()
