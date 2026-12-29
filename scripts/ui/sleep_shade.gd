class_name SleepShade
extends ColorRect
## Darkness over the world while sleeping, with the hour going by.

const FADE := 0.7
## Seconds to lie down before it gets dark.
const LYING_DOWN := 1.7

var _clock: WorldClock
var _hour := WildTheme.heading("", 54)
var _hint := WildTheme.label("", 19, WildTheme.MUTED)
var _tween: Tween


func _init() -> void:
	visible = false


func setup(clock: WorldClock) -> void:
	_clock = clock
	color = Color(0.015, 0.02, 0.03)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var column := VBoxContainer.new()
	centre.add_child(column)
	for text: Label in [_hour, _hint]:
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(text)
	_hint.text = "Press any key to wake up"


## `sleeping` tells how to wake up. Otherwise it only hides that the place has changed.
func cover(dark: bool, sleeping: bool = true) -> void:
	_hint.modulate.a = 1.0 if sleeping else 0.0
	if _tween != null:
		_tween.kill()
	visible = true
	modulate.a = 0.0 if dark else 1.0
	_tween = create_tween()
	if dark and sleeping:
		_tween.tween_interval(LYING_DOWN)
	_tween.tween_property(self, "modulate:a", 1.0 if dark else 0.0, FADE if dark else FADE * 1.6)
	if not dark:
		_tween.tween_callback(hide)


func _process(_delta: float) -> void:
	if visible:
		_hour.text = _clock.clock_text()
