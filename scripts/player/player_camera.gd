class_name PlayerCamera
extends Node3D
## Follows the player over the shoulder and keeps clear of trees and ground.

const PITCH_LIMIT := deg_to_rad(72.0)
const PROBE_RADIUS := 0.22
const PAD_SPEED := 2.6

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

var _player: Player
## 0 follows, 1 looks over the shoulder along an arrow.
var _aim: float = 0.0
var _reach: float = 3.6
var _height: float = 1.55
var _probe := SphereShape3D.new()


func setup(player: Player) -> void:
	_player = player
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_probe.radius = PROBE_RADIUS
	_follow(1000.0)


func look(motion: Vector2) -> void:
	yaw = wrapf(yaw - motion.x * sensitivity, -PI, PI)
	pitch = clampf(pitch - motion.y * sensitivity * (-1.0 if invert_y else 1.0), -PITCH_LIMIT, PITCH_LIMIT)


func forward() -> Vector3:
	return -(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)).z


func _process(delta: float) -> void:
	if _player == null:
		return
	if _player.reads_devices:
		look(Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down") * PAD_SPEED * delta)
	_follow(delta)


func _follow(delta: float) -> void:
	var swimming := _player.mode == PlayerMovement.Mode.SWIMMING
	var wanted_height := 1.5 if swimming else (1.08 if _player.is_crouching else 1.55)
	_height = lerpf(_height, wanted_height, 1.0 - exp(-9.0 * delta))
	_aim = lerpf(_aim, 1.0 if _player.weapons.is_aiming() else 0.0, 1.0 - exp(-8.0 * delta))
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var pivot := _player.get_global_transform_interpolated().origin + Vector3.UP * _height
	var side := pivot + turn.x * lerpf(shoulder, 0.62, _aim)
	var free := _clear_distance(pivot, side)
	if free < 1.0:
		side = pivot.lerp(side, free)
	var far := lerpf(distance, 2.6 if is_calm else 1.9, _aim)
	var wanted := far * _clear_distance(side, side + turn.z * far)
	# Pull in at once, ease back out.
	_reach = minf(wanted, _reach) if wanted < _reach else lerpf(_reach, wanted, 1.0 - exp(-5.0 * delta))
	var at := side + turn.z * _reach
	at.y = maxf(at.y, maxf(_player.world.ground_under(at) + 0.25, _player.world.water_level_around(at) + 0.18))
	camera.global_transform = Transform3D(turn, at)
	var rushing := _player.exertion == SurvivalState.Exertion.SPRINTING
	camera.fov = lerpf(camera.fov, base_fov + (0.0 if is_calm else (6.0 if rushing else 0.0) - 14.0 * _aim), 1.0 - exp(-6.0 * delta))
	_player.animator.visible = _reach > 0.75


func _clear_distance(from: Vector3, to: Vector3) -> float:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _probe
	query.transform = Transform3D(Basis.IDENTITY, from)
	query.motion = to - from
	query.collision_mask = GameLayers.SOLID
	return _player.get_world_3d().direct_space_state.cast_motion(query)[0]
