class_name PlayerDiver
extends RefCounted
## Swimming below the surface: down and up, and the breath that lasts for it.
##
## At the surface the feet hang well below the water. Below it the body lies flat, and its
## origin is right under the belly. `Player.shift_origin` changes from one to the other
## without anything on the screen moving.

signal dived(at: Vector3)
## `is_gasping` after a long time without air.
signal surfaced(at: Vector3, is_gasping: bool)
## Not much is left.
signal runs_low

## Seconds of air, without hurry.
const LASTS := 50.0
## Swimming fast uses it up quicker, lying still slower.
const HARD_FACTOR := 1.9
const STILL_FACTOR := 0.7
const BREATHES_IN := 3.5
const LOW := 0.28
const PACE := 1.45
const HARD_PACE := 2.2
const RISES := 1.25
## Lungs full of air drift up near the surface.
const DRIFT := 0.14
const TURNS := 5.0
## Between the feet of a swimmer at the surface and the belly of a diver.
const ORIGIN_SHIFT := 0.87
const BODY_HEIGHT := 0.62
## The belly of somebody whose head is out is this far down.
const FLOATS_AT := 0.55
## Water that has to be there to get under it, and how long one stays under at least.
const NEEDS_DEPTH := 1.55
const LEAST_SECONDS := 0.7

var is_under: bool = false
## Air that is left, 0 to 1.
var breath: float = 1.0
## How far the body looks up or down, in radians.
var pitch: float = 0.0
## Metres of water over the head.
var depth: float = 0.0

var _player: Player
var _seconds: float = 0.0
var _said_low: bool = false


func setup(player: Player) -> void:
	_player = player


## Whether there is enough water to go under here.
func can_dive() -> bool:
	return not is_under and _player.mode == PlayerMovement.Mode.SWIMMING and _player.ledge == null \
		and _player.world.water_depth_around(_player.global_position) >= NEEDS_DEPTH


func dive() -> bool:
	if not can_dive():
		return false
	is_under = true
	_seconds = 0.0
	_said_low = false
	_player.actions.cancel()
	_player.shift_origin(ORIGIN_SHIFT)
	_player.lie_flat(true)
	_player.velocity.y = -1.7
	pitch = -0.5
	dived.emit(_player.global_position)
	return true


## Out of the water, or no longer in it at all.
func stop() -> void:
	if not is_under:
		return
	is_under = false
	pitch = 0.0
	depth = 0.0
	_player.lie_flat(false)
	_player.shift_origin(-ORIGIN_SHIFT)


## Air comes back whenever the head is out of the water.
func breathe(delta: float) -> void:
	if not is_under:
		breath = minf(breath + delta / BREATHES_IN, 1.0)


func advance(delta: float) -> void:
	_seconds += delta
	var world := _player.world
	var at := _player.global_position
	var level := world.water_level_around(at)
	var input := _player.input
	var is_working := _player.actions.is_busy()
	var is_hard := input.sprint and input.move.length() > 0.3 and _player.survival.can_sprint()
	var wish := Vector3.ZERO
	if not is_working:
		var look := _player.camera_rig
		wish = Basis(Vector3.UP, look.yaw) * Basis(Vector3.RIGHT, look.pitch) * Vector3(0.0, 0.0, input.move.y) + Basis(Vector3.UP, look.yaw) * Vector3(input.move.x, 0.0, 0.0)
		wish = wish.limit_length() * (HARD_PACE if is_hard else PACE)
		wish.y += RISES * (float(input.jump) - float(input.sinks))
		wish *= Session.cheats.number(&"speed") * minf(_player.movement.speed_factor(0.0, _player.burden_kg()), 1.0)
	var is_moving := wish.length() > 0.15
	if not is_moving and not is_working:
		wish.y = DRIFT * smoothstep(5.0, 1.0, level - at.y)
	var stream := world.sampler.current(at.x, at.z)
	wish += Vector3(stream.x, 0.0, stream.y)
	_player.velocity = _player.velocity.lerp(wish, 1.0 - exp(-2.6 * delta))
	var flat := Vector2(_player.velocity.x - stream.x, _player.velocity.z - stream.y)
	if is_moving and flat.length() > 0.2:
		_player.turn_to(atan2(-flat.x, -flat.y), TURNS, delta)
	var wanted := atan2(_player.velocity.y, maxf(flat.length(), 0.35)) if is_moving else 0.0
	pitch = lerp_angle(pitch, clampf(wanted, -1.2, 1.2), 1.0 - exp(-3.5 * delta))
	_player.exertion = SurvivalState.Exertion.SPRINTING if is_hard else SurvivalState.Exertion.DIVING
	_use_air(delta, is_hard, is_moving)


## After the body was moved.
func look_for_air() -> void:
	var at := _player.global_position
	var level := _player.world.water_level_around(at)
	depth = maxf(level - at.y - FLOATS_AT, 0.0)
	var is_covered := _player.world.ice.thickness_at(at.x, at.z) >= Ice.SKIN
	if is_covered:
		# The ice has a body only near the player and is thin: nobody slips through it.
		_player.global_position.y = minf(at.y, level - BODY_HEIGHT - 0.12)
		return
	if at.y >= level - FLOATS_AT:
		if _seconds < LEAST_SECONDS or _player.input.sinks:
			_player.global_position.y = level - FLOATS_AT
			_player.velocity.y = minf(_player.velocity.y, 0.0)
			return
		surface()
	elif _player.world.water_depth_around(at) < _player.movement.swim_depth - 0.1 and _seconds > LEAST_SECONDS:
		# So shallow that one stands up.
		surface()


func surface() -> void:
	var is_gasping := breath < LOW * 1.6
	stop()
	_player.velocity.y = 0.0
	surfaced.emit(_player.global_position, is_gasping)


func _use_air(delta: float, is_hard: bool, is_moving: bool) -> void:
	var survival := _player.survival
	if survival.rules.has_endless_breath:
		breath = 1.0
		return
	breath = maxf(breath - delta / LASTS * (HARD_FACTOR if is_hard else (1.0 if is_moving else STILL_FACTOR)), 0.0)
	if breath < LOW and not _said_low:
		_said_low = true
		runs_low.emit()
	if breath <= 0.0:
		survival.damage(survival.rules.drowning_damage_per_second * delta, "You drowned")
