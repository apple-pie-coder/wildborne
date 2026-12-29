class_name PlayerSailor
extends RefCounted
## Paddling a raft. Whoever has the paddle in their hands moves the raft and not their legs:
## ahead, back and turning, until they put it away again.

signal took_paddle(raft: Raft)
signal put_paddle_away(raft: Raft)
## The blade goes into the water.
signal dipped(at: Vector3)
signal bumped(at: Vector3)

const TOOL := &"paddle"
## Metres per second, by hand and with all one's strength.
const PACE := 2.6
const HARD_PACE := 3.9
const BACK_PACE := 1.2
## Radians per second.
const TURN_PACE := 0.62
## How quickly it gets going, slows down in the water, and turns.
const GAINS := 0.75
const SLOWS := 0.55
const TURNS_IN := 1.9
## Seconds for one stroke, and when in it the blade goes in.
const STROKE := 1.7
const HARD_STROKE := 1.15
const DIPS_AT := 0.02
const BUMP_FROM := 0.9
## The view steps back so that the whole raft can be seen.
const VIEW_BACK := 2.4

var raft: Raft
## Metres per second ahead and radians per second to the left.
var speed: float = 0.0
var spin: float = 0.0
## Where in a stroke the hands are, 0 to 1, and how much of one is made at all.
var stroke: float = 0.0
var effort: float = 0.0

var _player: Player
var _bump_wait: float = 0.0
var _is_touching: bool = false


func setup(player: Player) -> void:
	_player = player


func is_steering() -> bool:
	return raft != null and is_instance_valid(raft)


## Why nobody can paddle now, or nothing.
func problem() -> String:
	return "" if _player.inventory.count_of(TOOL) > 0 else "you need a paddle"


func take_paddle(which: Raft) -> bool:
	if is_steering() or not problem().is_empty():
		return false
	raft = which
	speed = 0.0
	spin = 0.0
	effort = 0.0
	stroke = 0.0
	raft.is_steered = true
	raft.tie_to(Vector3.INF)
	_player.velocity = Vector3.ZERO
	_stand()
	_player.reset_physics_interpolation()
	took_paddle.emit(raft)
	return true


## Stands up on the deck again. The raft stays where it is.
func stop() -> void:
	if raft == null:
		return
	var left := raft
	raft = null
	speed = 0.0
	spin = 0.0
	effort = 0.0
	if is_instance_valid(left):
		left.is_steered = false
		put_paddle_away.emit(left)


## One step of the raft and of whoever stands on it.
func advance(delta: float) -> void:
	var move := _player.input.move
	var ahead := clampf(-move.y, -1.0, 1.0)
	var turn := clampf(-move.x, -1.0, 1.0)
	var is_hard := _player.input.sprint and ahead > 0.3 and not _player.survival.is_exhausted and _player.survival.stamina > 0.0
	var pace := (HARD_PACE if is_hard else PACE) * Session.cheats.number(&"speed")
	speed = next_speed(speed, ahead * (pace if ahead > 0.0 else BACK_PACE), delta)
	spin = lerpf(spin, turn * TURN_PACE, 1.0 - exp(-TURNS_IN * delta))
	var is_working := move.length() > 0.1
	_player.exertion = SurvivalState.Exertion.SPRINTING if is_hard else (SurvivalState.Exertion.WALKING if is_working else SurvivalState.Exertion.RESTING)
	var way := -raft.global_basis.z * speed
	# Rivers carry it along while nobody holds it back with the anchor.
	var stream := _player.world.sampler.current(raft.global_position.x, raft.global_position.z)
	way += Vector3(stream.x, 0.0, stream.y)
	var before := raft.rotation.y
	var share := raft.glide(way * delta, spin * delta)
	var is_held_up := share < 0.99 and way.length() > 0.05
	if is_held_up:
		if absf(speed) > BUMP_FROM and not _is_touching and _bump_wait <= 0.0:
			_bump_wait = 1.5
			bumped.emit(raft.global_position - raft.global_basis.z * signf(speed) * Raft.SIZE.y * 0.5)
		speed *= lerpf(1.0, share, minf(delta * 6.0, 1.0))
	_is_touching = is_held_up
	_bump_wait -= delta
	# The view turns with the raft, as if one looked past its bow.
	_player.camera_rig.yaw = wrapf(_player.camera_rig.yaw + angle_difference(before, raft.rotation.y), -PI, PI)
	_paddle(delta, ahead, is_working, is_hard)
	_stand()


## Water slows a raft down by itself, and it takes a while to get it going.
static func next_speed(now: float, wanted: float, delta: float) -> float:
	var gains := absf(wanted) > absf(now) or signf(wanted) != signf(now)
	return lerpf(now, wanted, 1.0 - exp(-(GAINS if gains and wanted != 0.0 else SLOWS) * delta))


func _paddle(delta: float, ahead: float, is_working: bool, is_hard: bool) -> void:
	effort = move_toward(effort, 1.0 if is_working else 0.0, delta * 2.5)
	if effort <= 0.0:
		stroke = 0.0
		return
	var before := stroke
	var way := -1.0 if ahead < -0.1 else 1.0
	stroke = fposmod(stroke + way * delta / (HARD_STROKE if is_hard else STROKE), 1.0)
	if is_working and ((way > 0.0 and stroke < before) or (way < 0.0 and before >= 0.5 and stroke < 0.5)):
		dipped.emit(raft.to_global(Vector3(-Raft.SIZE.x * 0.5 - 0.25, 0.0, Raft.PLACE.z - 0.6 * way)))


func _stand() -> void:
	_player.global_position = raft.to_global(Raft.PLACE)
	_player.velocity = -raft.global_basis.z * speed
	_player.face_along(raft.rotation.y)
