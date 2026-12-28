class_name AimMark
extends Control
## The crosshair while aiming: four short strokes that close in as the bow is drawn.

const WIDE := 26.0
const NARROW := 7.0
const STROKE := 9.0

var tightness: float = 0.0:
	set(value):
		if not is_equal_approx(value, tightness):
			tightness = value
			queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _draw() -> void:
	var gap := lerpf(WIDE, NARROW, smoothstep(0.0, 1.0, tightness))
	var color := WildTheme.TEXT if tightness < 1.0 else WildTheme.EMBER.lightened(0.25)
	for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(way * (gap - 1.0), way * (gap + STROKE + 1.0), Color(0, 0, 0, 0.45), 4.5)
		draw_line(way * gap, way * (gap + STROKE), color, 2.0, true)
	draw_circle(Vector2.ZERO, 3.2, Color(0, 0, 0, 0.45))
	draw_circle(Vector2.ZERO, 1.7, color)
