class_name DangerMarks
extends Control
## Bows around the middle of the screen: where something is about to come from that is out of
## sight, and where a bite came from. White means it was stopped.

const RADIUS := 0.27
const WIDTH := 7.0
const HALF_ANGLE := 0.30
const SECONDS := 1.1
## What is this far to the side of the view can be seen well enough.
const IN_SIGHT := 0.6
const WARNS := Color("e9a23b")
const HURTS := Color("e2412e")
const HOLDS := Color("f4ecd8")

var _player: Player
## Each a direction in the world, a colour and the seconds left.
var _marks: Array[Dictionary] = []
var _was_drawn: bool = false


func setup(player: Player) -> void:
	_player = player
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	player.guard.met.connect(_on_met)


func _on_met(bite: Bite) -> void:
	var is_held := bite.answer == Bite.Answer.BLOCKED or bite.answer == Bite.Answer.TURNED
	# The direction, not the place: a boar shoves people away from where it hit them.
	_marks.append({"away": bite.from - _player.global_position, "colour": HOLDS if is_held else HURTS, "left": SECONDS})


func _process(delta: float) -> void:
	for mark in _marks:
		mark["left"] -= delta
	_marks = _marks.filter(func(mark: Dictionary) -> bool: return mark["left"] > 0.0)
	var has_any := not _marks.is_empty() or not warnings().is_empty()
	if has_any or _was_drawn:
		queue_redraw()
	_was_drawn = has_any


## Animals that are about to come and cannot be seen.
func warnings() -> Array[Animal]:
	if _player == null or _player.wildlife == null or _player.survival.is_dead:
		return []
	return _player.wildlife.attackers().filter(func(animal: Animal) -> bool:
		return animal.assault.is_at_it() and absf(_angle_to(animal.global_position)) > IN_SIGHT)


## Where the bows for bites are, in radians to the right of straight ahead.
func bitten_from() -> Array[float]:
	var angles: Array[float] = []
	for mark in _marks:
		angles.append(_turn_to(mark["away"]))
	return angles


func _angle_to(at: Vector3) -> float:
	return _turn_to(at - _player.global_position)


func _turn_to(away: Vector3) -> float:
	return angle_difference(atan2(-away.x, -away.z), _player.camera_rig.yaw)


func _draw() -> void:
	if _player == null:
		return
	for animal in warnings():
		_bow(_angle_to(animal.global_position), WARNS, 0.95)
	for mark in _marks:
		_bow(_turn_to(mark["away"]), mark["colour"], clampf(mark["left"] / SECONDS * 1.6, 0.0, 1.0))


## Straight ahead is the top.
func _bow(angle: float, colour: Color, strength: float) -> void:
	var middle := size * 0.5
	var radius := size.y * RADIUS
	var at := angle - PI * 0.5
	draw_arc(middle, radius, at - HALF_ANGLE - 0.02, at + HALF_ANGLE + 0.02, 28, Color(0.0, 0.0, 0.0, 0.45 * strength), WIDTH + 5.0, true)
	draw_arc(middle, radius, at - HALF_ANGLE, at + HALF_ANGLE, 28, Color(colour, strength), WIDTH, true)
