class_name PlayerCamera
extends Node3D
## Follows the player over the shoulder and keeps clear of trees and ground. In a house,
## where there is no room for that, it goes to the player's own eyes.

const PITCH_LIMIT := deg_to_rad(72.0)
const PROBE_RADIUS := 0.22
const PAD_SPEED := 2.6
## Seconds from the shoulder to the eyes and back.
const GOES_IN := 0.45
const GOES_OUT := 0.6
## A room counts with this much roof and walls. Three walls are enough.
const LEAST_ROOF := 0.5
const LEAST_WALLS := 0.5
## One has to be this far outside before the view goes back, so that it does not flicker on a doorstep.
const DOORSTEP := 0.4
## The neck of somebody who stands still, over the point that the view turns around, and
## the eyes from there. They come forward when one looks down.
const NECK := Vector3(0.0, -0.06, 0.0)
const EYES := Vector3(0.0, 0.16, -0.13)
const EYES_PACE := 14.0
## How much of the sway of walking the view takes on, and of leaning over some work.
const SWAY := 0.35
const SWAY_AT_WORK := 0.8
const EYE_RADIUS := 0.09
const OWN_NEAR := 0.05
const USUAL_NEAR := 0.08
## Over the belly of a diver, and how far below the surface the lens stays then.
const DIVER_CLEAR := 1.15
const DIVING_HEIGHT := 0.55
const UNDER_LENS := 0.22

@export var camera: Camera3D
@export var distance: float = 3.6
@export var shoulder: float = 0.42

var yaw: float = 0.0
var pitch: float = -0.14
var sensitivity: float = 1.0
var invert_y: bool = false
var base_fov: float = 65.0
## The view neither widens nor closes in, against motion sickness.
var is_calm: bool = false
## Whether the view goes to the player's eyes in houses.
var goes_inside: bool = true

var _player: Player
## 0 follows, 1 looks over the shoulder along an arrow.
var _aim: float = 0.0
var _reach: float = 3.6
## Farther away on a raft, which is large.
var _back: float = 0.0
var _height: float = 1.55
var _probe := SphereShape3D.new()
var _eye_probe := SphereShape3D.new()
## 0 behind the player, 1 in their eyes.
var _inside: float = 0.0
var _eye := Vector3.UP * 1.65
var _is_home: bool = false
var _last_home := Vector3.INF


func setup(player: Player) -> void:
	_player = player
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_probe.radius = PROBE_RADIUS
	_eye_probe.radius = EYE_RADIUS
	_follow(1000.0)


func look(motion: Vector2) -> void:
	yaw = wrapf(yaw - motion.x * sensitivity, -PI, PI)
	pitch = clampf(pitch - motion.y * sensitivity * (-1.0 if invert_y else 1.0), -PITCH_LIMIT, PITCH_LIMIT)


## The height goes with the point it is measured from, see Player.shift_origin.
func shift_height(up: float) -> void:
	_height += up


func forward() -> Vector3:
	return -(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)).z


## Whether the player is looked through rather than at.
func is_own_view() -> bool:
	return _inside > 0.5


func _process(delta: float) -> void:
	if _player == null:
		return
	if _player.reads_devices:
		look(Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down") * PAD_SPEED * delta)
	_follow(delta)


func _follow(delta: float) -> void:
	var swimming := _player.mode == PlayerMovement.Mode.SWIMMING
	var wanted_height := 1.5 if swimming else (1.08 if _player.is_crouching else 1.55)
	if _player.diver.is_under:
		wanted_height = DIVING_HEIGHT
	_height = lerpf(_height, wanted_height, 1.0 - exp(-9.0 * delta))
	_aim = lerpf(_aim, 1.0 if _player.weapons.is_aiming() else 0.0, 1.0 - exp(-8.0 * delta))
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var pivot := _player.get_global_transform_interpolated().origin + Vector3.UP * _height
	var side := pivot + turn.x * lerpf(shoulder, 0.62, _aim)
	var free := _clear_distance(pivot, side)
	if free < 1.0:
		side = pivot.lerp(side, free)
	_back = lerpf(_back, PlayerSailor.VIEW_BACK if _player.sailor.is_steering() else (PlayerRider.VIEW_BACK if _player.rider.is_riding() else 0.0), 1.0 - exp(-2.5 * delta))
	var far := lerpf(distance + _back, 2.6 if is_calm else 1.9, _aim)
	var wanted := far * _clear_distance(side, side + turn.z * far)
	# Pull in at once, ease back out.
	_reach = minf(wanted, _reach) if wanted < _reach else lerpf(_reach, wanted, 1.0 - exp(-5.0 * delta))
	var at := side + turn.z * _reach
	var level := _player.world.water_level_around(at)
	at.y = maxf(at.y, _player.world.ground_under(at) + 0.25)
	# Never half in the water: the lens is either above it or well below.
	if not _player.diver.is_under:
		at.y = maxf(at.y, level + 0.18)
	elif at.y > level - UNDER_LENS:
		at.y = level - UNDER_LENS
	_is_home = _has_house_around()
	_inside = move_toward(_inside, 1.0 if _is_home else 0.0, delta / (GOES_IN if _is_home else GOES_OUT))
	var eyes := _own_eyes(delta)
	if _inside > 0.0:
		at = at.lerp(eyes, smoothstep(0.0, 1.0, _inside))
	camera.near = OWN_NEAR if _inside > 0.0 else USUAL_NEAR
	camera.global_transform = Transform3D(turn, at)
	var rushing := _player.exertion == SurvivalState.Exertion.SPRINTING
	camera.fov = lerpf(camera.fov, base_fov + (0.0 if is_calm else (6.0 if rushing else 0.0) - 14.0 * _aim), 1.0 - exp(-6.0 * delta))
	# On its way the view passes through the head.
	_player.animator.leave_out_head(_inside > 0.93)
	_player.animator.visible = _inside > 0.93 or at.distance_to(eyes) > 0.62
	if _player.diver.is_under:
		# Lying flat, a diver is long: from below, the legs would fill the view.
		var ahead := Vector3(-sin(_player.facing()), 0.0, -cos(_player.facing()))
		var body := _player.global_position + Vector3.UP * 0.2
		_player.animator.visible = at.distance_to(Geometry3D.get_closest_point_to_segment(at, body - ahead * 1.0, body + ahead * 0.8)) > DIVER_CLEAR


## Walls and a roof all around, and nothing that is better seen from outside.
func _has_house_around() -> bool:
	if not goes_inside or _player.is_asleep or _player.animator.is_rising() or _player.survival.is_dead or _player.mode == PlayerMovement.Mode.SWIMMING:
		return false
	var here := _player.global_position
	var room := _player.actions.buildings.room_at(here)
	if not room.cells.is_empty() and room.cover >= LEAST_ROOF and room.closed >= LEAST_WALLS:
		_last_home = here
		return true
	return _is_home and here.distance_to(_last_home) < DOORSTEP


## Where the eyes are, with a little of what the body does.
func _own_eyes(delta: float) -> Vector3:
	var origin := _player.get_global_transform_interpolated().origin
	var ahead := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	var steady := Vector3.UP * (_height - (0.1 if _player.is_crouching else 0.0)) + NECK + Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * EYES
	var sway := 0.0
	if _player.actions.is_busy():
		sway = SWAY_AT_WORK
	elif not is_calm:
		sway = SWAY
	_eye = _eye.lerp(steady.lerp(_player.animator.eyes() + ahead * 0.03, sway), 1.0 - exp(-EYES_PACE * delta))
	# Nobody puts their eyes into a wall or a chest.
	var from := origin + Vector3.UP * _eye.y
	return from.lerp(origin + _eye, _clear_distance(from, origin + _eye, _eye_probe))


func _clear_distance(from: Vector3, to: Vector3, probe: SphereShape3D = _probe) -> float:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.transform = Transform3D(Basis.IDENTITY, from)
	query.motion = to - from
	query.collision_mask = GameLayers.SOLID
	return _player.get_world_3d().direct_space_state.cast_motion(query)[0]
