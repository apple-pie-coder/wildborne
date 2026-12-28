class_name PlayerMovement
extends Resource
## Movement numbers and rules of the player's body.

enum Mode { GROUND, AIR, SWIMMING }

@export var walk_speed: float = 1.7
@export var run_speed: float = 3.8
@export var sprint_speed: float = 6.2
@export var crouch_speed: float = 1.3
@export var swim_speed: float = 1.7
@export var acceleration: float = 7.5
@export var braking: float = 10.0
@export var air_acceleration: float = 2.5
@export var jump_velocity: float = 5.0
@export var gravity: float = 14.0
@export var swim_depth: float = 1.28
## How far the feet hang below the surface while swimming.
@export var float_depth: float = 1.42
@export var carry_limit_kg: float = 35.0
## Highest ledge that is climbed without a jump.
@export var step_height: float = 0.45


## Wading and heavy loads slow the player down.
func speed_factor(water_depth: float, carried_kg: float) -> float:
	var wading := lerpf(1.0, 0.45, clampf(water_depth / swim_depth, 0.0, 1.0))
	var overload := clampf((carried_kg - carry_limit_kg) / carry_limit_kg, 0.0, 1.0)
	return wading * lerpf(1.0, 0.35, overload)


func is_overloaded(carried_kg: float) -> bool:
	return carried_kg > carry_limit_kg
