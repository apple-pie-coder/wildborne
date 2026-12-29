class_name NeedGauge
extends Control
## A ring that empties as a need runs low and pulses when it becomes serious.

const RADIUS := 27.0
const WARNING := 0.25

@export var icon: Texture2D
@export var colour: Color = Color.WHITE

var _shown: float = 1.0
var _value: float = 1.0
var _time: float = 0.0
## What a screen reader was told last, in steps of five.
var _told: int = -1


func _init(p_icon: Texture2D = null, p_colour: Color = Color.WHITE, title: String = "") -> void:
	icon = p_icon
	colour = p_colour
	tooltip_text = title
	accessibility_name = title
	custom_minimum_size = Vector2.ONE * (RADIUS * 2.0 + 8.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_value(value: float) -> void:
	_value = clampf(value, 0.0, 1.0)
	var percent := roundi(_value * 20.0) * 5
	if percent != _told:
		_told = percent
		accessibility_description = "%d percent" % percent


func _process(delta: float) -> void:
	_time += delta
	var before := _shown
	_shown = lerpf(_shown, _value, 1.0 - exp(-7.0 * delta))
	if absf(before - _shown) > 0.0005 or _value < WARNING:
		queue_redraw()


func _draw() -> void:
	var centre := size * 0.5
	var low := _value < WARNING
	var pulse := 0.5 + 0.5 * sin(_time * 5.0)
	var tone := WildTheme.DANGER.lerp(Color(1.0, 0.75, 0.6), pulse * 0.5) if low else colour
	draw_circle(centre, RADIUS + 3.0, Color(0.03, 0.04, 0.03, 0.62), true, -1.0, true)
	draw_arc(centre, RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.13), 4.0, true)
	if _shown > 0.004:
		draw_arc(centre, RADIUS, -PI * 0.5, -PI * 0.5 + TAU * _shown, 48, tone, 4.0, true)
	if icon != null:
		var side := 27.0 * (1.0 + (0.08 * pulse if low else 0.0))
		draw_texture_rect(icon, Rect2(centre - Vector2.ONE * side * 0.5, Vector2.ONE * side), false, Color(tone, 0.95))
