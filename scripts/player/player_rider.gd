class_name PlayerRider
extends RefCounted
## Sitting on a horse. It has legs and a mind of its own: the player only says where to and how
## fast, and it goes round trees by itself and stops before cliffs, walls and deep water.

signal mounted(animal: Animal)
signal dismounted(animal: Animal)
## It is out of breath and only trots for a while.
signal is_blown

## Times its own walk and trot.
const WALKS := 1.2
const TROTS := 1.15
const GALLOPS := 0.95
## Seconds it takes to swing oneself up, and how high above the saddle that leads.
const MOUNTS := 0.65
const SWING := 0.28
## Hips over the soles of the feet, as the body is drawn.
const HIPS := 0.93
## Share of its breath that has to be back before it gallops again.
const CATCHES_BREATH := 0.35
const BREATHES := 0.55
const VIEW_BACK := 1.5
## For thin ice.
const HORSE_KG := 380.0

var animal: Animal
## What is left for a gallop, 0 to 1.
var breath: float = 1.0
## How far up one is, 0 on the ground and 1 in the saddle.
var up: float = 0.0

var _player: Player
var _from := Vector3.ZERO
var _was_blown: bool = false
var _reins := Reins.new()


func setup(player: Player) -> void:
	_player = player
	player.add_child(_reins)
	player.animator.posed.connect(_draw_reins)


func is_riding() -> bool:
	return animal != null and is_instance_valid(animal) and not animal.is_dead()


func speed() -> float:
	return animal.speed() if is_riding() else 0.0


## Why nobody can sit on it now, or nothing.
func problem(which: Animal) -> String:
	if which.kept == null or not which.kept.is_own:
		return "it does not trust you enough"
	if not which.is_grown():
		return "it is still too young"
	if not which.kept.has_halter:
		return "it needs a halter first"
	if which.kept.needs_care():
		return "it is too weak. Feed and water it first"
	return ""


func mount(which: Animal) -> bool:
	if is_riding() or not problem(which).is_empty():
		return false
	animal = which
	animal.is_ridden = true
	animal.rein = Vector2.ZERO
	animal.pace = 0.0
	up = 0.0
	breath = 1.0
	_from = _player.global_position
	_player.velocity = Vector3.ZERO
	# The horse moves with every frame that is drawn, and the body has to move with it.
	_player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	animal.view.wear(&"reins", false)
	mounted.emit(animal)
	return true


## Slides down beside it. Without `on_foot` only the reins are let go.
func stop(on_foot: bool = true) -> void:
	if animal == null:
		return
	var left := animal
	animal = null
	_player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	if is_instance_valid(left):
		left.is_ridden = false
		left.rein = Vector2.ZERO
		left.pace = 0.0
		left.view.wear(&"reins", left.kept != null and left.kept.has_halter)
		if left.kept != null:
			left.kept.home = left.global_position
		if on_foot:
			_player.global_position = _place_beside(left)
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	dismounted.emit(left if is_instance_valid(left) else null)


## Reads what the player wants. The horse does it with its next step.
func advance(delta: float) -> void:
	var move := _player.input.move
	var is_hard := _player.input.sprint and not _was_blown and breath > 0.0
	if move.length() < 0.15 or up < 0.8:
		animal.pace = 0.0
		animal.rein = Vector2.ZERO
		is_hard = false
	else:
		var way := Basis(Vector3.UP, _player.camera_rig.yaw) * Vector3(move.x, 0.0, move.y)
		animal.rein = Vector2(way.x, way.z).normalized()
		var kind := animal.kind
		if is_hard:
			animal.pace = kind.run_speed * GALLOPS
		elif _player.input.walk or move.length() < 0.55:
			animal.pace = kind.walk_speed * WALKS
		else:
			animal.pace = kind.trot_speed * TROTS
		animal.pace *= Session.cheats.number(&"speed")
	breath = clampf(breath + (-delta if is_hard else delta * BREATHES) / animal.kind.stamina, 0.0, 1.0)
	if breath <= 0.0 and not _was_blown:
		_was_blown = true
		is_blown.emit()
	elif breath > CATCHES_BREATH:
		_was_blown = false
	_player.exertion = SurvivalState.Exertion.WALKING if animal.speed() > animal.kind.trot_speed else SurvivalState.Exertion.RESTING


func _draw_reins() -> void:
	_reins.visible = is_riding() and up >= 1.0
	if _reins.visible:
		_reins.between(animal.rein_rings(), _player.animator.fists(), Basis(Vector3.UP, animal.yaw()) * Vector3.LEFT)


## Puts the body into the saddle. Call after the horse has moved.
func sit(delta: float) -> void:
	if animal == null:
		return
	if not is_riding():
		stop()
		return
	up = move_toward(up, 1.0, delta / MOUNTS)
	var seat := animal.seat_place() - Vector3.UP * HIPS
	if up < 1.0:
		seat = _from.lerp(seat, smoothstep(0.0, 1.0, up)) + Vector3.UP * sin(PI * up) * SWING
	_player.global_position = seat
	_player.velocity = animal.velocity
	_player.face_along(animal.yaw())
	_player.animator.rotation.y = lerp_angle(_player.animator.rotation.y, animal.yaw(), 1.0 if up >= 1.0 else up)


## Left, right, or behind, wherever there is room.
func _place_beside(left: Animal) -> Vector3:
	var at := left.global_position
	var side := left.ahead().cross(Vector3.UP)
	var out := left.kind.radius_m + 0.5
	var ways: Array[Vector3] = [-side * out, side * out, -left.ahead() * (left.kind.length_m * 0.5 + 0.4)]
	var space := _player.get_world_3d().direct_space_state
	for way in ways:
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.1, at + Vector3.UP * 1.1 + way * 1.35, GameLayers.SOLID)
		if space.intersect_ray(ray).is_empty() and _player.world.water_depth(at.x + way.x, at.z + way.z) < 1.2:
			return _on_ground(at + way)
	return _on_ground(at)


func _on_ground(spot: Vector3) -> Vector3:
	return Vector3(spot.x, _player.actions.buildings.ground_at(spot + Vector3.UP * 0.4) + 0.04, spot.z)
