class_name CompassBar
extends Control
## A strip at the top of the view with the directions and the player's marks on it.

const WIDTH := 480.0
const HEIGHT := 40.0
## Half of what the strip shows, in radians.
const HALF_VIEW := 1.15
const NAMES: PackedStringArray = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
const LONG_NAMES: PackedStringArray = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
## Other marks than the followed one show up to here.
const NEARBY := 900.0
const MOST_SHOWN := 8

var _player: Player
var _markers: MapMarkers


func setup(player: Player, markers: MapMarkers) -> void:
	_player = player
	_markers = markers
	custom_minimum_size = Vector2(WIDTH, HEIGHT + 28.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Clockwise from north, 0 to TAU. East is +x and south +z, as on the map.
static func heading_to(away: Vector2) -> float:
	return fposmod(atan2(away.x, -away.y), TAU)


static func direction_name(heading: float) -> String:
	return LONG_NAMES[posmod(roundi(heading / TAU * 8.0), 8)]


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if _player == null:
		return
	var facing := -_player.camera_rig.yaw
	var middle := size.x * 0.5
	var line := 25.0
	for step in 24:
		var angle := step * TAU / 24.0
		var off := wrapf(angle - facing, -PI, PI)
		if absf(off) > HALF_VIEW:
			continue
		var x := middle + off / HALF_VIEW * WIDTH * 0.5
		var alpha := _fade(off)
		if step % 3 == 0:
			var title := NAMES[step / 3]
			var points := 23 if step % 6 == 0 else 17
			var font := WildTheme.HEADING_FONT
			var wide := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
			_text(font, Vector2(x - wide * 0.5, line - 2.0), title, points, Color(WildTheme.EMBER if step == 0 else WildTheme.TEXT, alpha))
		else:
			draw_line(Vector2(x, line - 11.0), Vector2(x, line - 3.0), Color(0, 0, 0, 0.5 * alpha), 4.0)
			draw_line(Vector2(x, line - 11.0), Vector2(x, line - 3.0), Color(WildTheme.TEXT, 0.75 * alpha), 1.6)
	# Below the letters, so that a mark never hides a direction.
	for i in 24:
		var from := -HALF_VIEW + i * HALF_VIEW / 12.0
		draw_line(Vector2(middle + from / HALF_VIEW * WIDTH * 0.5, line + 4.0), Vector2(middle + (from + HALF_VIEW / 12.0) / HALF_VIEW * WIDTH * 0.5, line + 4.0), Color(WildTheme.TEXT, 0.35 * _fade(from + HALF_VIEW / 24.0)), 1.0)
	draw_colored_polygon(PackedVector2Array([Vector2(middle - 5, 0), Vector2(middle + 5, 0), Vector2(middle, 6)]), WildTheme.TEXT)
	_draw_marks(facing, middle, line + 5.0)


func _draw_marks(facing: float, middle: float, line: float) -> void:
	var here := Vector2(_player.global_position.x, _player.global_position.z)
	var shown: Array[MapMarker] = _markers.all.filter(func(marker: MapMarker) -> bool: return marker != _markers.followed and marker.at.distance_to(here) < NEARBY and marker.at.distance_to(here) > 6.0)
	shown.sort_custom(func(a: MapMarker, b: MapMarker) -> bool: return a.at.distance_squared_to(here) < b.at.distance_squared_to(here))
	shown = shown.slice(0, MOST_SHOWN)
	shown.reverse()
	for marker in shown:
		var off := wrapf(heading_to(marker.at - here) - facing, -PI, PI)
		if absf(off) < HALF_VIEW:
			MapView.draw_badge(self, marker, Vector2(middle + off / HALF_VIEW * WIDTH * 0.5, line), 8.0, _fade(off) * lerpf(0.9, 0.55, marker.at.distance_to(here) / NEARBY))
	var followed := _markers.followed
	if followed == null:
		return
	var turn := wrapf(heading_to(followed.at - here) - facing, -PI, PI)
	var x := middle + clampf(turn / HALF_VIEW, -0.93, 0.93) * WIDTH * 0.5
	MapView.draw_badge(self, followed, Vector2(x, line), 12.0)
	if absf(turn) > HALF_VIEW * 0.93:
		# It lies outside of the strip: turn this way.
		var way := signf(turn)
		draw_colored_polygon(PackedVector2Array([Vector2(x + way * 24.0, line), Vector2(x + way * 16.0, line - 6.0), Vector2(x + way * 16.0, line + 6.0)]), WildTheme.TEXT)
	var text := "%s  %s" % [followed.title, MapPanel.distance_text(followed.at.distance_to(here))]
	var wide := WildTheme.BOLD_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, WildTheme.scaled(18)).x
	_text(WildTheme.BOLD_FONT, Vector2(clampf(x - wide * 0.5, 0.0, size.x - wide), line + 33.0), text, WildTheme.scaled(18), WildTheme.TEXT)


func _text(font: Font, at: Vector2, text: String, points: int, colour: Color) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, 6, Color(0, 0, 0, 0.55 * colour.a))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, colour)


func _fade(off: float) -> float:
	return 1.0 - smoothstep(0.62, 1.0, absf(off) / HALF_VIEW)
