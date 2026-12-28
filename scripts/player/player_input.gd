class_name PlayerInput
extends RefCounted
## What the player wants to do right now, whatever device it comes from. Touch
## controls and automated tests fill in the same fields.

var move := Vector2.ZERO
var sprint: bool = false
var walk: bool = false
var jump: bool = false
var crouch_pressed: bool = false
var use_held: bool = false
var interact_held: bool = false
var turn_pressed: bool = false
var take_down_pressed: bool = false


func read_devices() -> void:
	move = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	sprint = Input.is_action_pressed(&"sprint")
	walk = Input.is_action_pressed(&"walk")
	jump = Input.is_action_pressed(&"jump")
	use_held = Input.is_action_pressed(&"use_item")
	interact_held = Input.is_action_pressed(&"interact")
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
	crouch_pressed = false
	use_held = false
	interact_held = false
	turn_pressed = false
	take_down_pressed = false
