class_name Station
extends StaticBody3D
## A station standing in the world.

const SEEN_TO := 120.0

var _model: MeshInstance3D
var state: StationState

var _fire: FireView
var _load: MeshInstance3D
var _garden: GardenView
var _water: MeshInstance3D
var _fuel: MeshInstance3D
var _chimney: Node3D
var _chimney_shape: CollisionShape3D
## How far the top of the chimney is above the floor.
var chimney_height: float = 0.0


## `warmth` is how warm the place is, see TerrainSampler.
func setup(p_state: StationState, warmth: float = 0.56) -> void:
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
	_model = model
	# What hangs on a wall is in nobody's way.
	if not state.definition.hangs_on_wall:
		var shape := CollisionShape3D.new()
		shape.shape = state.definition.make_shape()
		shape.position.y = state.definition.solid_height() * 0.5
		add_child(shape)
	for i in range(0, state.definition.solids.size(), 2):
		var side := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = state.definition.solids[i + 1]
		side.shape = box
		side.position = state.definition.solids[i]
		add_child(side)
	if state.definition.stands_in_the_way():
		var barrier := Barrier.body()
		var outline := CollisionShape3D.new()
		outline.shape = Barrier.over_box(state.definition.footprint(), state.definition.top()) if state.definition.collider_box != Vector3.ZERO else Barrier.over_round(state.definition.collider_radius, state.definition.top())
		barrier.add_child(outline)
		add_child(barrier)
	if state.garden != null:
		_garden = GardenView.new()
		add_child(_garden)
		_garden.setup(state.garden, model, warmth)
	if state.definition.most_water > 0:
		_water = _make_water()
		add_child(_water)
		state.changed.connect(_show_water)
		_show_water()
	if state.definition.busy_visual != null:
		_load = MeshInstance3D.new()
		_load.mesh = state.definition.busy_visual.get_matt_mesh()
		_load.transform = state.definition.busy_visual.local_transform()
		_load.visibility_range_end = SEEN_TO
		add_child(_load)
		state.changed.connect(_show_load)
		_show_load()
	if state.definition.burns:
		_fire = FireView.new(state.definition.fire_scale, state.definition.light_range)
		_fire.position = state.definition.flame_at
		_fire.light_at = state.definition.light_at
		_fire.brightness = state.definition.brightness
		_fire.smoulders = state.definition.smoulders
		_fire.is_steady = state.definition.hangs_on_wall
		add_child(_fire)
		state.changed.connect(_show_fire)
		_show_fire()


## Lets the chimney end this high above the floor, in as many pieces as it takes.
func raise_chimney(to: float) -> void:
	var definition := state.definition
	if definition.chimney == null or is_equal_approx(to, chimney_height):
		return
	chimney_height = to
	var foot := definition.solid_height()
	if _chimney != null:
		_chimney.queue_free()
	_chimney = Node3D.new()
	add_child(_chimney)
	var pieces := maxi(ceili((to - foot) / StationDefinition.CHIMNEY_PIECE), 1)
	var stretch := (to - foot) / (pieces * StationDefinition.CHIMNEY_PIECE)
	for i in pieces + 1:
		var source := definition.chimney if i < pieces else definition.chimney_top
		var piece := MeshInstance3D.new()
		piece.mesh = source.get_matt_mesh()
		piece.position = source.offset + Vector3.UP * (foot + i * StationDefinition.CHIMNEY_PIECE * stretch)
		piece.scale.y = stretch if i < pieces else 1.0
		piece.visibility_range_end = SEEN_TO * 2.0
		_chimney.add_child(piece)
	if _chimney_shape == null:
		_chimney_shape = CollisionShape3D.new()
		_chimney_shape.shape = BoxShape3D.new()
		add_child(_chimney_shape)
	(_chimney_shape.shape as BoxShape3D).size = Vector3(definition.chimney_box.x, to - foot, definition.chimney_box.y)
	_chimney_shape.position = Vector3(0.0, (foot + to) * 0.5, definition.chimney_box.z)
	_fire.smoke_from(Vector3(0.0, to + 0.15, definition.chimney_box.z) - definition.flame_at)


## Where the hand of somebody at a point goes when the light on a wall is looked after.
func handle_from(_at: Vector3) -> Vector3:
	return to_global(state.definition.flame_at - Vector3.UP * 0.12)


## Where somebody lies on it, and the way the body points, in the world.
func lying_spot() -> Vector3:
	var box := _model.mesh.get_aabb()
	return global_transform * (_model.transform * box.get_center() * Vector3(1, 0, 1)) + Vector3.UP * state.definition.lying_height


func lying_way() -> Vector3:
	var box := _model.mesh.get_aabb()
	return (_model.global_basis * (Vector3.RIGHT if box.size.x > box.size.z else Vector3.BACK)).normalized()


## Outside it gets wet and carries snow, under a roof it does not.
func stand_outside(is_outside: bool) -> void:
	if state.garden != null or state.definition.heats():
		return
	var mesh := state.definition.visual.get_matt_mesh()
	_model.mesh = Weathered.of(mesh) if is_outside else mesh


## Shows it being set up, stone by stone.
func assemble() -> void:
	if DisplayServer.get_name() == "headless" or state.garden != null:
		return
	var rising := Assembling.create(_model.mesh, _model.transform, 0.9)
	_model.visible = false
	add_child(rising)
	rising.done.connect(func() -> void: _model.visible = true)


## Call after loading, so that a burning fire does not flare up from nothing.
func settle() -> void:
	if _fire != null and state.is_lit:
		_fire.settle()


## Degrees that a body at this place gains.
func heat_at(at: Vector3) -> float:
	if not state.is_lit or not state.definition.heats():
		return 0.0
	var gap := global_position.distance_to(at)
	return state.definition.warmth_c * (1.0 - smoothstep(1.2, state.definition.warmth_radius, gap))


## How far somebody is from it.
func gap_to(at: Vector3) -> float:
	return global_position.distance_to(at)


## The space it takes up, as circles for animals to go round: x and z of the middle, and the
## radius. Something long is a row of them.
func rounds() -> PackedVector3Array:
	if state.definition.hangs_on_wall:
		return PackedVector3Array()
	var size := state.definition.footprint()
	var narrow := minf(size.x, size.y)
	var rest := maxf(size.x, size.y) - narrow
	var many := ceili(rest / maxf(narrow, 0.3)) + 1
	var found := PackedVector3Array()
	for i in many:
		var along := 0.0 if many == 1 else (float(i) / (many - 1) - 0.5) * rest
		var at := global_transform * (Vector3(along, 0.0, 0.0) if size.x > size.y else Vector3(0.0, 0.0, along))
		found.append(Vector3(at.x, at.z, narrow * 0.5))
	return found


## What the player can do with it.
func verb() -> String:
	if has_catch():
		return "Take the catch"
	if state.garden != null and not state.garden.is_empty():
		return "Harvest" if state.garden.is_ripe() else ("Clear" if state.garden.is_dead() else "Look after")
	return "Tend" if state.is_lit else state.definition.verb


func is_ripe() -> bool:
	return state.garden != null and state.garden.is_ripe()


## Its name, or that of what grows in it.
func title() -> String:
	if not state.label.is_empty():
		return state.label
	if state.definition.hangs_on_wall and state.is_lit:
		return "%s  ·  burns for %s" % [state.definition.display_name, StationBox.hours(state.fuel_minutes)]
	if state.is_scorching():
		return "%s  ·  the food is about to burn" % state.definition.display_name
	if state.definition.most_water > 0:
		return "%s  ·  %s" % [state.definition.display_name, "empty" if state.drinks() == 0 else ("1 drink" if state.drinks() == 1 else "%d drinks" % state.drinks())]
	return state.garden.crop.display_name if state.garden != null and not state.garden.is_empty() else state.definition.display_name


## Something is caught in it.
func has_catch() -> bool:
	return not state.definition.catches.is_empty() and not state.output.is_empty()


func focus_point() -> Vector3:
	if state.definition.hangs_on_wall:
		return to_global(state.definition.flame_at * Vector3(1.0, 0.4, 1.0))
	return global_position + Vector3.UP * maxf(state.definition.collider_height * 0.6, 0.2)


func _make_water() -> MeshInstance3D:
	var surface := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = state.definition.water_radius
	disc.bottom_radius = state.definition.water_radius
	disc.height = 0.004
	disc.radial_segments = 28
	disc.rings = 0
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(0.045, 0.06, 0.055)
	look.roughness = 0.06
	look.metallic_specular = 0.6
	disc.material = look
	surface.mesh = disc
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.visibility_range_end = SEEN_TO
	return surface


func _show_water() -> void:
	var definition := state.definition
	_water.visible = state.drinks() > 0
	_water.position.y = lerpf(definition.water_from, definition.water_to, state.water / definition.most_water)


func _show_load() -> void:
	_load.visible = state.is_busy()


func _show_fire() -> void:
	_fire.is_burning = state.is_lit
	# A fire that is almost out burns low.
	_fire.strength = clampf(state.fuel_minutes / 60.0, 0.45, 1.0)
	if state.definition.fuel_visual != null:
		if _fuel == null:
			_fuel = MeshInstance3D.new()
			_fuel.mesh = state.definition.fuel_visual.get_matt_mesh()
			_fuel.transform = state.definition.fuel_visual.local_transform()
			_fuel.visibility_range_end = SEEN_TO
			add_child(_fuel)
		_fuel.visible = state.fuel_minutes > 0.0
