class_name PlayerAngler
extends Node3D
## Fishing with a rod: cast, wait until the float goes under, strike in time.

signal cast_out
signal landed_in_water(at: Vector3)
signal bitten(at: Vector3)
signal caught(kind: SpeciesDefinition)
signal notified(text: String)

enum Step { READY, CASTING, FLYING, WAITING, BITING, LANDING }

const TOOL := &"rod"
const ROD_TIP := Vector3(-0.031, 2.15, -0.061)
const CAST_SECONDS := 0.85
const LEAVES_AT := 0.62
const FLIGHT_SECONDS := 0.6
const BITE_SECONDS := 1.35
const LANDING_SECONDS := 0.9
const NEAREST := 3.5
const FARTHEST := 9.0
const DEEP_ENOUGH := 0.45
## The line is let go when the player walks this far.
const LINE_HOLDS := 3.0
## Seconds between bites where fish are plentiful and awake.
const PATIENCE := Vector2(7.0, 24.0)
## Where nothing lives, the player is told after this long.
const HOPELESS_SECONDS := 30.0

var step := Step.READY
var float_at := Vector3.ZERO

var _player: Player
var _wildlife: Wildlife
var _progress: float = 0.0
var _wait: float = 0.0
var _from := Vector3.ZERO
var _stood_at := Vector3.ZERO
var _slot: int = 0
var _was_held: bool = false
var _kind: int = -1
var _float := MeshInstance3D.new()
var _line := MeshInstance3D.new()
var _strand := ImmediateMesh.new()
var _fish: Node3D
var _random := RandomNumberGenerator.new()


func setup(player: Player, wildlife: Wildlife) -> void:
	_player = player
	_wildlife = wildlife
	top_level = true
	global_transform = Transform3D.IDENTITY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var look := VisualSource.new()
	look.scene = preload("res://assets/items/hunt.glb")
	look.mesh_name = "float"
	_float.mesh = look.get_mesh()
	# Larger than a real one, because it has to be watched from the shore.
	_float.scale = Vector3.ONE * 3.6
	add_child(_float)
	var thread := StandardMaterial3D.new()
	thread.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	thread.albedo_color = Color(0.72, 0.70, 0.62, 0.55)
	thread.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_line.mesh = _strand
	_line.material_override = thread
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_line)
	_show(false)


static func handles(item: ItemDefinition) -> bool:
	return item.tool_tag == TOOL


func is_casting() -> bool:
	return step == Step.CASTING


func cast_share() -> float:
	return _progress if step == Step.CASTING else 0.0


func stop() -> void:
	step = Step.READY
	_progress = 0.0
	_show(false)
	if _fish != null:
		_fish.queue_free()
		_fish = null


func tick(delta: float) -> void:
	var stack := _player.held_stack()
	var is_new := _player.input.use_held and not _was_held
	_was_held = _player.input.use_held
	if stack == null or not handles(stack.item):
		if step != Step.READY:
			stop()
		return
	if step != Step.READY and (_slot != _player.held_slot or _player.mode == PlayerMovement.Mode.SWIMMING or _player.actions.is_busy() or _player.global_position.distance_to(_stood_at) > LINE_HOLDS):
		stop()
		return
	_progress += delta / CAST_SECONDS if step == Step.CASTING else delta
	match step:
		Step.READY:
			if is_new and _player.mode == PlayerMovement.Mode.GROUND and not _player.actions.is_busy():
				_cast()
		Step.CASTING:
			if _progress >= LEAVES_AT and not _float.visible:
				_from = _player.animator.held_point(ROD_TIP)
				_float.global_position = _from
				_show(true)
				cast_out.emit()
			if _progress >= 1.0:
				step = Step.FLYING
				_progress = (1.0 - LEAVES_AT) * CAST_SECONDS
		Step.FLYING:
			if _progress >= FLIGHT_SECONDS:
				_begin_waiting()
				landed_in_water.emit(float_at)
		Step.WAITING:
			_wait -= delta
			if is_new:
				stop()
			elif _wait <= 0.0:
				_bite()
		Step.BITING:
			if is_new:
				_strike()
			elif _progress >= BITE_SECONDS:
				notified.emit("It got away")
				_begin_waiting()
		Step.LANDING:
			if _progress >= LANDING_SECONDS:
				_land()


## Bodies and lines move with the frames, not with the physics.
func _process(_delta: float) -> void:
	if not _float.visible:
		return
	var tip := _player.animator.held_point(ROD_TIP)
	var now := Time.get_ticks_msec() / 1000.0
	var at := float_at
	match step:
		Step.CASTING, Step.FLYING:
			var gone := clampf(((_progress - LEAVES_AT) * CAST_SECONDS if step == Step.CASTING else _progress) / FLIGHT_SECONDS, 0.0, 1.0)
			at = _from.lerp(float_at, gone) + Vector3.UP * sin(gone * PI) * 1.6
		Step.WAITING:
			at.y += sin(now * 2.1) * 0.012
			# A nibble now and then keeps the eyes on it.
			if fmod(_wait, 7.0) < 0.5 and _wait > 1.5:
				at.y -= 0.03 * absf(sin(now * 14.0))
		Step.BITING:
			at.y -= 0.10 + 0.04 * sin(now * 19.0)
			at += Vector3(sin(now * 7.0), 0.0, cos(now * 5.0)) * 0.10
		Step.LANDING:
			var gone := smoothstep(0.0, 1.0, _progress / LANDING_SECONDS)
			at = float_at.lerp(_player.global_position + Basis(Vector3.UP, _player.facing()) * Vector3(0.0, 0.9, -0.8), gone) + Vector3.UP * sin(gone * PI) * 1.0
			_fish.global_position = at - Vector3.UP * 0.35
			_fish.rotation = Vector3(-PI * 0.5 + sin(now * 23.0) * 0.12, _player.facing(), sin(now * 27.0) * 0.35)
	_float.global_position = at
	_draw_line(tip, at)


func _cast() -> void:
	var spot: Variant = _spot_ahead()
	if not spot is Vector3:
		notified.emit("The ice is in the way. Cut a hole first" if spot is bool else "There is no deep water within reach")
		return
	float_at = spot
	_slot = _player.held_slot
	_stood_at = _player.global_position
	_player.face_towards(float_at)
	_kind = _fish_at(float_at)
	step = Step.CASTING
	_progress = 0.0


## The best water in the direction of the view. False where ice covers it.
func _spot_ahead() -> Variant:
	var is_frozen := false
	var hole := _hole_ahead()
	if hole != null:
		return Vector3(hole.at.x, _player.world.water_level_at(hole.at.x, hole.at.y), hole.at.y)
	var view := _player.camera_rig.forward()
	var way := Vector3(view.x, 0.0, view.z).normalized()
	var far := FARTHEST
	while far >= NEAREST:
		var at := _player.global_position + way * far
		var level := _player.world.water_level_at(at.x, at.z)
		if _player.world.water_depth(at.x, at.z) >= DEEP_ENOUGH and absf(level - _player.global_position.y) < 2.5:
			if _player.world.ice.is_open(at.x, at.z):
				return Vector3(at.x, level, at.z)
			is_frozen = true
		far -= 0.5
	return false if is_frozen else null


## A hole in the ice that one looks towards, close enough for a line.
func _hole_ahead() -> Ice.Hole:
	var view := _player.camera_rig.forward()
	var here := Vector2(_player.global_position.x, _player.global_position.z)
	for hole in _player.world.ice.holes:
		var way := hole.at - here
		if way.length() < NEAREST + 2.0 and (way.length() < 0.6 or absf(way.angle_to(Vector2(view.x, view.z))) < 0.7) and _player.world.water_depth(hole.at.x, hole.at.y) >= DEEP_ENOUGH:
			return hole
	return null


## Index of a kind of fish that lives here, or -1. The more there are of one, the likelier.
func _fish_at(at: Vector3) -> int:
	var habitat := _wildlife.habitat
	var here := _wildlife.world.sampler.sample(at.x, at.z)
	var square := habitat.square_at(at.x, at.z)
	var fits: Dictionary[int, float] = {}
	var passes: Dictionary[int, float] = {}
	for i in habitat.species.size():
		var kind := habitat.species[i]
		var many := _wildlife.population.numbers[i][square]
		if kind.medium != SpeciesDefinition.Medium.UNDERWATER or many < 1.0:
			continue
		if Habitat.suits(kind, _wildlife.world.sampler, Vector2(at.x, at.z), here) > 0.0:
			fits[i] = many
		# Too shallow right here, but fish pass by from the deep water beside it.
		elif _wildlife.world.sampler.is_salt_water(at.x, at.z) == kind.salt_water:
			passes[i] = many
	var found := fits if not fits.is_empty() else passes
	var dice: float = _random.randf() * found.values().reduce(func(sum: float, many: float) -> float: return sum + many, 0.0)
	for i in found:
		dice -= found[i]
		if dice <= 0.0:
			return i
	return -1


func _begin_waiting() -> void:
	step = Step.WAITING
	_progress = 0.0
	_wait = HOPELESS_SECONDS
	if _kind < 0:
		return
	var habitat := _wildlife.habitat
	var square := habitat.square_at(float_at.x, float_at.z)
	var fullness := _wildlife.population.numbers[_kind][square] / maxf(habitat.room[_kind][square], 0.01)
	var awake := habitat.species[_kind].wakefulness(_player.world.clock.sun_hour())
	if _wildlife.population.numbers[_kind][square] < 1.0:
		_kind = -1
		return
	_wait = _random.randf_range(PATIENCE.x, PATIENCE.y) / clampf(fullness * (0.4 + awake * 0.8), 0.25, 1.3)


func _bite() -> void:
	if _kind < 0:
		notified.emit("Nothing bites here")
		_wait = HOPELESS_SECONDS * 2.0
		return
	step = Step.BITING
	_progress = 0.0
	bitten.emit(float_at)


func _strike() -> void:
	step = Step.LANDING
	_progress = 0.0
	var kind := _wildlife.habitat.species[_kind]
	_fish = kind.models[0].instantiate() as Node3D
	add_child(_fish)
	_fish.global_position = float_at
	for mesh: MeshInstance3D in _fish.find_children("*", "MeshInstance3D"):
		AnimalCoat.dress(mesh, kind.coat, 0)


func _land() -> void:
	var kind := _wildlife.habitat.species[_kind]
	var stack := _player.held_stack()
	_wildlife.population.take_one(_kind, _wildlife.habitat.square_at(float_at.x, float_at.z))
	for part in Wildlife.roll_yields(kind, _random):
		_player.actions.give(part[0], part[1])
	if _player.inventory.wear_tool(_slot, 1):
		_player.actions.tool_broke.emit(stack.item)
		notified.emit("Your %s broke" % stack.item.display_name.to_lower())
	caught.emit(kind)
	stop()


func _show(seen: bool) -> void:
	_float.visible = seen
	_line.visible = seen


## The line sags between the rod and the float.
func _draw_line(from: Vector3, to: Vector3) -> void:
	_strand.clear_surfaces()
	_strand.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var sag := 0.0 if step == Step.LANDING or step == Step.BITING else 0.35
	for i in 13:
		var share := i / 12.0
		_strand.surface_add_vertex(from.lerp(to, share) - Vector3.UP * sin(share * PI) * sag)
	_strand.surface_end()
