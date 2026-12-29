class_name GuidePin
extends Control
## Points at the next thing the guide asks for: over it while it is in view, at the edge of
## the screen while it is not.

const NEAR := 3.0
const EDGE := 70.0

var _guide: Guide
var _player: Player
## The guide's card. Nothing is written behind it.
var _card: Control


func setup(guide: Guide, player: Player, card: Control) -> void:
	_guide = guide
	_card = card
	_player = player
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if _guide == null or not _guide.is_wanted() or _guide.target == null:
		return
	var at: Vector3 = _guide.target + Vector3.UP * 0.55
	var gap := _player.global_position.distance_to(_guide.target)
	if gap < NEAR:
		return
	var camera := _player.camera_rig.camera
	var ember := Color(WildTheme.EMBER, 0.95)
	var middle := size * 0.5
	var spot := camera.unproject_position(at) if not camera.is_position_behind(at) else Vector2.INF
	var room := Rect2(Vector2.ZERO, size).grow(-EDGE)
	var text := "%s  %d m" % [_guide.target_name, roundi(gap)]
	var card := Rect2(_card.position, _card.size).grow_individual(_wide(text) * 0.5 + 6.0, 6.0, _wide(text) * 0.5 + 6.0, 34.0) if _card.visible else Rect2()
	if spot != Vector2.INF and room.has_point(spot) and not card.has_point(spot):
		var bob := sin(Time.get_ticks_msec() * 0.004) * 3.0
		var tip := spot + Vector2(0.0, -8.0 + bob)
		var arrow := PackedVector2Array([tip, tip + Vector2(-9, -13), tip + Vector2(9, -13)])
		draw_colored_polygon(PackedVector2Array([tip + Vector2(0, 3), tip + Vector2(-12, -15), tip + Vector2(12, -15)]), Color(0, 0, 0, 0.45))
		draw_colored_polygon(arrow, ember)
		_write(tip + Vector2(0, -22), text)
		return
	# Which way to turn. Above or below does not matter, so only left and right are told.
	var away := camera.global_transform.affine_inverse() * at
	var side := 1.0 if away.x > 0.0 else -1.0
	var end := Vector2(middle.x + side * (middle.x - EDGE * 0.6), middle.y)
	if side < 0.0 and _card.visible and Rect2(_card.position, _card.size).grow(30.0).has_point(end):
		end.x = _card.position.x + _card.size.x + 24.0
	draw_colored_polygon(PackedVector2Array([end + Vector2(side * 4, 0), end + Vector2(-side * 14, -13), end + Vector2(-side * 14, 13)]), Color(0, 0, 0, 0.45))
	draw_colored_polygon(PackedVector2Array([end, end + Vector2(-side * 12, -9), end + Vector2(-side * 12, 9)]), ember)
	_write(end + Vector2(-side * 14, -20), text, -side)


static func _wide(text: String) -> float:
	return WildTheme.BOLD_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, WildTheme.scaled(18)).x


## `lean` moves the text to the right (1) or to the left (-1) of the point.
func _write(at: Vector2, text: String, lean: float = 0.0) -> void:
	var font := WildTheme.BOLD_FONT
	var wide := _wide(text)
	var from := at + Vector2(-wide * 0.5 + lean * wide * 0.5, 0.0)
	draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, WildTheme.scaled(18), 6, Color(0, 0, 0, 0.6))
	draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, WildTheme.scaled(18), WildTheme.TEXT)
