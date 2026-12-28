class_name Station
extends StaticBody3D
## A station standing in the world.

const SEEN_TO := 120.0

var state: StationState

var _fire: FireView
var _load: MeshInstance3D


func setup(p_state: StationState) -> void:
	state = p_state
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	collision_layer = GameLayers.SCENERY
	collision_mask = 0
	var look := state.definition.visual
	var model := MeshInstance3D.new()
	model.mesh = look.get_matt_mesh()
	model.transform = look.local_transform()
	model.visibility_range_end = SEEN_TO
	add_child(model)
	var shape := CollisionShape3D.new()
	shape.shape = state.definition.make_shape()
	shape.position.y = state.definition.collider_height * 0.5
	add_child(shape)
	if state.definition.busy_visual != null:
		_load = MeshInstance3D.new()
		_load.mesh = state.definition.busy_visual.get_matt_mesh()
		_load.transform = state.definition.busy_visual.local_transform()
		_load.visibility_range_end = SEEN_TO
		add_child(_load)
		state.changed.connect(_show_load)
		_show_load()
	if state.definition.burns:
		_fire = FireView.new()
		add_child(_fire)
		state.changed.connect(_show_fire)
		_show_fire()


## Call after loading, so that a burning fire does not flare up from nothing.
func settle() -> void:
	if _fire != null and state.is_lit:
		_fire.settle()


## Degrees that a body at this place gains.
func heat_at(at: Vector3) -> float:
	if not state.is_lit:
		return 0.0
	var gap := global_position.distance_to(at)
	return state.definition.warmth_c * (1.0 - smoothstep(1.2, state.definition.warmth_radius, gap))


## What the player can do with it.
func verb() -> String:
	if has_catch():
		return "Take the catch"
	return "Tend" if state.is_lit else state.definition.verb


## Something is caught in it.
func has_catch() -> bool:
	return not state.definition.catches.is_empty() and not state.output.is_empty()


func focus_point() -> Vector3:
	return global_position + Vector3.UP * maxf(state.definition.collider_height * 0.6, 0.2)


func _show_load() -> void:
	_load.visible = state.is_busy()


func _show_fire() -> void:
	_fire.is_burning = state.is_lit
	# A fire that is almost out burns low.
	_fire.strength = clampf(state.fuel_minutes / 60.0, 0.45, 1.0)
