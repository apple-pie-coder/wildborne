class_name PlayerInput
extends RefCounted
## What the player wants to do right now, whatever device it comes from. Touch
## controls and automated tests fill in the same fields.
##
## Whoever cannot or does not want to hold a key down can press it once instead: for
## sprinting, for walking slowly, for working, aiming and blocking. Walking on by itself is for all.

## How long work waits for something new before it counts as finished.
const PATIENCE := 0.5

var move := Vector2.ZERO
var sprint: bool = false
var walk: bool = false
var jump: bool = false
var crouch_pressed: bool = false
## Down, for whoever flies.
var sinks: bool = false
var use_held: bool = false
var interact_held: bool = false
var guard_held: bool = false
var turn_pressed: bool = false
var take_down_pressed: bool = false
## Set by the player: there is more to do at the thing that is being worked on.
var has_work: bool = false
## Set by the player: a bow or a spear is in the hand. Pressing again lets go.
var holds_weapon: bool = false
## Set by the player: every press counts by itself, as with a rod or a mallet.
var is_tapping: bool = false
## Goes ahead without a key.
var walks_on: bool = false

## Actions that were pressed once and go on.
var _on: Dictionary[StringName, bool] = {}
var _idle: float = 0.0
var _pushed: bool = false


func read_devices(delta: float = 0.0) -> void:
	move = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	# Going ahead or back by hand ends it, but not the key that was still held.
	var pushes := absf(move.y) > 0.5
	if Input.is_action_just_pressed(&"keep_walking"):
		walks_on = not walks_on
	elif pushes and not _pushed:
		walks_on = false
	_pushed = pushes
	if walks_on:
		move = Vector2(move.x, -1.0).limit_length()
	var stands := move.length() < 0.1
	sprint = _held(&"sprint", Settings.read(&"switch_sprint"), stands)
	walk = _held(&"walk", Settings.read(&"switch_walk"), false)
	jump = Input.is_action_pressed(&"jump")
	sinks = Input.is_action_pressed(&"crouch")
	_idle = 0.0 if has_work else _idle + delta
	var is_done := not stands or _idle > PATIENCE
	# Only what takes longer goes on. A press while the hands finish something else is just a press.
	var once: bool = Settings.read(&"switch_work")
	interact_held = _held(&"interact", once and (has_work or _on.has(&"interact")), is_done)
	use_held = _held(&"use_item", once and (holds_weapon or (not is_tapping and (has_work or _on.has(&"use_item")))), is_done and not holds_weapon)
	guard_held = _held(&"guard", once, false)
	if Input.is_action_just_pressed(&"crouch"):
		crouch_pressed = true
	if Input.is_action_just_pressed(&"turn_part"):
		turn_pressed = true
	if Input.is_action_just_pressed(&"take_down"):
		take_down_pressed = true


func clear() -> void:
	move = Vector2.ZERO
	sprint = false
	walk = false
	jump = false
	sinks = false
	crouch_pressed = false
	use_held = false
	interact_held = false
	guard_held = false
	turn_pressed = false
	take_down_pressed = false
	walks_on = false
	_on.clear()


## Held down, or on since it was pressed until it is pressed again or `ends`.
func _held(action: StringName, as_switch: bool, ends: bool) -> bool:
	if not as_switch:
		_on.erase(action)
		return Input.is_action_pressed(action)
	if Input.is_action_just_pressed(action):
		_on[action] = not _on.get(action, false)
		_idle = 0.0
	elif ends and not Input.is_action_pressed(action):
		_on.erase(action)
	return _on.get(action, false)
