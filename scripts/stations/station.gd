class_name Station
extends StaticBody3D
## A station standing in the world.

const SEEN_TO := 120.0

var state: StationState

var _fire: FireView


func setup(p_state: StationState) -> void:
	state = p_state
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	collision_layer = GameLayers.SCENERY
	collision_mask = 0
	var look := state.definition.visual
	var model := MeshInstance3D.new()
	model.mesh = look.get_mesh()
	model.transform = look.local_transform()
	model.visibility_range_end = SEEN_TO
	add_child(model)
	var outline := CylinderShape3D.new()
	outline.radius = state.definition.collider_radius
	outline.height = state.definition.collider_height
	var shape := CollisionShape3D.new()
	shape.shape = outline
	shape.position.y = outline.height * 0.5
	add_child(shape)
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


func _show_fire() -> void:
	_fire.is_burning = state.is_lit
	# A fire that is almost out burns low.
	_fire.strength = clampf(state.fuel_minutes / 60.0, 0.45, 1.0)
