class_name DoorLeaf
extends Node3D
## One door on its hinge. It waits for the hand, swings open and settles, or falls shut
## against its frame. While it opens nobody is stopped by it.

## The hand gets to the handle before anything moves.
const REACH_SECONDS := 0.22
const OPEN_SECONDS := 0.85
## The bang in the sound of closing comes after this time.
const SHUT_SECONDS := 0.42
const ANGLE := deg_to_rad(104.0)
## The bar: how long it takes to move, where it lies behind the door, and how far it goes
## behind the frame.
const BAR_SECONDS := 0.24
const BAR_REST := Vector3(0.05, 1.24, -0.096)
const BAR_THROW := 0.22
## The loops of cord on both sides, from the hinge.
const HANDLE := Vector3(0.88, 1.02, 0.07)

var placed: PlacedPart
## Seconds until somebody who comes to it is there. Counts once.
var waits: float = 0.0

var _leaf := MeshInstance3D.new()
var _body: StaticBody3D
var _wanted: float = 0.0
var _from: float = 0.0
var _angle: float = 0.0
var _move: Tween
var _bar: MeshInstance3D


func setup(p_placed: PlacedPart, seen_to: float) -> void:
	placed = p_placed
	_hang(seen_to)
	_wanted = open_angle() * placed.swing
	_turn(_wanted)
	_slide_bar(1.0 if placed.is_barred else 0.0)


## Makes what is seen of it.
func _hang(seen_to: float) -> void:
	_leaf.mesh = placed.part.visual.get_matt_mesh()
	_leaf.visibility_range_end = seen_to
	add_child(_leaf)
	if not placed.part.is_gate:
		# Dark wood behind the slits between its planks and in the gap to the frame.
		var core := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.0, 2.03, 0.012)
		core.mesh = box
		core.position = Vector3(0.5, 1.017, 0.0)
		core.material_override = WallFilling.dark_wood()
		core.visibility_range_end = seen_to * 0.5
		_leaf.add_child(core)
	if placed.part.bar != null:
		_bar = MeshInstance3D.new()
		_bar.mesh = placed.part.bar.get_matt_mesh()
		_bar.visibility_range_end = seen_to * 0.3
		_leaf.add_child(_bar)


func open_angle() -> float:
	return ANGLE


## Whether it still belongs into what it hangs in.
func fits(_wall: PlacedPart) -> bool:
	return true


## Where the loop of cord is, from the hinge.
func handle() -> Vector3:
	return HANDLE


## Turns what is seen of it.
func _pose(angle: float) -> void:
	_leaf.rotation.y = angle


## 0 rests on the door, 1 holds it to the frame.
func _slide_bar(share: float) -> void:
	if _bar != null:
		_bar.position = BAR_REST + Vector3.RIGHT * BAR_THROW * share


## Follows what the building says about this door.
func refresh() -> void:
	var angle := open_angle() * placed.swing
	if is_equal_approx(angle, _wanted):
		return
	_from = _angle
	_wanted = angle
	if _move != null:
		_move.kill()
	_move = create_tween()
	if waits > 0.0:
		_move.tween_interval(waits)
		waits = 0.0
	if _bar != null and _bar.position.x > BAR_REST.x + 0.01:
		_move.tween_method(_slide_bar, 1.0, 0.0, REACH_SECONDS)
	else:
		_move.tween_interval(REACH_SECONDS)
	if placed.is_open:
		_set_stopping(false)
		_move.tween_method(_swing_open, 0.0, 1.0, OPEN_SECONDS)
		_move.tween_callback(_set_stopping.bind(true))
	else:
		# Shut is shut from the start, or somebody could slip through and be caught in it.
		_set_stopping(true)
		_move.tween_method(_fall_shut, 0.0, 1.0, SHUT_SECONDS)
		_move.tween_method(_rattle, 0.0, 1.0, 0.16)
		if placed.is_barred:
			_move.tween_method(_slide_bar, 0.0, 1.0, BAR_SECONDS)


func _turn(angle: float) -> void:
	_angle = angle
	_pose(angle)


func is_moving() -> bool:
	return _move != null and _move.is_running()


## Where the hand of somebody at a point takes hold.
func handle_from(at: Vector3) -> Vector3:
	var side := signf((_leaf.global_transform.affine_inverse() * at).z)
	return _leaf.global_transform * (handle() * Vector3(1.0, 1.0, side if side != 0.0 else 1.0))


## The same once it is shut.
func shut_handle_from(at: Vector3) -> Vector3:
	var side := signf((global_transform.affine_inverse() * at).z)
	return global_transform * (handle() * Vector3(1.0, 1.0, side if side != 0.0 else 1.0))


func set_solid(solid: bool) -> void:
	if not solid:
		if _body != null:
			remove_child(_body)
			_body.queue_free()
			_body = null
		return
	if _body != null:
		return
	_body = BuildingView.new_body()
	_shape_body()
	_turn_body()
	add_child(_body)


func _shape_body() -> void:
	for shape: Array in PartShapes.of(placed.part):
		var outline := CollisionShape3D.new()
		outline.shape = shape[0]
		outline.transform = shape[1]
		_body.add_child(outline)


func _turn_body() -> void:
	_body.rotation.y = _wanted


func _set_stopping(stops: bool) -> void:
	if _body == null:
		return
	_turn_body()
	_body.collision_layer = GameLayers.SCENERY if stops else 0


## Heavy to get going, then swinging by itself, a little too far and back.
func _swing_open(time: float) -> void:
	var gone := smoothstep(0.0, 0.8, time) + sin(clampf((time - 0.72) / 0.28, 0.0, 1.0) * PI) * 0.035
	_turn(lerpf(_from, _wanted, gone))


func _fall_shut(time: float) -> void:
	_turn(lerpf(_from, _wanted, time * time * (1.8 - 0.8 * time)))


## The latch catches.
func _rattle(time: float) -> void:
	_turn(_wanted + sin(time * PI) * 0.022 * signf(_from - _wanted))
