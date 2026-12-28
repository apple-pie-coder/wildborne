class_name WayPin
extends Control
## Floats over the followed mark in the world, so that the last steps are easy to find.

const NEAR := 14.0

var _player: Player
var _markers: MapMarkers


func setup(player: Player, markers: MapMarkers) -> void:
	_player = player
	_markers = markers
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if _player == null or _markers.followed == null:
		return
	var marker := _markers.followed
	var camera := _player.camera_rig.camera
	var at := Vector3(marker.at.x, _player.world.surface_height_at(marker.at.x, marker.at.y) + 2.6, marker.at.y)
	if camera.is_position_behind(at):
		return
	var spot := camera.unproject_position(at)
	if not Rect2(Vector2.ZERO, size).grow(-30.0).has_point(spot):
		return
	var alpha := 0.9 * smoothstep(NEAR * 0.3, NEAR, at.distance_to(_player.global_position))
	draw_line(spot + Vector2(0, 15), spot + Vector2(0, 34), Color(0, 0, 0, 0.4 * alpha), 4.0)
	draw_line(spot + Vector2(0, 15), spot + Vector2(0, 34), Color(0.97, 0.93, 0.82, alpha), 1.8)
	MapView.draw_badge(self, marker, spot, 14.0, alpha)
