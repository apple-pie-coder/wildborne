class_name CentreDot
extends Control
## Something steady to look at while everything else moves, against motion sickness.


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_circle(Vector2.ZERO, 5.0, Color(0, 0, 0, 0.45), true, -1.0, true)
	draw_circle(Vector2.ZERO, 3.0, Color(1, 1, 1, 0.9), true, -1.0, true)
